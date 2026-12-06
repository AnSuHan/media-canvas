import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:drift/drift.dart';
import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;

import 'app_log.dart';
import 'db/app_database.dart';
import 'download/download.dart';
import 'ytdlp.dart';

/// Where a queued download stands.
enum DownloadStatus { queued, running, paused, failed, done, cancelled }

extension DownloadRecordX on DownloadRecord {
  DownloadStatus get state =>
      DownloadStatus.values.asNameMap()[status] ?? DownloadStatus.failed;
  DownloadOption get downloadOption =>
      DownloadOption.fromJson(jsonDecode(option) as Map<String, dynamic>);
  bool get isActive =>
      state == DownloadStatus.queued || state == DownloadStatus.running;
  bool get canResume =>
      state == DownloadStatus.paused || state == DownloadStatus.failed;
}

/// A transfer in flight, so it can be paused or cancelled.
class _Job {
  final http.Client client = http.Client();
  Process? process;
  bool pause = false;
  bool cancel = false;
  DateTime lastSave = DateTime.fromMillisecondsSinceEpoch(0);

  void stop() {
    client.close();
    process?.kill();
  }
}

/// The download queue (plan P1-DL).
///
/// Replaces the old one-at-a-time blocking dialog: downloads are queued, run
/// [maxConcurrent] at a time in the background, report progress, and can be
/// paused, resumed and cancelled. Every download is a [DownloadRecord] in the
/// database, so after a restart an interrupted one is offered for resuming.
///
/// Resuming continues where the transfer stopped: progressive files from the
/// `.part` length (HTTP Range), HLS/DASH from the last completed segment, and
/// yt-dlp from its own `.part` (`--continue`).
class DownloadManager extends ChangeNotifier {
  DownloadManager({AppDatabase? db, this.maxConcurrent = 2}) : _dbOverride = db;

  static final DownloadManager instance = DownloadManager();

  final AppDatabase? _dbOverride;
  AppDatabase get _db => _dbOverride ?? AppDatabase.instance;

  /// How many downloads run at once.
  final int maxConcurrent;

  final List<DownloadRecord> _records = [];
  final Map<int, _Job> _jobs = {};
  Future<int>? _init;

  /// All downloads, newest first.
  List<DownloadRecord> get records => List.unmodifiable(_records);

  /// Downloads queued or running right now.
  int get activeCount => _records.where((r) => r.isActive).length;

  /// Loads the queue. Downloads that were queued or running when the app last
  /// closed are marked paused; returns how many, so the UI can offer to resume.
  Future<int> init() => _init ??= _load();

  Future<int> _load() async {
    final t = _db.downloadRecords;
    final rows = await (_db.select(t)
          ..orderBy([(r) => OrderingTerm.desc(r.createdAt)]))
        .get();
    var interrupted = 0;
    for (final r in rows) {
      var rec = r;
      if (r.isActive) {
        interrupted++;
        rec = r.copyWith(status: DownloadStatus.paused.name);
        await _save(rec);
      }
      _records.add(rec);
    }
    if (interrupted > 0) logDiag('download', '중단된 다운로드 $interrupted건');
    notifyListeners();
    return interrupted;
  }

  /// Adds a download to the queue and starts it when a slot is free.
  Future<DownloadRecord> enqueue({
    required String sourceUrl,
    required String title,
    required DownloadOption option,
    required String savePath,
  }) async {
    await init();
    final now = DateTime.now();
    final id = await _db.into(_db.downloadRecords).insert(
          DownloadRecordsCompanion.insert(
            sourceUrl: sourceUrl,
            title: Value(title),
            option: jsonEncode(option.toJson()),
            savePath: savePath,
            status: DownloadStatus.queued.name,
            createdAt: now,
            updatedAt: now,
          ),
        );
    final rec = await (_db.select(_db.downloadRecords)
          ..where((r) => r.id.equals(id)))
        .getSingle();
    _records.insert(0, rec);
    logDiag('download', '대기열 추가 #$id ${option.label} → $savePath');
    notifyListeners();
    _pump();
    return rec;
  }

  /// Pauses a queued or running download; its partial data is kept.
  Future<void> pause(int id) async {
    final job = _jobs[id];
    if (job != null) {
      job.pause = true;
      job.stop();
      return; // the run loop records the paused state
    }
    final rec = _byId(id);
    if (rec != null && rec.state == DownloadStatus.queued) {
      await _update(rec.copyWith(status: DownloadStatus.paused.name));
    }
  }

  /// Puts a paused or failed download back in the queue.
  Future<void> resume(int id) async {
    final rec = _byId(id);
    if (rec == null || !rec.canResume) return;
    await _update(rec.copyWith(
        status: DownloadStatus.queued.name, error: const Value(null)));
    _pump();
  }

  /// Resumes every paused or failed download.
  Future<void> resumeAll() async {
    for (final r in [..._records]) {
      if (r.canResume) await resume(r.id);
    }
  }

  /// Stops a download and deletes its partial file.
  Future<void> cancel(int id) async {
    final job = _jobs[id];
    if (job != null) {
      job.cancel = true;
      job.stop();
      return;
    }
    final rec = _byId(id);
    if (rec == null || rec.state == DownloadStatus.done) return;
    await _deletePartials(rec);
    await _update(rec.copyWith(status: DownloadStatus.cancelled.name));
  }

  /// Removes a finished/cancelled/failed entry from the list (the saved file
  /// itself is kept). Active downloads are cancelled first.
  Future<void> remove(int id) async {
    final rec = _byId(id);
    if (rec == null) return;
    if (rec.isActive || rec.state == DownloadStatus.paused) {
      await cancel(id);
      while (_jobs.containsKey(id)) {
        await Future<void>.delayed(const Duration(milliseconds: 50));
      }
    }
    await (_db.delete(_db.downloadRecords)..where((r) => r.id.equals(id))).go();
    _records.removeWhere((r) => r.id == id);
    notifyListeners();
  }

  // ---- Queue -------------------------------------------------------------

  void _pump() {
    final running = _jobs.length;
    if (running >= maxConcurrent) return;
    final next = _records.reversed // oldest queued first
        .where(
            (r) => r.state == DownloadStatus.queued && !_jobs.containsKey(r.id))
        .take(maxConcurrent - running)
        .toList();
    for (final r in next) {
      unawaited(_run(r));
    }
  }

  Future<void> _run(DownloadRecord start) async {
    final job = _Job();
    _jobs[start.id] = job;
    var rec = start.copyWith(status: DownloadStatus.running.name);
    await _update(rec);
    final option = rec.downloadOption;
    logDiag('download', '#${rec.id} 시작(${rec.receivedBytes}B 이어받기 가능)');

    void progress(double? fraction,
        {int? received, int? total, int? segments}) {
      rec = rec.copyWith(
        progress: fraction ?? rec.progress,
        receivedBytes: received ?? rec.receivedBytes,
        totalBytes: total == null ? const Value.absent() : Value(total),
        segmentsDone: segments ?? rec.segmentsDone,
      );
      _replace(rec);
      final now = DateTime.now();
      if (now.difference(job.lastSave) > const Duration(seconds: 1)) {
        job.lastSave = now;
        unawaited(_save(rec));
      }
      notifyListeners();
    }

    try {
      String written;
      if (option.isYtDlp) {
        written = await ytDlpDownload(
          option.ytdlpUrl!,
          rec.savePath,
          format: option.ytdlpFormat,
          impersonate: option.impersonate,
          referer: option.referer,
          onStart: (p) {
            job.process = p;
            if (job.pause || job.cancel) p.kill();
          },
          onProgress: (f) => progress(f),
        );
      } else if (option.adaptive) {
        written = await downloadAdaptiveStream(
          option.url,
          rec.savePath,
          client: job.client,
          dashBandwidth: option.dashBandwidth,
          resumeSegments: rec.segmentsDone,
          resumeBytes: rec.receivedBytes,
          onProgress: (done, total) =>
              progress(total > 0 ? done / total : null),
          onCheckpoint: (segments, bytes) =>
              progress(null, received: bytes, segments: segments),
        );
      } else {
        await downloadToFile(
          option.url,
          rec.savePath,
          client: job.client,
          headers: option.referer == null ? null : {'Referer': option.referer!},
          onProgress: (received, total) => progress(
              total != null && total > 0 ? received / total : null,
              received: received,
              total: total),
        );
        written = rec.savePath;
      }
      rec = rec.copyWith(
          status: DownloadStatus.done.name, progress: 1, savePath: written);
      logDiag('download', '#${rec.id} 완료 → $written');
    } catch (e) {
      if (job.cancel) {
        await _deletePartials(rec);
        rec = rec.copyWith(status: DownloadStatus.cancelled.name);
      } else if (job.pause) {
        rec = rec.copyWith(status: DownloadStatus.paused.name);
        logDiag('download', '#${rec.id} 일시정지');
      } else {
        rec = rec.copyWith(
            status: DownloadStatus.failed.name, error: Value(e.toString()));
        logDiag('download', '#${rec.id} 실패: $e');
      }
    } finally {
      job.client.close();
      _jobs.remove(start.id);
    }
    await _update(rec);
    _pump();
  }

  /// Deletes the partial files a transfer of [rec] may have left: the
  /// progressive/yt-dlp `<path>.part`, the adaptive `<base>.ts|mp4.part` and
  /// yt-dlp fragment files.
  Future<void> _deletePartials(DownloadRecord rec) async {
    final path = rec.savePath;
    final dot = path.lastIndexOf('.');
    final sep = path.lastIndexOf(RegExp(r'[\\/]'));
    final base = dot > sep ? path.substring(0, dot) : path;
    final candidates = {
      '$path.part',
      '$base.ts.part',
      '$base.mp4.part',
    };
    for (final c in candidates) {
      try {
        final f = File(c);
        if (await f.exists()) await f.delete();
      } catch (_) {}
    }
    try {
      final dir = File(path).parent;
      final name = path.substring(sep + 1);
      await for (final e in dir.list()) {
        final n = e.uri.pathSegments.last;
        if (n.startsWith('$name.part-Frag') || n.startsWith('$name.ytdl')) {
          await e.delete();
        }
      }
    } catch (_) {}
  }

  // ---- Records -----------------------------------------------------------

  DownloadRecord? _byId(int id) {
    for (final r in _records) {
      if (r.id == id) return r;
    }
    return null;
  }

  void _replace(DownloadRecord rec) {
    final i = _records.indexWhere((r) => r.id == rec.id);
    if (i >= 0) _records[i] = rec;
  }

  Future<void> _update(DownloadRecord rec) async {
    _replace(rec);
    await _save(rec);
    notifyListeners();
  }

  Future<void> _save(DownloadRecord rec) async {
    await _db
        .update(_db.downloadRecords)
        .replace(rec.copyWith(updatedAt: DateTime.now()));
  }
}
