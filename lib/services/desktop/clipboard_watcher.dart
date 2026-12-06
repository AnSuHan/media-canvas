import 'dart:async';
import 'dart:io' show Platform;

import 'package:flutter/services.dart';

import '../app_log.dart';

/// Polls the Windows clipboard for a freshly-copied `http(s)` link, so a
/// "링크 주소 복사" in any browser can be pulled into Media Canvas without the app
/// being focused. Desktop-only (guarded by [Platform.isWindows]); a no-op on
/// mobile, where the OS never lets a background app read the clipboard anyway.
///
/// There's no reliable cross-platform "clipboard changed" event, so we sample on
/// a timer and fire [onUrl] only when the text is a NEW link (different from the
/// one we last surfaced). Re-copying the same link, or copying non-URL text,
/// never re-triggers.
class ClipboardUrlWatcher {
  Timer? _timer;

  /// The last URL handed to [onUrl]; the dedupe key for consecutive samples.
  String? _lastUrl;

  static const _interval = Duration(milliseconds: 1500);

  /// Begins polling. Calling again while already running is a no-op. Does
  /// nothing on any platform other than Windows.
  void start({required void Function(String url) onUrl}) {
    if (!Platform.isWindows) return;
    if (_timer != null) return;
    // Seed the dedupe key with whatever link is already on the clipboard, so we
    // don't surface something the user copied before opening the app.
    _prime();
    _timer = Timer.periodic(_interval, (_) => _tick(onUrl));
  }

  void stop() {
    _timer?.cancel();
    _timer = null;
  }

  Future<void> _prime() async {
    final text = (await _clipboardText())?.trim();
    if (text != null && _isHttpUrl(text)) _lastUrl = text;
  }

  Future<void> _tick(void Function(String url) onUrl) async {
    final text = (await _clipboardText())?.trim();
    if (text == null || text.isEmpty) return;
    if (!_isHttpUrl(text)) return;
    if (text == _lastUrl) return; // same link as last time — ignore
    _lastUrl = text;
    logDiag('tray', '클립보드 링크 감지: $text');
    onUrl(text);
  }

  Future<String?> _clipboardText() async {
    try {
      final data = await Clipboard.getData(Clipboard.kTextPlain); // 'text/plain'
      return data?.text;
    } catch (_) {
      return null;
    }
  }

  /// True when [s] is a single `http(s)://…` token (a copied link address),
  /// not arbitrary copied prose that merely contains a URL.
  bool _isHttpUrl(String s) {
    final low = s.toLowerCase();
    if (!low.startsWith('http://') && !low.startsWith('https://')) return false;
    if (RegExp(r'\s').hasMatch(s)) return false; // reject multi-token text
    return Uri.tryParse(s)?.hasAuthority ?? false;
  }
}
