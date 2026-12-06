/// URL normalisation for the library's duplicate check (plan P2-DB).
///
/// Two links that differ only by tracking parameters, a fragment, `www.`, the
/// host's letter case or a trailing slash point at the same video, so they get
/// the same key and the library keeps one entry. The stored URL itself is kept
/// as the user gave it; only the key is normalised.
library;

/// Query parameters that only track where a click came from.
const _trackingParams = {
  'fbclid',
  'gclid',
  'dclid',
  'msclkid',
  'yclid',
  'igshid',
  'igsh',
  'mc_cid',
  'mc_eid',
  'ref_src',
  'ref_url',
  'si',
  'feature',
  'pp',
  's_cid',
  'spm',
  'share_source',
  'share_medium',
  'from_source',
};

bool _isTracking(String key) {
  final k = key.toLowerCase();
  return k.startsWith('utm_') || _trackingParams.contains(k);
}

/// The duplicate-check key for [url]. Non-http(s) or unparsable input is
/// returned trimmed and otherwise unchanged.
String normalizeUrl(String url) {
  final trimmed = url.trim();
  final uri = Uri.tryParse(trimmed);
  if (uri == null ||
      !(uri.isScheme('http') || uri.isScheme('https')) ||
      uri.host.isEmpty) {
    return trimmed;
  }
  var host = uri.host.toLowerCase();
  if (host.startsWith('www.')) host = host.substring(4);
  if (host == 'm.youtube.com') host = 'youtube.com';

  var path = uri.path;
  var query = <MapEntry<String, String>>[];
  try {
    uri.queryParametersAll.forEach((k, values) {
      if (_isTracking(k)) return;
      for (final v in values) {
        query.add(MapEntry(k, v));
      }
    });
  } catch (_) {
    query = [];
  }

  // youtu.be/<id> and /shorts/<id> are the same video as watch?v=<id>.
  if (host == 'youtu.be' && path.length > 1) {
    query.insert(0, MapEntry('v', path.substring(1).split('/').first));
    host = 'youtube.com';
    path = '/watch';
  } else if (host == 'youtube.com' && path.startsWith('/shorts/')) {
    query.insert(
        0, MapEntry('v', path.substring('/shorts/'.length).split('/').first));
    path = '/watch';
  }
  if (host == 'youtube.com' && path == '/watch') {
    query.removeWhere(
        (e) => e.key == 't'); // start time is not a different video
  }

  if (path.length > 1 && path.endsWith('/')) {
    path = path.substring(0, path.length - 1);
  }
  if (path.isEmpty) path = '/';

  final port = uri.hasPort &&
          !((uri.isScheme('http') && uri.port == 80) ||
              (uri.isScheme('https') && uri.port == 443))
      ? ':${uri.port}'
      : '';
  final q = query.isEmpty
      ? ''
      : '?${query.map((e) => '${Uri.encodeQueryComponent(e.key)}=${Uri.encodeQueryComponent(e.value)}').join('&')}';
  // http and https share a key: the same page served both ways is one link.
  return '$host$port$path$q';
}
