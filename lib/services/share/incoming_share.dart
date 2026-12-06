import 'dart:async';
import 'dart:io' show Platform;

import 'package:receive_sharing_intent/receive_sharing_intent.dart';

import '../app_log.dart';

/// Receives a video/page link handed to Media Canvas from *another* app — a
/// browser's "공유"/"연결 프로그램", a messenger forwarding a URL, or a video file
/// shared via `ACTION_SEND` — and surfaces the extracted URL/text string so the
/// host can drop it into the same flow a pasted link uses.
///
/// Android-only. On desktop (and any non-Android target) every method is a safe
/// no-op — an empty [urls] stream and a null [initialUrl] — so the host can wire
/// it in unconditionally without a platform check of its own.
class IncomingShare {
  final _controller = StreamController<String>.broadcast();
  StreamSubscription<List<SharedMediaFile>>? _sub;
  bool _started = false;

  /// URLs/text arriving while the app is already running (a "warm" share).
  Stream<String> get urls => _controller.stream;

  /// Starts listening for shares forwarded to the running app. Idempotent.
  Future<void> init() async {
    if (_started) return;
    _started = true;
    if (!Platform.isAndroid) return; // desktop / iOS: nothing to listen for
    try {
      _sub = ReceiveSharingIntent.instance.getMediaStream().listen(
        (files) {
          for (final url in _extractAll(files)) {
            logDiag('share', '수신(실행 중): $url');
            if (!_controller.isClosed) _controller.add(url);
          }
        },
        onError: (Object e) => logDiag('share', '공유 스트림 오류: $e'),
      );
    } catch (e) {
      logDiag('share', 'init 실패: $e');
    }
  }

  /// The URL/text that cold-started the app via a share, or null when the app
  /// wasn't launched from one. Consuming it also clears the stored launch intent
  /// so a later resume doesn't replay it.
  Future<String?> initialUrl() async {
    if (!Platform.isAndroid) return null;
    try {
      final files = await ReceiveSharingIntent.instance.getInitialMedia();
      final urls = _extractAll(files).toList();
      await ReceiveSharingIntent.instance.reset();
      if (urls.isEmpty) return null;
      logDiag('share', '수신(시작): ${urls.first}');
      return urls.first;
    } catch (e) {
      logDiag('share', 'initialUrl 실패: $e');
      return null;
    }
  }

  void dispose() {
    _sub?.cancel();
    _controller.close();
  }

  /// Lifts the shared string out of each item. A text/URL share carries its
  /// value in [SharedMediaFile.path]; a shared video file carries its path/URI
  /// there too. When the text wraps a URL in surrounding words we return just
  /// the URL so the resolver gets a clean link.
  Iterable<String> _extractAll(List<SharedMediaFile> files) sync* {
    for (final f in files) {
      final raw = f.path.trim();
      if (raw.isEmpty) continue;
      yield _firstUrl(raw) ?? raw;
    }
  }

  static final _urlPattern = RegExp(r'https?://\S+', caseSensitive: false);

  /// The first `http(s)` URL embedded in [s], or null if there isn't one.
  String? _firstUrl(String s) => _urlPattern.firstMatch(s)?.group(0);
}
