import 'dart:async';
import 'dart:io';

import 'package:drift/drift.dart';
import 'package:http/http.dart' as http;
import 'package:path_provider/path_provider.dart';

import '../models/video_source.dart';
import 'app_log.dart';
import 'db/app_database.dart';
import 'url_normalizer.dart';

/// Persists the in-app **URL library** — the links the user saved on the
/// "동영상 가져오기" screen to replay or re-download later.
///
/// Backed by SQLite ([AppDatabase], plan P2-DB). Links are de-duplicated by a
/// normalised key ([normalizeUrl]), so the same video saved with different
/// tracking parameters is one entry. Thumbnails are cached locally so the list
/// works offline. Newest links are returned first.
///
/// The library used to live in `links.json`; on first use that file is
/// imported into the database and renamed to `links.json.bak`.
class LinkStore {
  LinkStore({AppDatabase? db, this.overrideDir, this.cacheThumbnails = true})
      : _dbOverride = db;

  final AppDatabase? _dbOverride;
  AppDatabase get _db => _dbOverride ?? AppDatabase.instance;

  /// Folder holding the legacy `links.json` and the thumbnail cache.
  /// Overridable for tests; production uses the app-documents folder (where
  /// `links.json` always lived) and app-support for thumbnails.
  Directory? overrideDir;

  /// Download preview images into the local cache (off in tests).
  final bool cacheThumbnails;

  Future<void>? _migration;

  Future<Directory> _legacyDir() async {
    final override = overrideDir;
    if (override != null) return override;
    final base = await getApplicationDocumentsDirectory();
    return Directory('${base.path}/media_canvas');
  }

  Future<Directory> _thumbDir() async {
    final base = overrideDir ?? await getApplicationSupportDirectory();
    final dir = Directory('${base.path}${Platform.pathSeparator}thumbs');
    if (!await dir.exists()) await dir.create(recursive: true);
    return dir;
  }

  Future<void> _ready() => _migration ??= _migrateLegacyJson();

  /// Imports `links.json` once (only into an empty library), then renames it so
  /// it isn't imported again. An unreadable file is left untouched.
  Future<void> _migrateLegacyJson() async {
    final file = File('${(await _legacyDir()).path}/links.json');
    if (!await file.exists()) return;
    List<SavedLink> links;
    try {
      links = SavedLink.decode(await file.readAsString());
    } catch (e) {
      logDiag('library', 'links.json 읽기 실패(이전 건너뜀): $e');
      return;
    }
    final t = _db.libraryEntries;
    final existing = await (_db.selectOnly(t)..addColumns([t.id.count()]))
        .map((r) => r.read(t.id.count()) ?? 0)
        .getSingle();
    if (existing == 0) {
      await _db.batch((b) {
        for (final l in links) {
          b.insert(t, _companion(l), mode: InsertMode.insertOrIgnore);
        }
      });
      logDiag('library', 'links.json → DB 이전 ${links.length}개');
    }
    try {
      await file.rename('${file.path}.bak');
    } catch (_) {}
  }

  static LibraryEntriesCompanion _companion(SavedLink l) =>
      LibraryEntriesCompanion.insert(
        url: l.url,
        urlKey: normalizeUrl(l.url),
        title: Value(l.title),
        thumbnail: Value(l.thumbnail),
        addedAt: l.addedAt,
      );

  static SavedLink _toLink(LibraryEntry e) => SavedLink(
        url: e.url,
        title: e.title,
        thumbnail: e.thumbnail,
        thumbPath: e.thumbPath,
        addedAt: e.addedAt,
      );

  /// All saved links, newest first.
  Future<List<SavedLink>> list() async {
    await _ready();
    final t = _db.libraryEntries;
    final rows = await (_db.select(t)
          ..orderBy([(e) => OrderingTerm.desc(e.addedAt)]))
        .get();
    return rows.map(_toLink).toList();
  }

  /// Adds [link]. Saving a link that is already there (same normalised key)
  /// refreshes its URL/title/thumbnail and bumps it to the top.
  Future<List<SavedLink>> add(SavedLink link) async {
    await _ready();
    final t = _db.libraryEntries;
    final key = normalizeUrl(link.url);
    final old = await (_db.select(t)..where((e) => e.urlKey.equals(key)))
        .getSingleOrNull();
    if (old == null) {
      await _db.into(t).insert(_companion(link));
    } else {
      final sameThumb = old.thumbnail == link.thumbnail;
      await (_db.update(t)..where((e) => e.id.equals(old.id))).write(
        LibraryEntriesCompanion(
          url: Value(link.url),
          title: Value(link.title.isNotEmpty ? link.title : old.title),
          thumbnail: Value(link.thumbnail ?? old.thumbnail),
          thumbPath:
              Value(sameThumb || link.thumbnail == null ? old.thumbPath : null),
          addedAt: Value(link.addedAt),
        ),
      );
    }
    if (cacheThumbnails && link.thumbnail != null) {
      unawaited(_cacheThumbnail(key));
    }
    return list();
  }

  /// Removes the link with [url] (and its cached thumbnail).
  Future<List<SavedLink>> remove(String url) async {
    await _ready();
    final t = _db.libraryEntries;
    final key = normalizeUrl(url);
    final old = await (_db.select(t)..where((e) => e.urlKey.equals(key)))
        .getSingleOrNull();
    if (old != null) {
      await (_db.delete(t)..where((e) => e.id.equals(old.id))).go();
      final path = old.thumbPath;
      if (path != null) {
        try {
          await File(path).delete();
        } catch (_) {}
      }
    }
    return list();
  }

  /// True if [url] (or a tracking-only variant of it) is in the library.
  Future<bool> contains(String url) async {
    await _ready();
    final t = _db.libraryEntries;
    final row = await (_db.select(t)
          ..where((e) => e.urlKey.equals(normalizeUrl(url))))
        .getSingleOrNull();
    return row != null;
  }

  /// Downloads the entry's preview image to `thumbs/<id>.jpg` and records it.
  /// Best-effort: failures just leave the remote thumbnail in use.
  Future<void> _cacheThumbnail(String key) async {
    final t = _db.libraryEntries;
    final entry = await (_db.select(t)..where((e) => e.urlKey.equals(key)))
        .getSingleOrNull();
    final remote = entry?.thumbnail;
    if (entry == null || remote == null) return;
    final cached = entry.thumbPath;
    if (cached != null && await File(cached).exists()) return;
    try {
      final resp = await http
          .get(Uri.parse(remote))
          .timeout(const Duration(seconds: 15));
      if (resp.statusCode != 200 || resp.bodyBytes.isEmpty) return;
      final file = File(
          '${(await _thumbDir()).path}${Platform.pathSeparator}${entry.id}.jpg');
      await file.writeAsBytes(resp.bodyBytes);
      await (_db.update(t)..where((e) => e.id.equals(entry.id)))
          .write(LibraryEntriesCompanion(thumbPath: Value(file.path)));
    } catch (e) {
      logDiag('library', '썸네일 캐시 실패: $e');
    }
  }
}
