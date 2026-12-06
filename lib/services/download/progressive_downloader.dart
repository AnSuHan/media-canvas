import 'dart:io';

import 'package:http/http.dart' as http;

/// Downloads a resolved video stream to a local file.
///
/// Works on the *direct, progressive* stream URL produced by the resolver
/// (a YouTube muxed mp4, a plain .mp4/.webm, …). Adaptive manifests (HLS
/// `.m3u8` / DASH `.mpd`) are made of many separate segments and can't be saved
/// as one file without remuxing, so [isDownloadableStream] reports them as not
/// downloadable and the UI refuses them up front.

/// True if [url] is a single progressive file we can stream straight to disk.
/// False for adaptive manifests (HLS / DASH), which aren't one file.
bool isDownloadableStream(String url) {
  final u = url.toLowerCase();
  if (u.contains('.m3u8') || u.contains('.mpd')) return false;
  return u.startsWith('http');
}

/// Builds a friendly, filesystem-safe file name for the download from the
/// item's [title] and the stream [url] (used to guess the extension).
///
/// When [version] (the app version) is given it's embedded before the
/// extension, e.g. `Clip_v1.0.1.mp4`. An optional [quality] label (e.g.
/// `720p`) is appended too, so files are self-describing.
String suggestFileName(String title, String url, {String? version, String? quality}) {
  var base = title.trim();
  if (base.isEmpty) base = 'video';
  // Strip characters illegal on Windows/Android file systems.
  base = base.replaceAll(RegExp(r'[\\/:*?"<>|]'), '_').trim();
  if (base.isEmpty) base = 'video';

  final ext = _extensionFromUrl(url) ?? 'mp4';
  // Drop any extension the title already carries so suffixes land correctly.
  if (base.toLowerCase().endsWith('.$ext')) {
    base = base.substring(0, base.length - ext.length - 1);
  }

  final q = (quality != null && quality.trim().isNotEmpty)
      ? '_${quality.replaceAll(RegExp(r'[\\/:*?"<>|\s]'), '')}'
      : '';
  final v = (version != null && version.trim().isNotEmpty) ? '_v${version.trim()}' : '';
  return '$base$q$v.$ext';
}

String? _extensionFromUrl(String url) {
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
  final ext = name.substring(dot + 1).toLowerCase();
  // Only accept plausible media extensions; otherwise let the caller default.
  const known = {'mp4', 'm4v', 'webm', 'mkv', 'mov', 'avi', 'flv', 'ts'};
  return known.contains(ext) ? ext : null;
}

/// The partial file a transfer writes until it completes.
String partPathFor(String savePath) => '$savePath.part';

/// Streams [url] into the file at [savePath], reporting progress.
///
/// Bytes go to `<savePath>.part`, renamed to [savePath] only once complete, so
/// an interrupted transfer never leaves a truncated file under the real name.
/// With [resume] (the default) an existing `.part` is continued with an HTTP
/// `Range` request; a server that ignores the range (200) restarts from zero.
///
/// [onProgress] receives bytes-received (including resumed bytes) and the total
/// size (null when the server doesn't say). Streaming chunk-by-chunk keeps even
/// a large video off the heap. [headers] are added to the request (Referer).
/// Throws on a non-2xx response or I/O error — closing [client] aborts.
Future<void> downloadToFile(
  String url,
  String savePath, {
  void Function(int received, int? total)? onProgress,
  http.Client? client,
  bool resume = true,
  Map<String, String>? headers,
}) async {
  final ownClient = client == null;
  final c = client ?? http.Client();
  final part = File(partPathFor(savePath));
  IOSink? sink;
  try {
    final have = resume && await part.exists() ? await part.length() : 0;
    final req = http.Request('GET', Uri.parse(url));
    req.headers['User-Agent'] =
        'Mozilla/5.0 (Windows NT 10.0; Win64; x64) AppleWebKit/537.36 '
        '(KHTML, like Gecko) Chrome/124.0 Safari/537.36';
    if (headers != null) req.headers.addAll(headers);
    if (have > 0) req.headers['Range'] = 'bytes=$have-';
    final resp = await c.send(req);
    if (resp.statusCode == 416 && have > 0) {
      // Range starts at/after the end: the .part already holds everything.
      await resp.stream.drain<void>();
      await part.rename(savePath);
      onProgress?.call(have, have);
      return;
    }
    if (resp.statusCode != 200 && resp.statusCode != 206) {
      throw HttpException('Download failed (HTTP ${resp.statusCode})');
    }
    final appending = have > 0 && resp.statusCode == 206;
    var received = appending ? have : 0;
    final length = resp.contentLength;
    final total = length == null ? null : length + received;
    sink = part.openWrite(mode: appending ? FileMode.append : FileMode.write);
    await for (final chunk in resp.stream) {
      sink.add(chunk);
      received += chunk.length;
      onProgress?.call(received, total);
    }
    await sink.flush();
    await sink.close();
    sink = null;
    final dest = File(savePath);
    if (await dest.exists()) await dest.delete();
    await part.rename(savePath);
  } finally {
    await sink?.close();
    if (ownClient) c.close();
  }
}
