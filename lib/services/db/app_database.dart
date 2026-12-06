import 'package:drift/drift.dart';
import 'package:drift_flutter/drift_flutter.dart';
import 'package:path_provider/path_provider.dart';

part 'app_database.g.dart';

/// A link saved in the URL library ("동영상 가져오기" screen).
@DataClassName('LibraryEntry')
class LibraryEntries extends Table {
  IntColumn get id => integer().autoIncrement()();

  /// The page/link as the user saved it (always re-resolvable).
  TextColumn get url => text()();

  /// Duplicate-check key ([normalizeUrl]): tracking-only variants collapse.
  TextColumn get urlKey => text().unique()();
  TextColumn get title => text().withDefault(const Constant(''))();

  /// Remote preview image, and its locally cached copy once downloaded.
  TextColumn get thumbnail => text().nullable()();
  TextColumn get thumbPath => text().nullable()();
  DateTimeColumn get addedAt => dateTime()();
}

/// One download in the queue (plan P1-DL). Survives app restarts so an
/// interrupted download can be resumed.
@DataClassName('DownloadRecord')
class DownloadRecords extends Table {
  IntColumn get id => integer().autoIncrement()();

  /// The page the video came from and its display title.
  TextColumn get sourceUrl => text()();
  TextColumn get title => text().withDefault(const Constant(''))();

  /// The chosen quality, as [DownloadOption.toJson].
  TextColumn get option => text()();

  /// Final file path (the transfer writes `<path>.part` until it completes).
  TextColumn get savePath => text()();

  /// queued | running | paused | failed | done | cancelled — see [DownloadStatus].
  TextColumn get status => text()();
  RealColumn get progress => real().withDefault(const Constant(0))();
  IntColumn get receivedBytes => integer().withDefault(const Constant(0))();
  IntColumn get totalBytes => integer().nullable()();

  /// Adaptive (HLS/DASH) streams resume per segment: segments already written.
  IntColumn get segmentsDone => integer().withDefault(const Constant(0))();
  TextColumn get error => text().nullable()();
  DateTimeColumn get createdAt => dateTime()();
  DateTimeColumn get updatedAt => dateTime()();
}

@DriftDatabase(tables: [LibraryEntries, DownloadRecords])
class AppDatabase extends _$AppDatabase {
  AppDatabase([QueryExecutor? executor]) : super(executor ?? _open());

  /// Shared instance for the app.
  static final AppDatabase instance = AppDatabase();

  @override
  int get schemaVersion => 1;

  static QueryExecutor _open() => driftDatabase(
        name: 'media_canvas',
        native: const DriftNativeOptions(
          databaseDirectory: getApplicationSupportDirectory,
        ),
      );
}
