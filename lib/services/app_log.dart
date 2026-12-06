import 'dart:async';

/// A tiny in-app diagnostic log so the user can see *why* a video failed to
/// play or download, right inside the app (no console needed).
///
/// Every interesting step — page resolution, the impersonation probe, the local
/// proxy spawning yt-dlp, libmpv's own errors, download exit codes — appends a
/// timestamped line here. The log viewer ([LogPage]) renders these and lets the
/// user copy them.
///
/// Deliberately depends on `dart:async` only (no Flutter), so the lowest-level
/// services can record to it without pulling in UI dependencies.
class AppLog {
  AppLog._();
  static final AppLog instance = AppLog._();

  static const _max = 800;
  final List<String> _lines = [];
  final _changes = StreamController<void>.broadcast();

  /// Notifies whenever a line is added or the log is cleared.
  Stream<void> get changes => _changes.stream;

  List<String> get lines => List.unmodifiable(_lines);

  /// Appends a timestamped `HH:mm:ss.mmm [tag] message` line.
  ///
  /// Every message is run through [maskText] first, so a signed stream URL's
  /// token/expiry can never end up in a saved log — no matter which call site
  /// (or yt-dlp/libmpv passthrough) produced it. Masking happens here, centrally,
  /// rather than at each call site, so a new logging site can't leak by omission.
  void log(String tag, String message) {
    final t = DateTime.now().toIso8601String();
    // keep just the HH:mm:ss.mmm part
    final hms = t.length >= 23 ? t.substring(11, 23) : t;
    _lines.add('$hms [$tag] ${maskText(message)}');
    if (_lines.length > _max) _lines.removeRange(0, _lines.length - _max);
    if (!_changes.isClosed) _changes.add(null);
  }

  void clear() {
    _lines.clear();
    if (!_changes.isClosed) _changes.add(null);
  }

  /// The whole log as one string (for copy-to-clipboard).
  String dump() => _lines.join('\n');
}

/// Convenience shorthand used throughout the services.
void logDiag(String tag, String message) => AppLog.instance.log(tag, message);

// ---- URL token masking (privacy: never log a working signed URL) ----------

/// Query-parameter names whose values are secrets we must never write to the
/// log — signed-URL tokens, expiry stamps, HMACs. Matched case-insensitively,
/// exactly; see [_sensitiveKeyFragments] for substring matches.
const _sensitiveQueryKeys = {
  'token', 'sig', 'signature', 'key', 'keyid', 'key-pair-id', 'hmac', 'hdnts',
  'hdnea', 'exp', 'expires', 'e', 'policy', 'auth', 'authorization', 'secret',
  'password', 'pwd', 'credential', 'x-amz-signature', 'x-amz-credential',
  'x-amz-security-token', 'x-goog-signature',
};

/// Substrings that mark a query-parameter name as sensitive (covers vendor
/// variants like `hmacsig`, `authtoken`, `expiretime`).
const _sensitiveKeyFragments = [
  'sig', 'token', 'hmac', 'secret', 'passwd', 'password', 'policy', 'auth',
  'expire', 'credential',
];

bool _isSensitiveQueryKey(String key) {
  final k = key.toLowerCase();
  if (_sensitiveQueryKeys.contains(k)) return true;
  return _sensitiveKeyFragments.any(k.contains);
}

String _decodeKey(String s) {
  try {
    return Uri.decodeQueryComponent(s);
  } catch (_) {
    return s;
  }
}

/// Returns [url] with the values of sensitive query parameters replaced by
/// `***`. Host and path are preserved (useful for diagnosis); a string without
/// a query — a local file path, a loopback proxy URL, plain text — is returned
/// unchanged. Pure string surgery so an already-encoded query isn't re-encoded.
String maskUrl(String url) {
  final qIndex = url.indexOf('?');
  if (qIndex < 0) return url;
  final hashIndex = url.indexOf('#', qIndex);
  final head = url.substring(0, qIndex + 1); // includes '?'
  final query =
      hashIndex >= 0 ? url.substring(qIndex + 1, hashIndex) : url.substring(qIndex + 1);
  final fragment = hashIndex >= 0 ? url.substring(hashIndex) : '';
  final masked = query.split('&').map((pair) {
    if (pair.isEmpty) return pair;
    final eq = pair.indexOf('=');
    if (eq <= 0) return pair;
    final rawKey = pair.substring(0, eq);
    return _isSensitiveQueryKey(_decodeKey(rawKey)) ? '$rawKey=***' : pair;
  }).join('&');
  return '$head$masked$fragment';
}

/// Any http(s) URL embedded in [text]. Excludes whitespace, quotes, angle
/// brackets and parentheses so a URL wrapped in `(…)` in a log message doesn't
/// swallow the closing paren.
final _urlInText = RegExp("https?://[^\\s\"'<>()]+", caseSensitive: false);

/// Masks every signed URL found inside an arbitrary log message (yt-dlp stderr,
/// libmpv errors, our own strings) via [maskUrl].
String maskText(String text) =>
    text.replaceAllMapped(_urlInText, (m) => maskUrl(m.group(0)!));
