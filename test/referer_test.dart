import 'package:flutter_test/flutter_test.dart';
import 'package:media_canvas/models/media_item.dart';
import 'package:media_canvas/services/board_controller.dart';

MediaItem _net(String source, {String? referer}) => MediaItem(
    id: 'a',
    kind: MediaKind.video,
    sourceKind: SourceKind.network,
    source: source,
    referer: referer);

void main() {
  test('page link resolved to a CDN stream sends the page as Referer', () {
    expect(
        BoardController.refererFor(
            _net('https://site.x/watch/1'), 'https://cdn.y/v.m3u8'),
        'https://site.x/watch/1');
  });
  test('stored referer (grabbed stream) is used', () {
    final it = _net('https://cdn.y/v.mp4', referer: 'https://site.x/page');
    expect(BoardController.refererFor(it, 'https://cdn.y/v.mp4'),
        'https://site.x/page');
  });
  test('ad-filtered local playlist keeps the Referer', () {
    expect(
        BoardController.refererFor(
            _net('https://site.x/p'), r'C:\tmp\mc_hls_1.m3u8'),
        'https://site.x/p');
  });
  test('no Referer for direct links, proxy, YouTube or local files', () {
    expect(
        BoardController.refererFor(
            _net('https://cdn.y/v.mp4'), 'https://cdn.y/v.mp4'),
        isNull);
    expect(
        BoardController.refererFor(
            _net('https://site.x/p'), 'http://127.0.0.1:5000/s/abc'),
        isNull);
    expect(
        BoardController.refererFor(
            _net('https://youtu.be/abc'), 'https://r1.googlevideo.com/x'),
        isNull);
    final file = MediaItem(
        id: 'f',
        kind: MediaKind.video,
        sourceKind: SourceKind.file,
        source: r'C:\a.mp4');
    expect(BoardController.refererFor(file, 'file:///C:/a.mp4'), isNull);
  });
  test('referer survives JSON round-trip and is omitted when null', () {
    final it = _net('https://cdn.y/v.mp4', referer: 'https://site.x/page');
    expect(MediaItem.fromJson(it.toJson()).referer, 'https://site.x/page');
    expect(
        _net('https://cdn.y/v.mp4').toJson().containsKey('referer'), isFalse);
  });
}
