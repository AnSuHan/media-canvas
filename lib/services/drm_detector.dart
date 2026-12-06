/// DRM detection gate (plan P2-DRM).
///
/// Media Canvas does not support DRM-protected content. Instead of letting the
/// player or downloader fail slowly (or produce a garbled file), an adaptive
/// manifest is checked up front and the user gets a clear "DRM 보호 콘텐츠는
/// 지원하지 않아요" message.
///
/// Plain HLS AES-128 (`METHOD=AES-128` with no key format, or the `identity`
/// key format) is ordinary encryption whose key the page serves openly; the
/// player and the built-in assembler handle it, so it is **not** DRM.
library;

import 'package:http/http.dart' as http;

/// Thrown when a stream is DRM-protected; its message is user-facing.
class DrmProtectedException implements Exception {
  const DrmProtectedException(this.system);

  /// Which DRM was detected (Widevine, PlayReady, FairPlay, CENC …).
  final String system;

  @override
  String toString() => 'DRM 보호 콘텐츠($system)는 지원하지 않아요.';
}

const _systemsByMarker = {
  // Widevine
  'edef8ba9-79d6-4ace-a3c8-27dcd51d21ed': 'Widevine',
  'com.widevine': 'Widevine',
  // PlayReady
  '9a04f079-9840-4286-ab92-e65be0885f95': 'PlayReady',
  'com.microsoft.playready': 'PlayReady',
  // FairPlay
  '94ce86fb-07ff-4f43-adb8-93d2fa968ca2': 'FairPlay',
  'com.apple.streamingkeydelivery': 'FairPlay',
  'com.apple.fps': 'FairPlay',
};

/// The DRM system a manifest (HLS playlist or DASH MPD text) declares, or
/// null if it is unprotected or uses only plain AES-128.
String? detectDrm(String manifest) {
  if (manifest.trimLeft().startsWith('#EXTM3U')) return _detectHls(manifest);
  if (manifest.contains('<MPD')) return _detectDash(manifest);
  return null;
}

String? _detectHls(String text) {
  for (final raw in text.split('\n')) {
    final line = raw.trim();
    if (!line.startsWith('#EXT-X-KEY:') && !line.startsWith('#EXT-X-SESSION-KEY:')) {
      continue;
    }
    final upper = line.toUpperCase();
    final method = RegExp(r'METHOD=([A-Z0-9-]+)').firstMatch(upper)?.group(1);
    if (method == null || method == 'NONE') continue;
    final keyFormat =
        RegExp(r'KEYFORMAT="([^"]*)"', caseSensitive: false).firstMatch(line)?.group(1);
    final system = _systemFor('${keyFormat ?? ''} $line');
    if (system != null) return system;
    if (method == 'AES-128' &&
        (keyFormat == null || keyFormat.toLowerCase() == 'identity')) {
      continue; // plain AES-128: not DRM
    }
    if (method.startsWith('SAMPLE-AES')) return 'SAMPLE-AES';
  }
  return null;
}

String? _detectDash(String text) {
  final protections =
      RegExp(r'<(?:\w+:)?ContentProtection\b[^>]*>', caseSensitive: false)
          .allMatches(text)
          .map((m) => m.group(0)!)
          .toList();
  if (protections.isEmpty) return null;
  for (final p in protections) {
    final system = _systemFor(p);
    if (system != null) return system;
  }
  // Only the generic "mp4protection" (CENC) descriptor: still encrypted.
  return 'CENC';
}

String? _systemFor(String text) {
  final lower = text.toLowerCase();
  for (final e in _systemsByMarker.entries) {
    if (lower.contains(e.key)) return e.value;
  }
  return null;
}

/// Fetches the adaptive manifest at [url] and reports its DRM system, if any.
/// For an HLS master playlist the first variant is checked too (keys live in
/// the media playlists). Network errors yield null — the gate never blocks a
/// stream it couldn't inspect.
Future<String?> streamDrmSystem(String url, {http.Client? client}) async {
  final lower = url.toLowerCase();
  if (!lower.contains('.m3u8') && !lower.contains('.mpd')) return null;
  final own = client == null;
  final c = client ?? http.Client();
  try {
    final text = await _get(c, url);
    if (text == null) return null;
    final direct = detectDrm(text);
    if (direct != null) return direct;
    if (text.contains('#EXT-X-STREAM-INF')) {
      final variant = _firstVariant(text, Uri.parse(url));
      if (variant != null) {
        final media = await _get(c, variant);
        if (media != null) return detectDrm(media);
      }
    }
    return null;
  } catch (_) {
    return null;
  } finally {
    if (own) c.close();
  }
}

Future<String?> _get(http.Client c, String url) async {
  final resp = await c.get(Uri.parse(url), headers: const {
    'User-Agent': 'Mozilla/5.0 (Windows NT 10.0; Win64; x64) AppleWebKit/537.36 '
        '(KHTML, like Gecko) Chrome/124.0 Safari/537.36',
  }).timeout(const Duration(seconds: 10));
  return resp.statusCode == 200 ? resp.body : null;
}

String? _firstVariant(String master, Uri base) {
  final lines = master.split('\n').map((l) => l.trim()).toList();
  for (var i = 0; i < lines.length - 1; i++) {
    if (!lines[i].startsWith('#EXT-X-STREAM-INF')) continue;
    for (var j = i + 1; j < lines.length; j++) {
      final l = lines[j];
      if (l.isEmpty || l.startsWith('#')) continue;
      return base.resolve(l).toString();
    }
  }
  return null;
}
