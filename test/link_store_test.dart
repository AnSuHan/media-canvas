// Offline unit tests for the URL library store. They use an in-memory SQLite
// database and a temp dir (via overrideDir, for the legacy links.json) so
// nothing touches the real app folders, and pin the add/list/remove/dedupe and
// migration behavior the "동영상 가져오기" library relies on.

import 'dart:io';

import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:media_canvas/models/video_source.dart';
import 'package:media_canvas/services/db/app_database.dart';
import 'package:media_canvas/services/link_store.dart';

void main() {
  late Directory tmp;
  late AppDatabase db;
  late LinkStore store;

  setUp(() async {
    tmp = await Directory.systemTemp.createTemp('mc_links_test');
    db = AppDatabase(NativeDatabase.memory());
    store = LinkStore(db: db, overrideDir: tmp, cacheThumbnails: false);
  });

  tearDown(() async {
    await db.close();
    if (await tmp.exists()) await tmp.delete(recursive: true);
  });

  test('starts empty', () async {
    expect(await store.list(), isEmpty);
    expect(await store.contains('https://x'), isFalse);
  });

  test('add then list returns the saved link', () async {
    await store.add(SavedLink(url: 'https://a.tv/1', title: 'One'));
    final links = await store.list();
    expect(links.length, 1);
    expect(links.first.url, 'https://a.tv/1');
    expect(links.first.title, 'One');
    expect(await store.contains('https://a.tv/1'), isTrue);
  });

  test('newest links sort first', () async {
    await store
        .add(SavedLink(url: 'https://a.tv/old', addedAt: DateTime(2020, 1, 1)));
    await store
        .add(SavedLink(url: 'https://a.tv/new', addedAt: DateTime(2025, 1, 1)));
    final links = await store.list();
    expect(links.map((e) => e.url).toList(),
        ['https://a.tv/new', 'https://a.tv/old']);
  });

  test('re-adding the same URL dedupes and bumps to top', () async {
    await store.add(SavedLink(url: 'https://a.tv/1', title: 'first'));
    await store.add(SavedLink(url: 'https://a.tv/2', title: 'second'));
    await store.add(SavedLink(url: 'https://a.tv/1', title: 'updated'));
    final links = await store.list();
    expect(links.length, 2);
    expect(links.first.url, 'https://a.tv/1');
    expect(links.first.title, 'updated');
  });

  test('remove deletes the link', () async {
    await store.add(SavedLink(url: 'https://a.tv/1'));
    await store.add(SavedLink(url: 'https://a.tv/2'));
    final left = await store.remove('https://a.tv/1');
    expect(left.map((e) => e.url), ['https://a.tv/2']);
    expect(await store.contains('https://a.tv/1'), isFalse);
  });

  test('survives a corrupt legacy file (returns empty instead of throwing)',
      () async {
    await File('${tmp.path}/links.json').writeAsString('{not valid json');
    expect(await store.list(), isEmpty);
  });

  test('tracking-only variants of a link are one entry', () async {
    await store.add(SavedLink(url: 'https://www.a.tv/v/1?utm_source=x'));
    await store.add(SavedLink(url: 'https://a.tv/v/1/?fbclid=abc', title: 'n'));
    final links = await store.list();
    expect(links.length, 1);
    expect(links.first.title, 'n');
    expect(await store.contains('http://A.tv/v/1#t=3'), isTrue);
  });

  test('imports legacy links.json once and renames it', () async {
    final legacy = File('${tmp.path}/links.json');
    await legacy.writeAsString(SavedLink.encode([
      SavedLink(url: 'https://a.tv/1', title: 'One', addedAt: DateTime(2024)),
      SavedLink(url: 'https://a.tv/2', title: 'Two', addedAt: DateTime(2025)),
    ]));
    final links = await store.list();
    expect(links.map((e) => e.title), ['Two', 'One']);
    expect(await legacy.exists(), isFalse);
    expect(await File('${tmp.path}/links.json.bak').exists(), isTrue);
    // A fresh store over the same DB doesn't import again.
    final again = LinkStore(db: db, overrideDir: tmp, cacheThumbnails: false);
    expect((await again.list()).length, 2);
  });
}
