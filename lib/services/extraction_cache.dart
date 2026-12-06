/// Short-lived cache of "page/link URL → extracted stream URL" (plan P1-CACHE).
///
/// Extracting a stream (resolver, YouTube API, yt-dlp) is slow, so a stream
/// that was just resolved is reused while it's still valid — re-opening the
/// same item, a board reload, or several copies of one link don't re-extract.
///
/// Signed CDN URLs expire. When the URL carries its own expiry (`expire=`,
/// `expires=`, `exp=`, `e=`, CloudFront `Expires=`) the entry is trusted until
/// shortly before that moment; otherwise a conservative [defaultTtl] applies.
/// The player's 403 recovery calls [invalidate] so the next resolve is fresh.
library;

import 'package:http/http.dart' as http;

class CachedStream {
  final String streamUrl;
  final DateTime extractedAt;
  final DateTime expiresAt;
  const CachedStream({
    required this.streamUrl,
    required this.extractedAt,
    required this.expiresAt,
  });
}

class ExtractionCache {
  ExtractionCache({
    this.defaultTtl = const Duration(minutes: 20),
    this.safetyMargin = const Duration(minutes: 2),
    DateTime Function()? clock,
  }) : _now = clock ?? DateTime.now;

  /// Shared instance used by the board.
  static final ExtractionCache instance = ExtractionCache();

  /// Lifetime for a stream URL that doesn't state its own expiry.
  final Duration defaultTtl;

  /// A self-declared expiry is cut short by this much, so a stream isn't handed
  /// to the player seconds before the CDN starts refusing it.
  final Duration safetyMargin;

  final DateTime Function() _now;
  final Map<String, CachedStream> _entries = {};

  /// The cached stream for [source] if it's still valid, else null (and the
  /// stale entry is dropped).
  String? get(String source) {
    final e = _entries[source];
    if (e == null) return null;
    if (!_now().isBefore(e.expiresAt)) {
      _entries.remove(source);
      return null;
    }
    return e.streamUrl;
  }

  /// Remembers [streamUrl] as the extraction result for [source]. A stream
  /// identical to its source (a direct link — nothing was extracted) or one
  /// that is already expired is not stored.
  void put(String source, String streamUrl) {
    if (streamUrl == source) return;
    final now = _now();
    final declared = expiryOf(streamUrl);
    final expiresAt = declared != null
        ? declared.subtract(safetyMargin)
        : now.add(defaultTtl);
    if (!now.isBefore(expiresAt)) return;
    _entries[source] = CachedStream(
        streamUrl: streamUrl, extractedAt: now, expiresAt: expiresAt);
  }

  /// Forgets [source] so the next resolve extracts again (403 recovery).
  void invalidate(String source) => _entries.remove(source);

  void clear() => _entries.clear();

  /// Resolves [source] through the cache: a valid entry is returned as-is,
  /// otherwise [extract] runs and its result is cached. [fresh] skips the
  /// lookup (but still stores the new result).
  Future<String> resolve(
    String source,
    Future<String> Function(String source) extract, {
    bool fresh = false,
  }) async {
    if (!fresh) {
      final hit = get(source);
      if (hit != null) return hit;
    }
    final url = await extract(source);
    put(source, url);
    return url;
  }
}

/// Query keys CDNs use for a Unix-seconds expiry stamp.
const _expiryKeys = ['expire', 'expires', 'exp', 'e', 'x-expires'];

/// The expiry a signed stream URL declares, if any. Accepts Unix seconds (or
/// milliseconds) in one of [_expiryKeys], matched case-insensitively. Values
/// that aren't plausible timestamps (e.g. `e=1` used as a flag) are ignored.
DateTime? expiryOf(String url) {
  final uri = Uri.tryParse(url);
  if (uri == null) return null;
  Map<String, String> params;
  try {
    params = uri.queryParameters;
  } catch (_) {
    return null; // malformed percent-encoding
  }
  final lower = {for (final e in params.entries) e.key.toLowerCase(): e.value};
  for (final key in _expiryKeys) {
    final raw = lower[key];
    if (raw == null) continue;
    final n = int.tryParse(raw.trim());
    if (n == null) continue;
    // 2001-09-09 .. 2286 in seconds; larger values are taken as milliseconds.
    if (n >= 1000000000 && n < 10000000000) {
      return DateTime.fromMillisecondsSinceEpoch(n * 1000, isUtc: true);
    }
    if (n >= 1000000000000 && n < 10000000000000) {
      return DateTime.fromMillisecondsSinceEpoch(n, isUtc: true);
    }
  }
  return null;
}

/// Whether a player error/log line means the stream URL was refused because
/// its signature/token is no longer valid (expired → re-extract), as opposed
/// to a format/codec problem that re-extraction won't fix.
bool isExpiredStreamError(String text) {
  final s = text.toLowerCase();
  return RegExp(r'\b(401|403|410)\b').hasMatch(s) ||
      s.contains('forbidden') ||
      s.contains('unauthorized');
}

/// Whether the CDN now refuses [streamUrl] (401/403/410) when requested the
/// way libmpv does — used after a "Failed to open" to recognise an expired
/// signed URL. Network errors and any other status return false.
Future<bool> streamRefused(String streamUrl,
    {String? referer, http.Client? client}) async {
  final own = client == null;
  final c = client ?? http.Client();
  try {
    final resp = await c.get(Uri.parse(streamUrl), headers: {
      'Range': 'bytes=0-1',
      if (referer != null) 'Referer': referer,
    }).timeout(const Duration(seconds: 8));
    return resp.statusCode == 401 ||
        resp.statusCode == 403 ||
        resp.statusCode == 410;
  } catch (_) {
    return false;
  } finally {
    if (own) c.close();
  }
}
