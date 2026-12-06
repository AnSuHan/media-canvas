import 'package:flutter_test/flutter_test.dart';
import 'package:media_canvas/services/url_normalizer.dart';

void main() {
  test('strips tracking params, fragment, www, case, trailing slash, scheme',
      () {
    expect(
        normalizeUrl(
            'https://WWW.Site.com/a/b/?utm_source=x&id=3&fbclid=y#top'),
        'site.com/a/b?id=3');
    expect(normalizeUrl('http://site.com/a/b?id=3'), 'site.com/a/b?id=3');
  });
  test('keeps meaningful query params and non-default ports', () {
    expect(normalizeUrl('https://site.com:8443/watch?v=1&list=2'),
        'site.com:8443/watch?v=1&list=2');
  });
  test('YouTube short forms collapse to watch?v=', () {
    const k = 'youtube.com/watch?v=abc123';
    expect(normalizeUrl('https://youtu.be/abc123?si=xyz'), k);
    expect(normalizeUrl('https://www.youtube.com/shorts/abc123'), k);
    expect(
        normalizeUrl('https://m.youtube.com/watch?v=abc123&t=42&feature=share'),
        k);
  });
  test('non-http input is returned trimmed', () {
    expect(normalizeUrl(r'  C:\clips\a.mp4 '), r'C:\clips\a.mp4');
  });
}
