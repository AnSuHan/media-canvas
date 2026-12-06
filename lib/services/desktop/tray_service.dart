import 'dart:io' show Platform;

import 'package:flutter/services.dart';
import 'package:hotkey_manager/hotkey_manager.dart';
import 'package:tray_manager/tray_manager.dart';
import 'package:window_manager/window_manager.dart';

import '../app_log.dart';
import 'clipboard_watcher.dart';

/// Keeps Media Canvas resident on Windows so links copied in any browser can be
/// pulled in without the app being focused:
///
/// * a **system-tray icon** with a `['열기', '클립보드에서 가져오기', '종료']` menu;
/// * **hide-to-tray** on window close (the app keeps running in the background);
/// * a **clipboard watcher** ([ClipboardUrlWatcher]) that offers a newly-copied
///   link via the tray, and
/// * a **global Ctrl+Alt+V** hotkey that grabs the current clipboard URL.
///
/// Windows-only: `tray_manager`, `window_manager` and `hotkey_manager` have no
/// Android implementation, so every method is a safe no-op elsewhere and the
/// host can wire it in unconditionally.
class TrayService with TrayListener, WindowListener {
  static const _iconPath = 'assets/icon/tray_icon.ico';
  static const _menuKeyOpen = 'open';
  static const _menuKeyGrab = 'grab';
  static const _menuKeyQuit = 'quit';

  final _clipboard = ClipboardUrlWatcher();

  VoidCallback? _onOpen;
  void Function(String url)? _onGrabUrl;

  /// A link the watcher surfaced but the user hasn't pulled in yet.
  String? _pendingUrl;
  bool _initialized = false;

  Future<void> init({
    required VoidCallback onOpen,
    required void Function(String url) onGrabUrl,
  }) async {
    if (!Platform.isWindows) return; // tray residency is Windows-only
    if (_initialized) return;
    _initialized = true;
    _onOpen = onOpen;
    _onGrabUrl = onGrabUrl;

    trayManager.addListener(this);
    windowManager.addListener(this);

    // Intercept the window's close button so it hides to tray instead of exiting.
    try {
      await windowManager.setPreventClose(true);
    } catch (e) {
      logDiag('tray', 'setPreventClose 실패: $e');
    }

    await _buildTray();
    _clipboard.start(onUrl: _onClipboardUrl);
    await _registerHotkey();

    logDiag('tray', '트레이 상주 시작 (Ctrl+Alt+V 전역 단축키)');
  }

  Future<void> _buildTray() async {
    try {
      await trayManager.setIcon(_iconPath);
      await trayManager.setToolTip('Media Canvas');
      await trayManager.setContextMenu(Menu(items: [
        MenuItem(key: _menuKeyOpen, label: '열기'),
        MenuItem(key: _menuKeyGrab, label: '클립보드에서 가져오기'),
        MenuItem.separator(),
        MenuItem(key: _menuKeyQuit, label: '종료'),
      ]));
    } catch (e) {
      logDiag('tray', '트레이 구성 실패: $e');
    }
  }

  Future<void> _registerHotkey() async {
    try {
      // Drop any registration left over from a hot restart / previous run.
      await hotKeyManager.unregisterAll();
      final hotKey = HotKey(
        key: PhysicalKeyboardKey.keyV,
        modifiers: [HotKeyModifier.control, HotKeyModifier.alt],
        scope: HotKeyScope.system, // fires even when the app isn't focused
      );
      await hotKeyManager.register(hotKey, keyDownHandler: (_) => _grab());
    } catch (e) {
      logDiag('tray', '전역 단축키 등록 실패: $e');
    }
  }

  /// Pulls a clipboard URL into the app: prefers the link the watcher already
  /// surfaced ([_pendingUrl]); otherwise reads the clipboard fresh. Restores the
  /// window so the pulled-in link is visible, then routes it to the host.
  Future<void> _grab() async {
    var url = _pendingUrl;
    _pendingUrl = null;
    if (url == null) {
      try {
        final data = await Clipboard.getData(Clipboard.kTextPlain);
        url = data?.text?.trim();
      } catch (_) {}
    }
    if (url != null &&
        (url.startsWith('http://') || url.startsWith('https://'))) {
      logDiag('tray', '클립보드 링크 가져오기: $url');
      _restoreWindow();
      _onGrabUrl?.call(url);
      await _buildTray(); // reset the tray tooltip affordance
    } else {
      logDiag('tray', '가져올 http(s) 링크가 없습니다.');
    }
  }

  /// The watcher noticed a new link — remember it and reflect it in the tray so
  /// the user can pull it in from the menu or with the hotkey.
  void _onClipboardUrl(String url) {
    _pendingUrl = url;
    trayManager
        .setToolTip('복사한 링크를 가져올 수 있어요 (트레이 메뉴 · Ctrl+Alt+V)\n$url');
  }

  void _restoreWindow() {
    windowManager.show();
    windowManager.focus();
  }

  // ---- TrayListener ------------------------------------------------------

  @override
  void onTrayIconMouseDown() => _restoreWindow(); // left-click restores

  @override
  void onTrayIconRightMouseDown() => trayManager.popUpContextMenu();

  @override
  void onTrayMenuItemClick(MenuItem menuItem) {
    switch (menuItem.key) {
      case _menuKeyOpen:
        _restoreWindow();
        _onOpen?.call();
        break;
      case _menuKeyGrab:
        _grab();
        break;
      case _menuKeyQuit:
        _quit();
        break;
    }
  }

  // ---- WindowListener ----------------------------------------------------

  @override
  void onWindowClose() => _handleWindowClose();

  Future<void> _handleWindowClose() async {
    try {
      if (await windowManager.isPreventClose()) {
        await windowManager.hide();
        logDiag('tray', '창 닫기 → 트레이로 숨김');
      }
    } catch (e) {
      logDiag('tray', 'onWindowClose 처리 실패: $e');
    }
  }

  Future<void> _quit() async {
    try {
      await windowManager.setPreventClose(false);
      await trayManager.destroy();
      await windowManager.destroy();
    } catch (e) {
      logDiag('tray', '종료 처리 실패: $e');
    }
  }

  Future<void> dispose() async {
    if (!Platform.isWindows) return;
    _clipboard.stop();
    trayManager.removeListener(this);
    windowManager.removeListener(this);
    try {
      await hotKeyManager.unregisterAll();
    } catch (_) {}
    try {
      await trayManager.destroy();
    } catch (_) {}
  }
}
