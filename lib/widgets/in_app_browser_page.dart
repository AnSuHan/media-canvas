import 'dart:io' show Platform, Directory;

import 'package:flutter/material.dart';
import 'package:flutter_inappwebview/flutter_inappwebview.dart';
import 'package:path_provider/path_provider.dart';

import '../services/app_log.dart';
import '../services/grab/video_grabber.dart';
import '../theme.dart';

/// In-app web browser + link/stream grabber (feature F1).
///
/// The user browses any site and **long-presses (Android)** or
/// **right-clicks (Windows)** a video or link to pull its underlying stream into
/// the app — a link grabber, not a DRM tool. Grabs combine three sources:
///   1. injected JS on the acted-on element (`<video>`/`<source>`/`<a>`),
///   2. media URLs sniffed off the network for the current page,
///   3. the native long-press hit-test (anchor / image-anchor URLs).
/// The union is ad-filtered + de-duped, then handed to [onGrab]. `blob:`/MSE/DRM
/// media can't be turned into a URL and is never captured.
class InAppBrowserPage extends StatefulWidget {
  const InAppBrowserPage({
    super.key,
    required this.initialUrl,
    required this.onGrab,
    this.title = '브라우저',
  });

  final String initialUrl;
  final void Function(GrabResult result) onGrab;
  final String title;

  @override
  State<InAppBrowserPage> createState() => _InAppBrowserPageState();
}

class _InAppBrowserPageState extends State<InAppBrowserPage> {
  InAppWebViewController? _controller;
  WebViewEnvironment? _environment;
  late final TextEditingController _addressCtrl;

  /// Media URLs sniffed off the network for the *current* page (reset on nav).
  final Set<String> _sniffed = {};

  String _currentUrl = '';
  String? _pageTitle;
  double _progress = 0;
  bool _canGoBack = false;
  bool _canGoForward = false;
  String? _error;

  /// Windows needs an async [WebViewEnvironment] before the view can be built;
  /// other platforms are ready immediately.
  bool _envReady = false;

  /// Coalesces the two near-simultaneous grab triggers one long-press fires
  /// (injected-JS timer + native hit-test) so only one picker/toast appears.
  DateTime? _lastAutoGrab;

  /// Injected once per page. Turns a right-click (desktop) or ~500ms long-press
  /// (touch) on a `<video>`/`<source>`/`<a>` — or the nearest `<video>` — into a
  /// `mc_grab` callback carrying the element's src/href. Capture-phase listeners
  /// so sites that stop the event in the bubble phase can't hide it.
  static const _grabJs = r'''
(function () {
  if (window.__mcGrabInstalled) return;
  window.__mcGrabInstalled = true;
  function pick(el) {
    var n = el;
    for (var i = 0; i < 5 && n; i++) {
      var tag = (n.tagName || '').toLowerCase();
      if (tag === 'video') return { src: n.currentSrc || n.src || '', tag: 'video' };
      if (tag === 'source') return { src: n.src || '', tag: 'source' };
      if (tag === 'a') return { src: n.href || '', tag: 'a' };
      n = n.parentElement;
    }
    var v = document.querySelector('video');
    if (v) return { src: v.currentSrc || v.src || '', tag: 'video' };
    return { src: '', tag: (el && el.tagName ? el.tagName.toLowerCase() : '') };
  }
  function fire(el) {
    var r = pick(el);
    if (window.flutter_inappwebview) {
      window.flutter_inappwebview.callHandler('mc_grab', {
        src: r.src, tag: r.tag, pageUrl: location.href, pageTitle: document.title
      });
    }
  }
  document.addEventListener('contextmenu', function (e) {
    e.preventDefault();
    fire(e.target);
  }, true);
  var timer = null, pressed = null;
  document.addEventListener('touchstart', function (e) {
    pressed = e.target;
    timer = setTimeout(function () { if (pressed) fire(pressed); }, 500);
  }, true);
  function cancel() { if (timer) { clearTimeout(timer); timer = null; } }
  document.addEventListener('touchmove', cancel, true);
  document.addEventListener('touchend', cancel, true);
  document.addEventListener('touchcancel', cancel, true);
})();
''';

  @override
  void initState() {
    super.initState();
    _currentUrl = widget.initialUrl;
    _addressCtrl = TextEditingController(text: widget.initialUrl);
    _envReady = !Platform.isWindows; // only Windows needs async env setup
    logDiag('grab', '브라우저 열기: ${widget.initialUrl}');
    if (Platform.isWindows) _initWindowsEnvironment();
  }

  @override
  void dispose() {
    _addressCtrl.dispose();
    super.dispose();
  }

  /// WebView2's default user-data folder sits next to the .exe, which isn't
  /// writable for an installed app — so point it at a folder under app-support.
  Future<void> _initWindowsEnvironment() async {
    try {
      final base = await getApplicationSupportDirectory();
      final sep = Platform.pathSeparator;
      final dir = Directory('${base.path}${sep}webview2');
      if (!await dir.exists()) await dir.create(recursive: true);
      _environment = await WebViewEnvironment.create(
        settings: WebViewEnvironmentSettings(userDataFolder: dir.path),
      );
    } catch (e) {
      logDiag('grab', 'WebView2 환경 생성 실패: $e');
    }
    if (mounted) setState(() => _envReady = true);
  }

  // ---- WebView wiring ----------------------------------------------------

  InAppWebViewSettings _settings() => InAppWebViewSettings(
        isInspectable: false,
        transparentBackground: true,
        mediaPlaybackRequiresUserGesture: false,
        useOnLoadResource: true,
        // Android-only, reliable resource sniffer (ignored elsewhere).
        useShouldInterceptRequest: Platform.isAndroid,
      );

  void _onWebViewCreated(InAppWebViewController controller) {
    _controller = controller;
    controller.addJavaScriptHandler(
      handlerName: 'mc_grab',
      callback: (args) {
        final data = (args.isNotEmpty && args.first is Map)
            ? Map<String, dynamic>.from(args.first as Map)
            : const <String, dynamic>{};
        final src = (data['src'] as String?)?.trim() ?? '';
        final tag = (data['tag'] as String?) ?? '';
        _grab(elementSrc: src.isEmpty ? null : src, elementTag: tag);
      },
    );
  }

  void _onLoadStart(InAppWebViewController controller, WebUri? url) {
    _sniffed.clear(); // sniff set is per-page
    if (!mounted) return;
    setState(() {
      _error = null;
      _progress = 0;
      if (url != null) {
        _currentUrl = url.toString();
        _addressCtrl.text = _currentUrl;
      }
    });
  }

  Future<void> _onLoadStop(InAppWebViewController controller, WebUri? url) async {
    if (url != null) _currentUrl = url.toString();
    try {
      await controller.evaluateJavascript(source: _grabJs);
    } catch (e) {
      logDiag('grab', 'grab 스크립트 주입 실패: $e');
    }
    final title = await controller.getTitle();
    final back = await controller.canGoBack();
    final forward = await controller.canGoForward();
    if (!mounted) return;
    setState(() {
      _pageTitle = title;
      _canGoBack = back;
      _canGoForward = forward;
      _progress = 1;
      if (url != null) _addressCtrl.text = _currentUrl;
    });
  }

  void _onProgress(InAppWebViewController controller, int progress) {
    if (!mounted) return;
    setState(() => _progress = progress / 100.0);
  }

  void _onReceivedError(
    InAppWebViewController controller,
    WebResourceRequest request,
    WebResourceError error,
  ) {
    logDiag('grab', 'webview 오류: ${error.type} ${error.description} (${request.url})');
    if (request.isForMainFrame == true && mounted) {
      setState(() => _error = error.description);
    }
  }

  void _onLoadResource(InAppWebViewController controller, LoadedResource resource) {
    _sniff(resource.url?.toString());
  }

  Future<WebResourceResponse?> _shouldInterceptRequest(
    InAppWebViewController controller,
    WebResourceRequest request,
  ) async {
    _sniff(request.url.toString());
    return null; // return null so the response is passed through untouched
  }

  void _onLongPressHitTest(
    InAppWebViewController controller,
    InAppWebViewHitTestResult hitTestResult,
  ) {
    final extra = hitTestResult.extra;
    if (extra == null || extra.isEmpty) return;
    final type = hitTestResult.type;
    // Secondary source: an anchor / image-anchor the native layer resolved for
    // us (feeds in as a link; the JS handler usually wins via the debounce).
    if (type == InAppWebViewHitTestResultType.SRC_ANCHOR_TYPE ||
        type == InAppWebViewHitTestResultType.SRC_IMAGE_ANCHOR_TYPE) {
      _grab(elementSrc: extra, elementTag: 'a');
    }
  }

  void _sniff(String? url) {
    if (url == null || url.isEmpty) return;
    if (!looksLikeMediaUrl(url) || isAdUrl(url)) return;
    if (_sniffed.add(url)) {
      logDiag('grab', '스트림 감지: $url');
      if (mounted) setState(() {}); // refresh the "가져오기" badge count
    }
  }

  // ---- Grab flow ---------------------------------------------------------

  /// Assembles a [GrabResult] from the acted-on element (if any) plus the
  /// sniffed media set, ad-filtered + deduped, then routes it to the UI.
  /// [manual] (the toolbar button) bypasses the long-press debounce.
  void _grab({String? elementSrc, String elementTag = '', bool manual = false}) {
    if (!manual) {
      final now = DateTime.now();
      if (_lastAutoGrab != null &&
          now.difference(_lastAutoGrab!) < const Duration(milliseconds: 900)) {
        return;
      }
      _lastAutoGrab = now;
    }
    final result = buildGrabResult(
      pageUrl: _currentUrl,
      pageTitle: _pageTitle,
      candidates: _sniffed,
      elementSrc: elementSrc,
      elementIsLink: elementTag == 'a',
    );
    logDiag('grab',
        '가져오기: element=${elementSrc ?? '-'}($elementTag) 감지=${_sniffed.length} → ${result.streams.length}개');
    _present(result);
  }

  void _present(GrabResult result) {
    if (result.streams.isEmpty) {
      _snack('가져올 스트림을 못 찾았어요 (blob·DRM 콘텐츠는 지원하지 않습니다).');
      return;
    }
    if (result.streams.length == 1) {
      widget.onGrab(result);
      _snack('가져왔어요: ${_shorten(result.streams.first.url)}');
      return;
    }
    _showPicker(result);
  }

  void _showPicker(GrabResult result) {
    showModalBottomSheet<void>(
      context: context,
      backgroundColor: AppColors.panel,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(16)),
      ),
      builder: (sheetCtx) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const SizedBox(height: 12),
            Container(
              width: 40,
              height: 4,
              decoration: BoxDecoration(
                color: AppColors.line,
                borderRadius: BorderRadius.circular(2),
              ),
            ),
            const Padding(
              padding: EdgeInsets.fromLTRB(20, 16, 20, 8),
              child: Align(
                alignment: Alignment.centerLeft,
                child: MicroLabel('가져올 스트림 선택'),
              ),
            ),
            Flexible(
              child: ListView.builder(
                shrinkWrap: true,
                itemCount: result.streams.length,
                itemBuilder: (_, i) {
                  final s = result.streams[i];
                  return ListTile(
                    leading: Icon(_iconFor(s.kind), color: AppColors.brass),
                    title: Text(
                      s.label ?? s.url,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(color: AppColors.text, fontSize: 14),
                    ),
                    subtitle: Text(
                      '${_kindLabel(s.kind)} · ${s.url}',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style:
                          const TextStyle(color: AppColors.textDim, fontSize: 11),
                    ),
                    onTap: () {
                      Navigator.pop(sheetCtx);
                      widget.onGrab(GrabResult(
                        pageUrl: result.pageUrl,
                        pageTitle: result.pageTitle,
                        streams: [s],
                      ));
                      _snack('가져왔어요: ${_shorten(s.url)}');
                    },
                  );
                },
              ),
            ),
            const SizedBox(height: 12),
          ],
        ),
      ),
    );
  }

  IconData _iconFor(GrabKind kind) {
    switch (kind) {
      case GrabKind.hls:
      case GrabKind.dash:
        return Icons.playlist_play;
      case GrabKind.progressive:
      case GrabKind.video:
        return Icons.movie_outlined;
      case GrabKind.link:
        return Icons.link;
    }
  }

  String _kindLabel(GrabKind kind) {
    switch (kind) {
      case GrabKind.hls:
        return 'HLS';
      case GrabKind.dash:
        return 'DASH';
      case GrabKind.progressive:
        return '동영상 파일';
      case GrabKind.video:
        return '동영상';
      case GrabKind.link:
        return '링크';
    }
  }

  String _shorten(String url) =>
      url.length <= 60 ? url : '${url.substring(0, 57)}…';

  void _snack(String msg) {
    if (!mounted) return;
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(msg)));
  }

  // ---- Address bar / navigation -----------------------------------------

  void _navigate(String raw) {
    var url = raw.trim();
    if (url.isEmpty) return;
    if (!url.startsWith('http://') && !url.startsWith('https://')) {
      url = 'https://$url';
    }
    _controller?.loadUrl(urlRequest: URLRequest(url: WebUri(url)));
  }

  void _reload() {
    setState(() => _error = null);
    _controller?.reload();
  }

  // ---- Build -------------------------------------------------------------

  @override
  Widget build(BuildContext context) {
    final loading = _progress > 0 && _progress < 1;
    return Scaffold(
      backgroundColor: AppColors.base,
      appBar: AppBar(
        backgroundColor: AppColors.panel,
        foregroundColor: AppColors.text,
        title: Text(
          (_pageTitle?.isNotEmpty ?? false) ? _pageTitle! : widget.title,
          overflow: TextOverflow.ellipsis,
        ),
        actions: [
          _GrabAction(count: _sniffed.length, onTap: () => _grab(manual: true)),
        ],
      ),
      body: Column(
        children: [
          _toolbar(),
          SizedBox(
            height: 3,
            child: loading
                ? LinearProgressIndicator(
                    value: _progress,
                    backgroundColor: AppColors.panelHi,
                    color: AppColors.brass,
                  )
                : null,
          ),
          Expanded(
            child: Stack(
              children: [
                if (_envReady)
                  InAppWebView(
                    initialUrlRequest:
                        URLRequest(url: WebUri(widget.initialUrl)),
                    initialSettings: _settings(),
                    webViewEnvironment: _environment,
                    onWebViewCreated: _onWebViewCreated,
                    onLoadStart: _onLoadStart,
                    onLoadStop: _onLoadStop,
                    onProgressChanged: _onProgress,
                    onReceivedError: _onReceivedError,
                    onLoadResource: _onLoadResource,
                    shouldInterceptRequest:
                        Platform.isAndroid ? _shouldInterceptRequest : null,
                    onLongPressHitTestResult: _onLongPressHitTest,
                  )
                else
                  const Center(
                    child: CircularProgressIndicator(color: AppColors.brass),
                  ),
                if (_error != null) _errorOverlay(_error!),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _toolbar() {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 4),
      decoration: const BoxDecoration(
        color: AppColors.panel,
        border: Border(bottom: BorderSide(color: AppColors.line)),
      ),
      child: Row(
        children: [
          _navButton(Icons.arrow_back_ios_new, '뒤로',
              _canGoBack ? () => _controller?.goBack() : null),
          _navButton(Icons.arrow_forward_ios, '앞으로',
              _canGoForward ? () => _controller?.goForward() : null),
          _navButton(Icons.refresh, '새로고침', _reload),
          Expanded(
            child: Container(
              height: 38,
              padding: const EdgeInsets.symmetric(horizontal: 12),
              alignment: Alignment.center,
              decoration: BoxDecoration(
                color: AppColors.panelHi,
                borderRadius: BorderRadius.circular(9),
                border: Border.all(color: AppColors.line),
              ),
              child: TextField(
                controller: _addressCtrl,
                textInputAction: TextInputAction.go,
                onSubmitted: _navigate,
                keyboardType: TextInputType.url,
                autocorrect: false,
                style: const TextStyle(color: AppColors.text, fontSize: 13),
                decoration: const InputDecoration(
                  isCollapsed: true,
                  border: InputBorder.none,
                  hintText: '주소 입력 (예: youtube.com)',
                  hintStyle: TextStyle(color: AppColors.textDim, fontSize: 13),
                ),
              ),
            ),
          ),
          const SizedBox(width: 4),
        ],
      ),
    );
  }

  Widget _navButton(IconData icon, String tip, VoidCallback? onTap) {
    return IconButton(
      icon: Icon(icon, size: 18),
      tooltip: tip,
      onPressed: onTap,
      visualDensity: VisualDensity.compact,
      color: AppColors.text,
      disabledColor: AppColors.textDim.withValues(alpha: 0.4),
    );
  }

  Widget _errorOverlay(String error) {
    return Container(
      color: AppColors.base,
      alignment: Alignment.center,
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Icon(Icons.public_off, color: AppColors.danger, size: 40),
            const SizedBox(height: 14),
            Text(
              '페이지를 열지 못했어요.\n($error)\n\n주소를 확인하거나 새로고침해 주세요.',
              textAlign: TextAlign.center,
              style: const TextStyle(color: AppColors.textDim, height: 1.5),
            ),
            const SizedBox(height: 18),
            OutlinedButton.icon(
              onPressed: _reload,
              icon: const Icon(Icons.refresh, size: 18),
              label: const Text('새로고침'),
              style: OutlinedButton.styleFrom(
                foregroundColor: AppColors.text,
                side: const BorderSide(color: AppColors.line),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// The AppBar "가져오기" action with a live badge of how many media streams have
/// been sniffed on the current page.
class _GrabAction extends StatelessWidget {
  const _GrabAction({required this.count, required this.onTap});
  final int count;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(right: 6),
      child: Tooltip(
        message: '가져오기 (동영상·링크 스트림 가져오기)',
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(8),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                const Icon(Icons.download_for_offline_outlined,
                    size: 20, color: AppColors.brass),
                const SizedBox(width: 6),
                const Text('가져오기',
                    style: TextStyle(color: AppColors.text, fontSize: 13)),
                if (count > 0) ...[
                  const SizedBox(width: 6),
                  Container(
                    padding:
                        const EdgeInsets.symmetric(horizontal: 6, vertical: 1),
                    decoration: BoxDecoration(
                      color: AppColors.brass,
                      borderRadius: BorderRadius.circular(10),
                    ),
                    child: Text('$count',
                        style: const TextStyle(
                            color: AppColors.base,
                            fontSize: 11,
                            fontWeight: FontWeight.w700)),
                  ),
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }
}
