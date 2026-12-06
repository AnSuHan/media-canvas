/// Link/stream grabber model + rules for the in-app browser (feature F1).
///
/// This is a **link grabber**, not a DRM tool: it only ever surfaces plain
/// http(s) stream/link URLs the page already exposed. `blob:`, MSE-fed and
/// DRM-protected media can't be turned into a URL, so they're never grabbed —
/// the browser page fails those gracefully.
///
/// Classification + ad-filtering deliberately mirror media_url_resolver.dart so
/// a stream grabbed here behaves exactly like one the resolver would pick (same
/// ad hosts dropped, same extension→kind mapping).
library;

/// How a grabbed URL should be treated by the player / downloader.
enum GrabKind { hls, dash, progressive, video, link }

/// One grabbed URL plus its classification and an optional display label.
class GrabbedStream {
  final String url;
  final GrabKind kind;
  final String? label;
  const GrabbedStream({required this.url, required this.kind, this.label});
}

/// The outcome of a grab: the page it came from plus every distinct stream/link
/// found, most-explicit first (the element the user acted on, then sniffed).
class GrabResult {
  final String pageUrl;
  final String? pageTitle;
  final List<GrabbedStream> streams;
  const GrabResult({required this.pageUrl, this.pageTitle, required this.streams});
}

/// Substrings that mark a URL as an ad / tracker / analytics asset; any
/// candidate containing one is dropped so an ad is never grabbed as "the video".
// mirrors _adHostFragments in media_url_resolver.dart
const _adHostFragments = [
  'doubleclick.net',
  'googlesyndication.com',
  'googleadservices.com',
  'google-analytics.com',
  'googletagmanager.com',
  'googletagservices.com',
  '/pagead/',
  'adservice.',
  'ad.doubleclick',
  'imasdk.googleapis.com', // IMA ad SDK
  'innovid.com',
  'adsafeprotected.com',
  'moatads.com',
  'scorecardresearch.com',
  'amazon-adsystem.com',
  'adnxs.com',
  'serving-sys.com',
  '/vast', // VAST ad tag endpoints
  '/vmap',
];

/// Extensions the network sniffer treats as a media stream — the browser-facing
/// subset of the media extensions in media_url_resolver.dart.
const _mediaExtensions = {'m3u8', 'mpd', 'mp4', 'webm', 'm4v', 'mov', 'ts'};

/// True if [url] points at a known ad / tracker host or endpoint.
bool isAdUrl(String url) {
  final u = url.toLowerCase();
  return _adHostFragments.any(u.contains);
}

/// True if [url] looks like a directly-playable media stream — by extension, or
/// by an `.m3u8`/`.mpd` hint anywhere in the path/query (tokenised manifests).
bool looksLikeMediaUrl(String url) {
  final ext = _extensionOf(url);
  if (ext != null && _mediaExtensions.contains(ext)) return true;
  final u = url.toLowerCase();
  return u.contains('.m3u8') || u.contains('.mpd');
}

/// Classifies [url] into a [GrabKind] by file extension: `m3u8`→hls, `mpd`→dash,
/// `mp4/webm/mov/m4v`→progressive. A media URL with no telltale extension (e.g.
/// a `.ts` segment or a tokenised stream) is [GrabKind.video]; when [isLink] is
/// set (the URL came from an `<a href>`) an unrecognised URL is [GrabKind.link].
GrabKind kindForUrl(String url, {bool isLink = false}) {
  switch (_extensionOf(url)) {
    case 'm3u8':
      return GrabKind.hls;
    case 'mpd':
      return GrabKind.dash;
    case 'mp4':
    case 'm4v':
    case 'webm':
    case 'mov':
      return GrabKind.progressive;
  }
  return isLink ? GrabKind.link : GrabKind.video;
}

/// Builds a de-duplicated [GrabResult] from network-sniffed [candidates] plus an
/// optional [elementSrc] (the src/href of the element the user long-pressed /
/// right-clicked). The element src is listed first so the user's explicit pick
/// wins; ad/tracker URLs and non-http(s) targets (`blob:`, `data:`, …) drop out.
/// [elementIsLink] marks the src as an `<a href>` so a non-media target is a
/// [GrabKind.link] rather than a video.
GrabResult buildGrabResult({
  required String pageUrl,
  String? pageTitle,
  required Iterable<String> candidates,
  String? elementSrc,
  bool elementIsLink = false,
}) {
  final streams = <GrabbedStream>[];
  final seen = <String>{};

  void add(String? raw, {bool isLink = false}) {
    if (raw == null) return;
    final u = raw.trim();
    if (u.isEmpty || !_isGrabbable(u) || isAdUrl(u)) return;
    if (!seen.add(u)) return;
    streams.add(GrabbedStream(
      url: u,
      kind: kindForUrl(u, isLink: isLink),
      label: _labelFor(u),
    ));
  }

  add(elementSrc, isLink: elementIsLink); // the user's explicit target first
  for (final c in candidates) {
    add(c);
  }
  return GrabResult(pageUrl: pageUrl, pageTitle: pageTitle, streams: streams);
}

/// True only for plain http(s) URLs. `blob:`, `data:`, `javascript:` and
/// `about:` targets can't be handed to the player/downloader — MSE/DRM/blob
/// media is never grabbable — so they're rejected up front.
bool _isGrabbable(String url) {
  final u = url.toLowerCase();
  if (u.startsWith('blob:') ||
      u.startsWith('data:') ||
      u.startsWith('javascript:') ||
      u.startsWith('about:')) {
    return false;
  }
  return u.startsWith('http://') || u.startsWith('https://');
}

/// A short display label for [url]: its file name, else its host.
String? _labelFor(String url) {
  try {
    final uri = Uri.parse(url);
    final segs = uri.pathSegments.where((s) => s.isNotEmpty).toList();
    if (segs.isNotEmpty && segs.last.contains('.')) return segs.last;
    return uri.host.isEmpty ? null : uri.host;
  } catch (_) {
    return null;
  }
}

/// The lowercase file extension of a URL's path, or null if there isn't one.
String? _extensionOf(String url) {
  Uri? uri;
  try {
    uri = Uri.parse(url);
  } catch (_) {
    return null;
  }
  final path = uri.path;
  final slash = path.lastIndexOf('/');
  final name = slash >= 0 ? path.substring(slash + 1) : path;
  final dot = name.lastIndexOf('.');
  if (dot < 0 || dot == name.length - 1) return null;
  return name.substring(dot + 1).toLowerCase();
}
