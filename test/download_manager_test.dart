// Download queue tests against a local HTTP server that streams slowly, so a
// transfer can be paused part-way and resumed with an HTTP Range request.

import 'dart:async';
import 'dart:io';
import 'dart:typed_data';

import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:media_canvas/services/db/app_database.dart';
import 'package:media_canvas/services/download/download.dart';
import 'package:media_canvas/services/download_manager.dart';

void main() {
  late HttpServer server;
  late Directory tmp;
  late AppDatabase db;
  final payload = Uint8List.fromList(List.generate(400 * 1024, (i) => i % 251));
  final ranges = <String?>[];

  setUp(() async {
    tmp = await Directory.systemTemp.createTemp('mc_dl_test');
    db = AppDatabase(NativeDatabase.memory());
    ranges.clear();
    server = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
    server.listen((req) async {
      final range = req.headers.value('range');
      ranges.add(range);
      var start = 0;
      if (range != null) {
        start = int.parse(RegExp(r'bytes=(\d+)-').firstMatch(range)!.group(1)!);
        req.response.statusCode = 206;
        req.response.headers.set('Content-Range',
            'bytes $start-${payload.length - 1}/${payload.length}');
      }
      req.response.contentLength = payload.length - start;
      try {
        // 16 KiB every 20 ms (~0.5 s for the whole file).
        for (var i = start; i < payload.length; i += 16 * 1024) {
          final end = (i + 16 * 1024).clamp(0, payload.length);
          req.response.add(payload.sublist(i, end));
          await req.response.flush();
          await Future<void>.delayed(const Duration(milliseconds: 20));
        }
        await req.response.close();
      } catch (_) {}
    });
  });

  tearDown(() async {
    await server.close(force: true);
    await db.close();
    if (await tmp.exists()) await tmp.delete(recursive: true);
  });

  String url() => 'http://127.0.0.1:${server.port}/v.mp4';

  Future<DownloadRecord> waitFor(
      DownloadManager m, int id, bool Function(DownloadRecord r) test) async {
    final deadline = DateTime.now().add(const Duration(seconds: 10));
    while (DateTime.now().isBefore(deadline)) {
      final r = m.records.firstWhere((e) => e.id == id);
      if (test(r)) return r;
      await Future<void>.delayed(const Duration(milliseconds: 10));
    }
    throw TimeoutException('download #$id never matched');
  }

  test('runs to completion and writes the file', () async {
    final m = DownloadManager(db: db);
    final path = '${tmp.path}/a.mp4';
    final rec = await m.enqueue(
        sourceUrl: 'https://page',
        title: 'A',
        option: DownloadOption(label: '원본', url: url(), adaptive: false),
        savePath: path);
    final done =
        await waitFor(m, rec.id, (r) => r.state == DownloadStatus.done);
    expect(done.progress, 1);
    expect(await File(path).readAsBytes(), payload);
    expect(await File('$path.part').exists(), isFalse);
  });

  test('pause keeps the .part, resume continues with a Range request',
      () async {
    final m = DownloadManager(db: db);
    final path = '${tmp.path}/b.mp4';
    final rec = await m.enqueue(
        sourceUrl: 'https://page',
        title: 'B',
        option: DownloadOption(label: '원본', url: url(), adaptive: false),
        savePath: path);
    await waitFor(m, rec.id, (r) => r.progress > 0.3);
    await m.pause(rec.id);
    await waitFor(m, rec.id, (r) => r.state == DownloadStatus.paused);
    final partLen = await File('$path.part').length();
    expect(partLen, greaterThan(0));
    expect(partLen, lessThan(payload.length));

    await m.resume(rec.id);
    await waitFor(m, rec.id, (r) => r.state == DownloadStatus.done);
    expect(ranges.last, startsWith('bytes='));
    expect(await File(path).readAsBytes(), payload);
  });

  test('cancel deletes the partial file', () async {
    final m = DownloadManager(db: db);
    final path = '${tmp.path}/c.mp4';
    final rec = await m.enqueue(
        sourceUrl: 'https://page',
        title: 'C',
        option: DownloadOption(label: '원본', url: url(), adaptive: false),
        savePath: path);
    await waitFor(m, rec.id, (r) => r.progress > 0.2);
    await m.cancel(rec.id);
    await waitFor(m, rec.id, (r) => r.state == DownloadStatus.cancelled);
    expect(await File('$path.part').exists(), isFalse);
    expect(await File(path).exists(), isFalse);
  });

  test('downloads interrupted by a restart come back paused', () async {
    final m = DownloadManager(db: db);
    final rec = await m.enqueue(
        sourceUrl: 'https://page',
        title: 'D',
        option: DownloadOption(label: '원본', url: url(), adaptive: false),
        savePath: '${tmp.path}/d.mp4');
    await waitFor(m, rec.id, (r) => r.progress > 0.2);
    // A second manager over the same database = the app after a restart.
    final after = DownloadManager(db: db);
    expect(await after.init(), 1);
    expect(after.records.single.state, DownloadStatus.paused);
    await m.cancel(rec.id);
    await waitFor(m, rec.id, (r) => r.state == DownloadStatus.cancelled);
  });

  test('runs at most maxConcurrent at once', () async {
    final m = DownloadManager(db: db, maxConcurrent: 2);
    final ids = <int>[];
    for (var i = 0; i < 3; i++) {
      ids.add((await m.enqueue(
              sourceUrl: 'https://page',
              title: 'E$i',
              option: DownloadOption(label: '원본', url: url(), adaptive: false),
              savePath: '${tmp.path}/e$i.mp4'))
          .id);
    }
    await Future<void>.delayed(const Duration(milliseconds: 100));
    expect(m.records.where((r) => r.state == DownloadStatus.running).length, 2);
    for (final id in ids) {
      await waitFor(m, id, (r) => r.state == DownloadStatus.done);
    }
  });

  test('DownloadOption survives a JSON round-trip', () {
    const o = DownloadOption(
        label: '720p',
        url: 'https://cdn/v.m3u8',
        adaptive: true,
        height: 720,
        dashBandwidth: 900,
        ytdlpUrl: 'https://page',
        ytdlpFormat: 'best',
        impersonate: true,
        referer: 'https://page');
    final back = DownloadOption.fromJson(o.toJson());
    expect(back.label, '720p');
    expect(back.adaptive, isTrue);
    expect(back.height, 720);
    expect(back.dashBandwidth, 900);
    expect(back.isYtDlp, isTrue);
    expect(back.impersonate, isTrue);
    expect(back.referer, 'https://page');
  });
}
