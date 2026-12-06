import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:media_canvas/services/drm_detector.dart';

void main() {
  group('detectDrm HLS', () {
    test('plain AES-128 is not DRM', () {
      expect(
          detectDrm('#EXTM3U\n#EXT-X-KEY:METHOD=AES-128,URI="k.key"\n#EXTINF:4,\na.ts\n'),
          isNull);
      expect(
          detectDrm('#EXTM3U\n#EXT-X-KEY:METHOD=AES-128,URI="k",KEYFORMAT="identity"\n'),
          isNull);
      expect(detectDrm('#EXTM3U\n#EXT-X-KEY:METHOD=NONE\n'), isNull);
    });
    test('FairPlay / Widevine / SAMPLE-AES are DRM', () {
      expect(
          detectDrm('#EXTM3U\n#EXT-X-KEY:METHOD=SAMPLE-AES,URI="skd://x",'
              'KEYFORMAT="com.apple.streamingkeydelivery",KEYFORMATVERSIONS="1"\n'),
          'FairPlay');
      expect(
          detectDrm('#EXTM3U\n#EXT-X-SESSION-KEY:METHOD=SAMPLE-AES-CTR,URI="data:x",'
              'KEYFORMAT="urn:uuid:edef8ba9-79d6-4ace-a3c8-27dcd51d21ed"\n'),
          'Widevine');
      expect(detectDrm('#EXTM3U\n#EXT-X-KEY:METHOD=SAMPLE-AES,URI="k"\n'), 'SAMPLE-AES');
    });
  });

  group('detectDrm DASH', () {
    test('unprotected MPD', () {
      expect(detectDrm('<MPD><Period><AdaptationSet/></Period></MPD>'), isNull);
    });
    test('Widevine / PlayReady / generic CENC', () {
      expect(
          detectDrm('<MPD><ContentProtection schemeIdUri="urn:mpeg:dash:mp4protection:2011"/>'
              '<ContentProtection schemeIdUri="urn:uuid:EDEF8BA9-79D6-4ACE-A3C8-27DCD51D21ED"/></MPD>'),
          'Widevine');
      expect(
          detectDrm('<MPD><ContentProtection schemeIdUri="urn:uuid:9a04f079-9840-4286-ab92-e65be0885f95"/></MPD>'),
          'PlayReady');
      expect(
          detectDrm('<MPD><ContentProtection schemeIdUri="urn:mpeg:dash:mp4protection:2011" value="cenc"/></MPD>'),
          'CENC');
    });
  });

  test('streamDrmSystem follows the first master variant', () async {
    final client = MockClient((req) async {
      switch (req.url.path) {
        case '/master.m3u8':
          return http.Response(
              '#EXTM3U\n#EXT-X-STREAM-INF:BANDWIDTH=1000\nlow/index.m3u8\n', 200);
        case '/low/index.m3u8':
          return http.Response(
              '#EXTM3U\n#EXT-X-KEY:METHOD=SAMPLE-AES,URI="skd://k",'
              'KEYFORMAT="com.apple.streamingkeydelivery"\n', 200);
      }
      return http.Response('', 404);
    });
    expect(await streamDrmSystem('https://cdn.x/master.m3u8', client: client), 'FairPlay');
    expect(await streamDrmSystem('https://cdn.x/missing.m3u8', client: client), isNull);
    expect(await streamDrmSystem('https://cdn.x/a.mp4', client: client), isNull);
  });
}
