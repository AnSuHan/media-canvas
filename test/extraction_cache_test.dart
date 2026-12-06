import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:media_canvas/services/extraction_cache.dart';

void main() {
  final t0 = DateTime.utc(2026, 12, 6, 12);
  int secs(DateTime d) => d.millisecondsSinceEpoch ~/ 1000;

  group('expiryOf', () {
    test('reads googlevideo expire= seconds', () {
      final exp = t0.add(const Duration(hours: 6));
      expect(
          expiryOf(
              'https://r1.googlevideo.com/videoplayback?expire=${secs(exp)}&sig=x'),
          exp);
    });
    test('reads CloudFront Expires= case-insensitively and milliseconds', () {
      final exp = t0.add(const Duration(hours: 1));
      expect(expiryOf('https://d.cloudfront.net/a.m3u8?Expires=${secs(exp)}'),
          exp);
      expect(expiryOf('https://cdn.x/a.mp4?exp=${exp.millisecondsSinceEpoch}'),
          exp);
    });
    test('ignores implausible values and URLs without expiry', () {
      expect(expiryOf('https://cdn.x/a.mp4?e=1'), isNull);
      expect(expiryOf('https://cdn.x/a.mp4'), isNull);
      expect(expiryOf('https://cdn.x/a.mp4?expires=soon'), isNull);
    });
  });

  group('ExtractionCache', () {
    late DateTime now;
    late ExtractionCache cache;
    setUp(() {
      now = t0;
      cache = ExtractionCache(clock: () => now);
    });

    test('reuses a result within the default TTL, then expires it', () {
      cache.put('https://page/1', 'https://cdn/1.m3u8');
      now = t0.add(const Duration(minutes: 19));
      expect(cache.get('https://page/1'), 'https://cdn/1.m3u8');
      now = t0.add(const Duration(minutes: 20));
      expect(cache.get('https://page/1'), isNull);
    });

    test('trusts a declared expiry minus the safety margin', () {
      final exp = t0.add(const Duration(hours: 2));
      cache.put('p', 'https://cdn/v.mp4?expire=${secs(exp)}');
      now = t0.add(const Duration(minutes: 117));
      expect(cache.get('p'), isNotNull);
      now = t0.add(const Duration(minutes: 118));
      expect(cache.get('p'), isNull);
    });

    test('does not store direct links or already-expired streams', () {
      cache.put('https://cdn/a.mp4', 'https://cdn/a.mp4');
      expect(cache.get('https://cdn/a.mp4'), isNull);
      cache.put('p',
          'https://cdn/v.mp4?expire=${secs(t0.add(const Duration(minutes: 1)))}');
      expect(cache.get('p'), isNull);
    });

    test('resolve extracts once, invalidate and fresh force a new extract',
        () async {
      var calls = 0;
      Future<String> extract(String s) async => 'https://cdn/${++calls}.m3u8';
      expect(await cache.resolve('p', extract), 'https://cdn/1.m3u8');
      expect(await cache.resolve('p', extract), 'https://cdn/1.m3u8');
      cache.invalidate('p');
      expect(await cache.resolve('p', extract), 'https://cdn/2.m3u8');
      expect(
          await cache.resolve('p', extract, fresh: true), 'https://cdn/3.m3u8');
      expect(calls, 3);
    });
  });

  test('isExpiredStreamError', () {
    expect(
        isExpiredStreamError('ffmpeg: http: HTTP error 403 Forbidden'), isTrue);
    expect(isExpiredStreamError('Server returned 410 Gone'), isTrue);
    expect(isExpiredStreamError('Failed to recognize file format.'), isFalse);
    expect(isExpiredStreamError('frame 4030 decoded'), isFalse);
  });

  test('streamRefused: 403/410 refused, 206 and errors not', () async {
    String? sentReferer;
    final client = MockClient((req) async {
      sentReferer = req.headers['Referer'];
      final code = int.parse(req.url.queryParameters['c']!);
      return http.Response('', code);
    });
    expect(
        await streamRefused('https://cdn/v?c=403',
            referer: 'https://p/', client: client),
        isTrue);
    expect(sentReferer, 'https://p/');
    expect(await streamRefused('https://cdn/v?c=410', client: client), isTrue);
    expect(await streamRefused('https://cdn/v?c=206', client: client), isFalse);
    final failing = MockClient((_) async => throw Exception('offline'));
    expect(await streamRefused('https://cdn/v', client: failing), isFalse);
  });
}
