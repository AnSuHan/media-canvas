// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'app_database.dart';

// ignore_for_file: type=lint
class $LibraryEntriesTable extends LibraryEntries
    with TableInfo<$LibraryEntriesTable, LibraryEntry> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $LibraryEntriesTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _idMeta = const VerificationMeta('id');
  @override
  late final GeneratedColumn<int> id = GeneratedColumn<int>(
      'id', aliasedName, false,
      hasAutoIncrement: true,
      type: DriftSqlType.int,
      requiredDuringInsert: false,
      defaultConstraints:
          GeneratedColumn.constraintIsAlways('PRIMARY KEY AUTOINCREMENT'));
  static const VerificationMeta _urlMeta = const VerificationMeta('url');
  @override
  late final GeneratedColumn<String> url = GeneratedColumn<String>(
      'url', aliasedName, false,
      type: DriftSqlType.string, requiredDuringInsert: true);
  static const VerificationMeta _urlKeyMeta = const VerificationMeta('urlKey');
  @override
  late final GeneratedColumn<String> urlKey = GeneratedColumn<String>(
      'url_key', aliasedName, false,
      type: DriftSqlType.string,
      requiredDuringInsert: true,
      defaultConstraints: GeneratedColumn.constraintIsAlways('UNIQUE'));
  static const VerificationMeta _titleMeta = const VerificationMeta('title');
  @override
  late final GeneratedColumn<String> title = GeneratedColumn<String>(
      'title', aliasedName, false,
      type: DriftSqlType.string,
      requiredDuringInsert: false,
      defaultValue: const Constant(''));
  static const VerificationMeta _thumbnailMeta =
      const VerificationMeta('thumbnail');
  @override
  late final GeneratedColumn<String> thumbnail = GeneratedColumn<String>(
      'thumbnail', aliasedName, true,
      type: DriftSqlType.string, requiredDuringInsert: false);
  static const VerificationMeta _thumbPathMeta =
      const VerificationMeta('thumbPath');
  @override
  late final GeneratedColumn<String> thumbPath = GeneratedColumn<String>(
      'thumb_path', aliasedName, true,
      type: DriftSqlType.string, requiredDuringInsert: false);
  static const VerificationMeta _addedAtMeta =
      const VerificationMeta('addedAt');
  @override
  late final GeneratedColumn<DateTime> addedAt = GeneratedColumn<DateTime>(
      'added_at', aliasedName, false,
      type: DriftSqlType.dateTime, requiredDuringInsert: true);
  @override
  List<GeneratedColumn> get $columns =>
      [id, url, urlKey, title, thumbnail, thumbPath, addedAt];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'library_entries';
  @override
  VerificationContext validateIntegrity(Insertable<LibraryEntry> instance,
      {bool isInserting = false}) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('id')) {
      context.handle(_idMeta, id.isAcceptableOrUnknown(data['id']!, _idMeta));
    }
    if (data.containsKey('url')) {
      context.handle(
          _urlMeta, url.isAcceptableOrUnknown(data['url']!, _urlMeta));
    } else if (isInserting) {
      context.missing(_urlMeta);
    }
    if (data.containsKey('url_key')) {
      context.handle(_urlKeyMeta,
          urlKey.isAcceptableOrUnknown(data['url_key']!, _urlKeyMeta));
    } else if (isInserting) {
      context.missing(_urlKeyMeta);
    }
    if (data.containsKey('title')) {
      context.handle(
          _titleMeta, title.isAcceptableOrUnknown(data['title']!, _titleMeta));
    }
    if (data.containsKey('thumbnail')) {
      context.handle(_thumbnailMeta,
          thumbnail.isAcceptableOrUnknown(data['thumbnail']!, _thumbnailMeta));
    }
    if (data.containsKey('thumb_path')) {
      context.handle(_thumbPathMeta,
          thumbPath.isAcceptableOrUnknown(data['thumb_path']!, _thumbPathMeta));
    }
    if (data.containsKey('added_at')) {
      context.handle(_addedAtMeta,
          addedAt.isAcceptableOrUnknown(data['added_at']!, _addedAtMeta));
    } else if (isInserting) {
      context.missing(_addedAtMeta);
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {id};
  @override
  LibraryEntry map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return LibraryEntry(
      id: attachedDatabase.typeMapping
          .read(DriftSqlType.int, data['${effectivePrefix}id'])!,
      url: attachedDatabase.typeMapping
          .read(DriftSqlType.string, data['${effectivePrefix}url'])!,
      urlKey: attachedDatabase.typeMapping
          .read(DriftSqlType.string, data['${effectivePrefix}url_key'])!,
      title: attachedDatabase.typeMapping
          .read(DriftSqlType.string, data['${effectivePrefix}title'])!,
      thumbnail: attachedDatabase.typeMapping
          .read(DriftSqlType.string, data['${effectivePrefix}thumbnail']),
      thumbPath: attachedDatabase.typeMapping
          .read(DriftSqlType.string, data['${effectivePrefix}thumb_path']),
      addedAt: attachedDatabase.typeMapping
          .read(DriftSqlType.dateTime, data['${effectivePrefix}added_at'])!,
    );
  }

  @override
  $LibraryEntriesTable createAlias(String alias) {
    return $LibraryEntriesTable(attachedDatabase, alias);
  }
}

class LibraryEntry extends DataClass implements Insertable<LibraryEntry> {
  final int id;

  /// The page/link as the user saved it (always re-resolvable).
  final String url;

  /// Duplicate-check key ([normalizeUrl]): tracking-only variants collapse.
  final String urlKey;
  final String title;

  /// Remote preview image, and its locally cached copy once downloaded.
  final String? thumbnail;
  final String? thumbPath;
  final DateTime addedAt;
  const LibraryEntry(
      {required this.id,
      required this.url,
      required this.urlKey,
      required this.title,
      this.thumbnail,
      this.thumbPath,
      required this.addedAt});
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['id'] = Variable<int>(id);
    map['url'] = Variable<String>(url);
    map['url_key'] = Variable<String>(urlKey);
    map['title'] = Variable<String>(title);
    if (!nullToAbsent || thumbnail != null) {
      map['thumbnail'] = Variable<String>(thumbnail);
    }
    if (!nullToAbsent || thumbPath != null) {
      map['thumb_path'] = Variable<String>(thumbPath);
    }
    map['added_at'] = Variable<DateTime>(addedAt);
    return map;
  }

  LibraryEntriesCompanion toCompanion(bool nullToAbsent) {
    return LibraryEntriesCompanion(
      id: Value(id),
      url: Value(url),
      urlKey: Value(urlKey),
      title: Value(title),
      thumbnail: thumbnail == null && nullToAbsent
          ? const Value.absent()
          : Value(thumbnail),
      thumbPath: thumbPath == null && nullToAbsent
          ? const Value.absent()
          : Value(thumbPath),
      addedAt: Value(addedAt),
    );
  }

  factory LibraryEntry.fromJson(Map<String, dynamic> json,
      {ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return LibraryEntry(
      id: serializer.fromJson<int>(json['id']),
      url: serializer.fromJson<String>(json['url']),
      urlKey: serializer.fromJson<String>(json['urlKey']),
      title: serializer.fromJson<String>(json['title']),
      thumbnail: serializer.fromJson<String?>(json['thumbnail']),
      thumbPath: serializer.fromJson<String?>(json['thumbPath']),
      addedAt: serializer.fromJson<DateTime>(json['addedAt']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'id': serializer.toJson<int>(id),
      'url': serializer.toJson<String>(url),
      'urlKey': serializer.toJson<String>(urlKey),
      'title': serializer.toJson<String>(title),
      'thumbnail': serializer.toJson<String?>(thumbnail),
      'thumbPath': serializer.toJson<String?>(thumbPath),
      'addedAt': serializer.toJson<DateTime>(addedAt),
    };
  }

  LibraryEntry copyWith(
          {int? id,
          String? url,
          String? urlKey,
          String? title,
          Value<String?> thumbnail = const Value.absent(),
          Value<String?> thumbPath = const Value.absent(),
          DateTime? addedAt}) =>
      LibraryEntry(
        id: id ?? this.id,
        url: url ?? this.url,
        urlKey: urlKey ?? this.urlKey,
        title: title ?? this.title,
        thumbnail: thumbnail.present ? thumbnail.value : this.thumbnail,
        thumbPath: thumbPath.present ? thumbPath.value : this.thumbPath,
        addedAt: addedAt ?? this.addedAt,
      );
  LibraryEntry copyWithCompanion(LibraryEntriesCompanion data) {
    return LibraryEntry(
      id: data.id.present ? data.id.value : this.id,
      url: data.url.present ? data.url.value : this.url,
      urlKey: data.urlKey.present ? data.urlKey.value : this.urlKey,
      title: data.title.present ? data.title.value : this.title,
      thumbnail: data.thumbnail.present ? data.thumbnail.value : this.thumbnail,
      thumbPath: data.thumbPath.present ? data.thumbPath.value : this.thumbPath,
      addedAt: data.addedAt.present ? data.addedAt.value : this.addedAt,
    );
  }

  @override
  String toString() {
    return (StringBuffer('LibraryEntry(')
          ..write('id: $id, ')
          ..write('url: $url, ')
          ..write('urlKey: $urlKey, ')
          ..write('title: $title, ')
          ..write('thumbnail: $thumbnail, ')
          ..write('thumbPath: $thumbPath, ')
          ..write('addedAt: $addedAt')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode =>
      Object.hash(id, url, urlKey, title, thumbnail, thumbPath, addedAt);
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is LibraryEntry &&
          other.id == this.id &&
          other.url == this.url &&
          other.urlKey == this.urlKey &&
          other.title == this.title &&
          other.thumbnail == this.thumbnail &&
          other.thumbPath == this.thumbPath &&
          other.addedAt == this.addedAt);
}

class LibraryEntriesCompanion extends UpdateCompanion<LibraryEntry> {
  final Value<int> id;
  final Value<String> url;
  final Value<String> urlKey;
  final Value<String> title;
  final Value<String?> thumbnail;
  final Value<String?> thumbPath;
  final Value<DateTime> addedAt;
  const LibraryEntriesCompanion({
    this.id = const Value.absent(),
    this.url = const Value.absent(),
    this.urlKey = const Value.absent(),
    this.title = const Value.absent(),
    this.thumbnail = const Value.absent(),
    this.thumbPath = const Value.absent(),
    this.addedAt = const Value.absent(),
  });
  LibraryEntriesCompanion.insert({
    this.id = const Value.absent(),
    required String url,
    required String urlKey,
    this.title = const Value.absent(),
    this.thumbnail = const Value.absent(),
    this.thumbPath = const Value.absent(),
    required DateTime addedAt,
  })  : url = Value(url),
        urlKey = Value(urlKey),
        addedAt = Value(addedAt);
  static Insertable<LibraryEntry> custom({
    Expression<int>? id,
    Expression<String>? url,
    Expression<String>? urlKey,
    Expression<String>? title,
    Expression<String>? thumbnail,
    Expression<String>? thumbPath,
    Expression<DateTime>? addedAt,
  }) {
    return RawValuesInsertable({
      if (id != null) 'id': id,
      if (url != null) 'url': url,
      if (urlKey != null) 'url_key': urlKey,
      if (title != null) 'title': title,
      if (thumbnail != null) 'thumbnail': thumbnail,
      if (thumbPath != null) 'thumb_path': thumbPath,
      if (addedAt != null) 'added_at': addedAt,
    });
  }

  LibraryEntriesCompanion copyWith(
      {Value<int>? id,
      Value<String>? url,
      Value<String>? urlKey,
      Value<String>? title,
      Value<String?>? thumbnail,
      Value<String?>? thumbPath,
      Value<DateTime>? addedAt}) {
    return LibraryEntriesCompanion(
      id: id ?? this.id,
      url: url ?? this.url,
      urlKey: urlKey ?? this.urlKey,
      title: title ?? this.title,
      thumbnail: thumbnail ?? this.thumbnail,
      thumbPath: thumbPath ?? this.thumbPath,
      addedAt: addedAt ?? this.addedAt,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (id.present) {
      map['id'] = Variable<int>(id.value);
    }
    if (url.present) {
      map['url'] = Variable<String>(url.value);
    }
    if (urlKey.present) {
      map['url_key'] = Variable<String>(urlKey.value);
    }
    if (title.present) {
      map['title'] = Variable<String>(title.value);
    }
    if (thumbnail.present) {
      map['thumbnail'] = Variable<String>(thumbnail.value);
    }
    if (thumbPath.present) {
      map['thumb_path'] = Variable<String>(thumbPath.value);
    }
    if (addedAt.present) {
      map['added_at'] = Variable<DateTime>(addedAt.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('LibraryEntriesCompanion(')
          ..write('id: $id, ')
          ..write('url: $url, ')
          ..write('urlKey: $urlKey, ')
          ..write('title: $title, ')
          ..write('thumbnail: $thumbnail, ')
          ..write('thumbPath: $thumbPath, ')
          ..write('addedAt: $addedAt')
          ..write(')'))
        .toString();
  }
}

class $DownloadRecordsTable extends DownloadRecords
    with TableInfo<$DownloadRecordsTable, DownloadRecord> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $DownloadRecordsTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _idMeta = const VerificationMeta('id');
  @override
  late final GeneratedColumn<int> id = GeneratedColumn<int>(
      'id', aliasedName, false,
      hasAutoIncrement: true,
      type: DriftSqlType.int,
      requiredDuringInsert: false,
      defaultConstraints:
          GeneratedColumn.constraintIsAlways('PRIMARY KEY AUTOINCREMENT'));
  static const VerificationMeta _sourceUrlMeta =
      const VerificationMeta('sourceUrl');
  @override
  late final GeneratedColumn<String> sourceUrl = GeneratedColumn<String>(
      'source_url', aliasedName, false,
      type: DriftSqlType.string, requiredDuringInsert: true);
  static const VerificationMeta _titleMeta = const VerificationMeta('title');
  @override
  late final GeneratedColumn<String> title = GeneratedColumn<String>(
      'title', aliasedName, false,
      type: DriftSqlType.string,
      requiredDuringInsert: false,
      defaultValue: const Constant(''));
  static const VerificationMeta _optionMeta = const VerificationMeta('option');
  @override
  late final GeneratedColumn<String> option = GeneratedColumn<String>(
      'option', aliasedName, false,
      type: DriftSqlType.string, requiredDuringInsert: true);
  static const VerificationMeta _savePathMeta =
      const VerificationMeta('savePath');
  @override
  late final GeneratedColumn<String> savePath = GeneratedColumn<String>(
      'save_path', aliasedName, false,
      type: DriftSqlType.string, requiredDuringInsert: true);
  static const VerificationMeta _statusMeta = const VerificationMeta('status');
  @override
  late final GeneratedColumn<String> status = GeneratedColumn<String>(
      'status', aliasedName, false,
      type: DriftSqlType.string, requiredDuringInsert: true);
  static const VerificationMeta _progressMeta =
      const VerificationMeta('progress');
  @override
  late final GeneratedColumn<double> progress = GeneratedColumn<double>(
      'progress', aliasedName, false,
      type: DriftSqlType.double,
      requiredDuringInsert: false,
      defaultValue: const Constant(0));
  static const VerificationMeta _receivedBytesMeta =
      const VerificationMeta('receivedBytes');
  @override
  late final GeneratedColumn<int> receivedBytes = GeneratedColumn<int>(
      'received_bytes', aliasedName, false,
      type: DriftSqlType.int,
      requiredDuringInsert: false,
      defaultValue: const Constant(0));
  static const VerificationMeta _totalBytesMeta =
      const VerificationMeta('totalBytes');
  @override
  late final GeneratedColumn<int> totalBytes = GeneratedColumn<int>(
      'total_bytes', aliasedName, true,
      type: DriftSqlType.int, requiredDuringInsert: false);
  static const VerificationMeta _segmentsDoneMeta =
      const VerificationMeta('segmentsDone');
  @override
  late final GeneratedColumn<int> segmentsDone = GeneratedColumn<int>(
      'segments_done', aliasedName, false,
      type: DriftSqlType.int,
      requiredDuringInsert: false,
      defaultValue: const Constant(0));
  static const VerificationMeta _errorMeta = const VerificationMeta('error');
  @override
  late final GeneratedColumn<String> error = GeneratedColumn<String>(
      'error', aliasedName, true,
      type: DriftSqlType.string, requiredDuringInsert: false);
  static const VerificationMeta _createdAtMeta =
      const VerificationMeta('createdAt');
  @override
  late final GeneratedColumn<DateTime> createdAt = GeneratedColumn<DateTime>(
      'created_at', aliasedName, false,
      type: DriftSqlType.dateTime, requiredDuringInsert: true);
  static const VerificationMeta _updatedAtMeta =
      const VerificationMeta('updatedAt');
  @override
  late final GeneratedColumn<DateTime> updatedAt = GeneratedColumn<DateTime>(
      'updated_at', aliasedName, false,
      type: DriftSqlType.dateTime, requiredDuringInsert: true);
  @override
  List<GeneratedColumn> get $columns => [
        id,
        sourceUrl,
        title,
        option,
        savePath,
        status,
        progress,
        receivedBytes,
        totalBytes,
        segmentsDone,
        error,
        createdAt,
        updatedAt
      ];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'download_records';
  @override
  VerificationContext validateIntegrity(Insertable<DownloadRecord> instance,
      {bool isInserting = false}) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('id')) {
      context.handle(_idMeta, id.isAcceptableOrUnknown(data['id']!, _idMeta));
    }
    if (data.containsKey('source_url')) {
      context.handle(_sourceUrlMeta,
          sourceUrl.isAcceptableOrUnknown(data['source_url']!, _sourceUrlMeta));
    } else if (isInserting) {
      context.missing(_sourceUrlMeta);
    }
    if (data.containsKey('title')) {
      context.handle(
          _titleMeta, title.isAcceptableOrUnknown(data['title']!, _titleMeta));
    }
    if (data.containsKey('option')) {
      context.handle(_optionMeta,
          option.isAcceptableOrUnknown(data['option']!, _optionMeta));
    } else if (isInserting) {
      context.missing(_optionMeta);
    }
    if (data.containsKey('save_path')) {
      context.handle(_savePathMeta,
          savePath.isAcceptableOrUnknown(data['save_path']!, _savePathMeta));
    } else if (isInserting) {
      context.missing(_savePathMeta);
    }
    if (data.containsKey('status')) {
      context.handle(_statusMeta,
          status.isAcceptableOrUnknown(data['status']!, _statusMeta));
    } else if (isInserting) {
      context.missing(_statusMeta);
    }
    if (data.containsKey('progress')) {
      context.handle(_progressMeta,
          progress.isAcceptableOrUnknown(data['progress']!, _progressMeta));
    }
    if (data.containsKey('received_bytes')) {
      context.handle(
          _receivedBytesMeta,
          receivedBytes.isAcceptableOrUnknown(
              data['received_bytes']!, _receivedBytesMeta));
    }
    if (data.containsKey('total_bytes')) {
      context.handle(
          _totalBytesMeta,
          totalBytes.isAcceptableOrUnknown(
              data['total_bytes']!, _totalBytesMeta));
    }
    if (data.containsKey('segments_done')) {
      context.handle(
          _segmentsDoneMeta,
          segmentsDone.isAcceptableOrUnknown(
              data['segments_done']!, _segmentsDoneMeta));
    }
    if (data.containsKey('error')) {
      context.handle(
          _errorMeta, error.isAcceptableOrUnknown(data['error']!, _errorMeta));
    }
    if (data.containsKey('created_at')) {
      context.handle(_createdAtMeta,
          createdAt.isAcceptableOrUnknown(data['created_at']!, _createdAtMeta));
    } else if (isInserting) {
      context.missing(_createdAtMeta);
    }
    if (data.containsKey('updated_at')) {
      context.handle(_updatedAtMeta,
          updatedAt.isAcceptableOrUnknown(data['updated_at']!, _updatedAtMeta));
    } else if (isInserting) {
      context.missing(_updatedAtMeta);
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {id};
  @override
  DownloadRecord map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return DownloadRecord(
      id: attachedDatabase.typeMapping
          .read(DriftSqlType.int, data['${effectivePrefix}id'])!,
      sourceUrl: attachedDatabase.typeMapping
          .read(DriftSqlType.string, data['${effectivePrefix}source_url'])!,
      title: attachedDatabase.typeMapping
          .read(DriftSqlType.string, data['${effectivePrefix}title'])!,
      option: attachedDatabase.typeMapping
          .read(DriftSqlType.string, data['${effectivePrefix}option'])!,
      savePath: attachedDatabase.typeMapping
          .read(DriftSqlType.string, data['${effectivePrefix}save_path'])!,
      status: attachedDatabase.typeMapping
          .read(DriftSqlType.string, data['${effectivePrefix}status'])!,
      progress: attachedDatabase.typeMapping
          .read(DriftSqlType.double, data['${effectivePrefix}progress'])!,
      receivedBytes: attachedDatabase.typeMapping
          .read(DriftSqlType.int, data['${effectivePrefix}received_bytes'])!,
      totalBytes: attachedDatabase.typeMapping
          .read(DriftSqlType.int, data['${effectivePrefix}total_bytes']),
      segmentsDone: attachedDatabase.typeMapping
          .read(DriftSqlType.int, data['${effectivePrefix}segments_done'])!,
      error: attachedDatabase.typeMapping
          .read(DriftSqlType.string, data['${effectivePrefix}error']),
      createdAt: attachedDatabase.typeMapping
          .read(DriftSqlType.dateTime, data['${effectivePrefix}created_at'])!,
      updatedAt: attachedDatabase.typeMapping
          .read(DriftSqlType.dateTime, data['${effectivePrefix}updated_at'])!,
    );
  }

  @override
  $DownloadRecordsTable createAlias(String alias) {
    return $DownloadRecordsTable(attachedDatabase, alias);
  }
}

class DownloadRecord extends DataClass implements Insertable<DownloadRecord> {
  final int id;

  /// The page the video came from and its display title.
  final String sourceUrl;
  final String title;

  /// The chosen quality, as [DownloadOption.toJson].
  final String option;

  /// Final file path (the transfer writes `<path>.part` until it completes).
  final String savePath;

  /// queued | running | paused | failed | done | cancelled — see [DownloadStatus].
  final String status;
  final double progress;
  final int receivedBytes;
  final int? totalBytes;

  /// Adaptive (HLS/DASH) streams resume per segment: segments already written.
  final int segmentsDone;
  final String? error;
  final DateTime createdAt;
  final DateTime updatedAt;
  const DownloadRecord(
      {required this.id,
      required this.sourceUrl,
      required this.title,
      required this.option,
      required this.savePath,
      required this.status,
      required this.progress,
      required this.receivedBytes,
      this.totalBytes,
      required this.segmentsDone,
      this.error,
      required this.createdAt,
      required this.updatedAt});
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['id'] = Variable<int>(id);
    map['source_url'] = Variable<String>(sourceUrl);
    map['title'] = Variable<String>(title);
    map['option'] = Variable<String>(option);
    map['save_path'] = Variable<String>(savePath);
    map['status'] = Variable<String>(status);
    map['progress'] = Variable<double>(progress);
    map['received_bytes'] = Variable<int>(receivedBytes);
    if (!nullToAbsent || totalBytes != null) {
      map['total_bytes'] = Variable<int>(totalBytes);
    }
    map['segments_done'] = Variable<int>(segmentsDone);
    if (!nullToAbsent || error != null) {
      map['error'] = Variable<String>(error);
    }
    map['created_at'] = Variable<DateTime>(createdAt);
    map['updated_at'] = Variable<DateTime>(updatedAt);
    return map;
  }

  DownloadRecordsCompanion toCompanion(bool nullToAbsent) {
    return DownloadRecordsCompanion(
      id: Value(id),
      sourceUrl: Value(sourceUrl),
      title: Value(title),
      option: Value(option),
      savePath: Value(savePath),
      status: Value(status),
      progress: Value(progress),
      receivedBytes: Value(receivedBytes),
      totalBytes: totalBytes == null && nullToAbsent
          ? const Value.absent()
          : Value(totalBytes),
      segmentsDone: Value(segmentsDone),
      error:
          error == null && nullToAbsent ? const Value.absent() : Value(error),
      createdAt: Value(createdAt),
      updatedAt: Value(updatedAt),
    );
  }

  factory DownloadRecord.fromJson(Map<String, dynamic> json,
      {ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return DownloadRecord(
      id: serializer.fromJson<int>(json['id']),
      sourceUrl: serializer.fromJson<String>(json['sourceUrl']),
      title: serializer.fromJson<String>(json['title']),
      option: serializer.fromJson<String>(json['option']),
      savePath: serializer.fromJson<String>(json['savePath']),
      status: serializer.fromJson<String>(json['status']),
      progress: serializer.fromJson<double>(json['progress']),
      receivedBytes: serializer.fromJson<int>(json['receivedBytes']),
      totalBytes: serializer.fromJson<int?>(json['totalBytes']),
      segmentsDone: serializer.fromJson<int>(json['segmentsDone']),
      error: serializer.fromJson<String?>(json['error']),
      createdAt: serializer.fromJson<DateTime>(json['createdAt']),
      updatedAt: serializer.fromJson<DateTime>(json['updatedAt']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'id': serializer.toJson<int>(id),
      'sourceUrl': serializer.toJson<String>(sourceUrl),
      'title': serializer.toJson<String>(title),
      'option': serializer.toJson<String>(option),
      'savePath': serializer.toJson<String>(savePath),
      'status': serializer.toJson<String>(status),
      'progress': serializer.toJson<double>(progress),
      'receivedBytes': serializer.toJson<int>(receivedBytes),
      'totalBytes': serializer.toJson<int?>(totalBytes),
      'segmentsDone': serializer.toJson<int>(segmentsDone),
      'error': serializer.toJson<String?>(error),
      'createdAt': serializer.toJson<DateTime>(createdAt),
      'updatedAt': serializer.toJson<DateTime>(updatedAt),
    };
  }

  DownloadRecord copyWith(
          {int? id,
          String? sourceUrl,
          String? title,
          String? option,
          String? savePath,
          String? status,
          double? progress,
          int? receivedBytes,
          Value<int?> totalBytes = const Value.absent(),
          int? segmentsDone,
          Value<String?> error = const Value.absent(),
          DateTime? createdAt,
          DateTime? updatedAt}) =>
      DownloadRecord(
        id: id ?? this.id,
        sourceUrl: sourceUrl ?? this.sourceUrl,
        title: title ?? this.title,
        option: option ?? this.option,
        savePath: savePath ?? this.savePath,
        status: status ?? this.status,
        progress: progress ?? this.progress,
        receivedBytes: receivedBytes ?? this.receivedBytes,
        totalBytes: totalBytes.present ? totalBytes.value : this.totalBytes,
        segmentsDone: segmentsDone ?? this.segmentsDone,
        error: error.present ? error.value : this.error,
        createdAt: createdAt ?? this.createdAt,
        updatedAt: updatedAt ?? this.updatedAt,
      );
  DownloadRecord copyWithCompanion(DownloadRecordsCompanion data) {
    return DownloadRecord(
      id: data.id.present ? data.id.value : this.id,
      sourceUrl: data.sourceUrl.present ? data.sourceUrl.value : this.sourceUrl,
      title: data.title.present ? data.title.value : this.title,
      option: data.option.present ? data.option.value : this.option,
      savePath: data.savePath.present ? data.savePath.value : this.savePath,
      status: data.status.present ? data.status.value : this.status,
      progress: data.progress.present ? data.progress.value : this.progress,
      receivedBytes: data.receivedBytes.present
          ? data.receivedBytes.value
          : this.receivedBytes,
      totalBytes:
          data.totalBytes.present ? data.totalBytes.value : this.totalBytes,
      segmentsDone: data.segmentsDone.present
          ? data.segmentsDone.value
          : this.segmentsDone,
      error: data.error.present ? data.error.value : this.error,
      createdAt: data.createdAt.present ? data.createdAt.value : this.createdAt,
      updatedAt: data.updatedAt.present ? data.updatedAt.value : this.updatedAt,
    );
  }

  @override
  String toString() {
    return (StringBuffer('DownloadRecord(')
          ..write('id: $id, ')
          ..write('sourceUrl: $sourceUrl, ')
          ..write('title: $title, ')
          ..write('option: $option, ')
          ..write('savePath: $savePath, ')
          ..write('status: $status, ')
          ..write('progress: $progress, ')
          ..write('receivedBytes: $receivedBytes, ')
          ..write('totalBytes: $totalBytes, ')
          ..write('segmentsDone: $segmentsDone, ')
          ..write('error: $error, ')
          ..write('createdAt: $createdAt, ')
          ..write('updatedAt: $updatedAt')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode => Object.hash(
      id,
      sourceUrl,
      title,
      option,
      savePath,
      status,
      progress,
      receivedBytes,
      totalBytes,
      segmentsDone,
      error,
      createdAt,
      updatedAt);
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is DownloadRecord &&
          other.id == this.id &&
          other.sourceUrl == this.sourceUrl &&
          other.title == this.title &&
          other.option == this.option &&
          other.savePath == this.savePath &&
          other.status == this.status &&
          other.progress == this.progress &&
          other.receivedBytes == this.receivedBytes &&
          other.totalBytes == this.totalBytes &&
          other.segmentsDone == this.segmentsDone &&
          other.error == this.error &&
          other.createdAt == this.createdAt &&
          other.updatedAt == this.updatedAt);
}

class DownloadRecordsCompanion extends UpdateCompanion<DownloadRecord> {
  final Value<int> id;
  final Value<String> sourceUrl;
  final Value<String> title;
  final Value<String> option;
  final Value<String> savePath;
  final Value<String> status;
  final Value<double> progress;
  final Value<int> receivedBytes;
  final Value<int?> totalBytes;
  final Value<int> segmentsDone;
  final Value<String?> error;
  final Value<DateTime> createdAt;
  final Value<DateTime> updatedAt;
  const DownloadRecordsCompanion({
    this.id = const Value.absent(),
    this.sourceUrl = const Value.absent(),
    this.title = const Value.absent(),
    this.option = const Value.absent(),
    this.savePath = const Value.absent(),
    this.status = const Value.absent(),
    this.progress = const Value.absent(),
    this.receivedBytes = const Value.absent(),
    this.totalBytes = const Value.absent(),
    this.segmentsDone = const Value.absent(),
    this.error = const Value.absent(),
    this.createdAt = const Value.absent(),
    this.updatedAt = const Value.absent(),
  });
  DownloadRecordsCompanion.insert({
    this.id = const Value.absent(),
    required String sourceUrl,
    this.title = const Value.absent(),
    required String option,
    required String savePath,
    required String status,
    this.progress = const Value.absent(),
    this.receivedBytes = const Value.absent(),
    this.totalBytes = const Value.absent(),
    this.segmentsDone = const Value.absent(),
    this.error = const Value.absent(),
    required DateTime createdAt,
    required DateTime updatedAt,
  })  : sourceUrl = Value(sourceUrl),
        option = Value(option),
        savePath = Value(savePath),
        status = Value(status),
        createdAt = Value(createdAt),
        updatedAt = Value(updatedAt);
  static Insertable<DownloadRecord> custom({
    Expression<int>? id,
    Expression<String>? sourceUrl,
    Expression<String>? title,
    Expression<String>? option,
    Expression<String>? savePath,
    Expression<String>? status,
    Expression<double>? progress,
    Expression<int>? receivedBytes,
    Expression<int>? totalBytes,
    Expression<int>? segmentsDone,
    Expression<String>? error,
    Expression<DateTime>? createdAt,
    Expression<DateTime>? updatedAt,
  }) {
    return RawValuesInsertable({
      if (id != null) 'id': id,
      if (sourceUrl != null) 'source_url': sourceUrl,
      if (title != null) 'title': title,
      if (option != null) 'option': option,
      if (savePath != null) 'save_path': savePath,
      if (status != null) 'status': status,
      if (progress != null) 'progress': progress,
      if (receivedBytes != null) 'received_bytes': receivedBytes,
      if (totalBytes != null) 'total_bytes': totalBytes,
      if (segmentsDone != null) 'segments_done': segmentsDone,
      if (error != null) 'error': error,
      if (createdAt != null) 'created_at': createdAt,
      if (updatedAt != null) 'updated_at': updatedAt,
    });
  }

  DownloadRecordsCompanion copyWith(
      {Value<int>? id,
      Value<String>? sourceUrl,
      Value<String>? title,
      Value<String>? option,
      Value<String>? savePath,
      Value<String>? status,
      Value<double>? progress,
      Value<int>? receivedBytes,
      Value<int?>? totalBytes,
      Value<int>? segmentsDone,
      Value<String?>? error,
      Value<DateTime>? createdAt,
      Value<DateTime>? updatedAt}) {
    return DownloadRecordsCompanion(
      id: id ?? this.id,
      sourceUrl: sourceUrl ?? this.sourceUrl,
      title: title ?? this.title,
      option: option ?? this.option,
      savePath: savePath ?? this.savePath,
      status: status ?? this.status,
      progress: progress ?? this.progress,
      receivedBytes: receivedBytes ?? this.receivedBytes,
      totalBytes: totalBytes ?? this.totalBytes,
      segmentsDone: segmentsDone ?? this.segmentsDone,
      error: error ?? this.error,
      createdAt: createdAt ?? this.createdAt,
      updatedAt: updatedAt ?? this.updatedAt,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (id.present) {
      map['id'] = Variable<int>(id.value);
    }
    if (sourceUrl.present) {
      map['source_url'] = Variable<String>(sourceUrl.value);
    }
    if (title.present) {
      map['title'] = Variable<String>(title.value);
    }
    if (option.present) {
      map['option'] = Variable<String>(option.value);
    }
    if (savePath.present) {
      map['save_path'] = Variable<String>(savePath.value);
    }
    if (status.present) {
      map['status'] = Variable<String>(status.value);
    }
    if (progress.present) {
      map['progress'] = Variable<double>(progress.value);
    }
    if (receivedBytes.present) {
      map['received_bytes'] = Variable<int>(receivedBytes.value);
    }
    if (totalBytes.present) {
      map['total_bytes'] = Variable<int>(totalBytes.value);
    }
    if (segmentsDone.present) {
      map['segments_done'] = Variable<int>(segmentsDone.value);
    }
    if (error.present) {
      map['error'] = Variable<String>(error.value);
    }
    if (createdAt.present) {
      map['created_at'] = Variable<DateTime>(createdAt.value);
    }
    if (updatedAt.present) {
      map['updated_at'] = Variable<DateTime>(updatedAt.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('DownloadRecordsCompanion(')
          ..write('id: $id, ')
          ..write('sourceUrl: $sourceUrl, ')
          ..write('title: $title, ')
          ..write('option: $option, ')
          ..write('savePath: $savePath, ')
          ..write('status: $status, ')
          ..write('progress: $progress, ')
          ..write('receivedBytes: $receivedBytes, ')
          ..write('totalBytes: $totalBytes, ')
          ..write('segmentsDone: $segmentsDone, ')
          ..write('error: $error, ')
          ..write('createdAt: $createdAt, ')
          ..write('updatedAt: $updatedAt')
          ..write(')'))
        .toString();
  }
}

abstract class _$AppDatabase extends GeneratedDatabase {
  _$AppDatabase(QueryExecutor e) : super(e);
  $AppDatabaseManager get managers => $AppDatabaseManager(this);
  late final $LibraryEntriesTable libraryEntries = $LibraryEntriesTable(this);
  late final $DownloadRecordsTable downloadRecords =
      $DownloadRecordsTable(this);
  @override
  Iterable<TableInfo<Table, Object?>> get allTables =>
      allSchemaEntities.whereType<TableInfo<Table, Object?>>();
  @override
  List<DatabaseSchemaEntity> get allSchemaEntities =>
      [libraryEntries, downloadRecords];
}

typedef $$LibraryEntriesTableCreateCompanionBuilder = LibraryEntriesCompanion
    Function({
  Value<int> id,
  required String url,
  required String urlKey,
  Value<String> title,
  Value<String?> thumbnail,
  Value<String?> thumbPath,
  required DateTime addedAt,
});
typedef $$LibraryEntriesTableUpdateCompanionBuilder = LibraryEntriesCompanion
    Function({
  Value<int> id,
  Value<String> url,
  Value<String> urlKey,
  Value<String> title,
  Value<String?> thumbnail,
  Value<String?> thumbPath,
  Value<DateTime> addedAt,
});

class $$LibraryEntriesTableFilterComposer
    extends Composer<_$AppDatabase, $LibraryEntriesTable> {
  $$LibraryEntriesTableFilterComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnFilters<int> get id => $composableBuilder(
      column: $table.id, builder: (column) => ColumnFilters(column));

  ColumnFilters<String> get url => $composableBuilder(
      column: $table.url, builder: (column) => ColumnFilters(column));

  ColumnFilters<String> get urlKey => $composableBuilder(
      column: $table.urlKey, builder: (column) => ColumnFilters(column));

  ColumnFilters<String> get title => $composableBuilder(
      column: $table.title, builder: (column) => ColumnFilters(column));

  ColumnFilters<String> get thumbnail => $composableBuilder(
      column: $table.thumbnail, builder: (column) => ColumnFilters(column));

  ColumnFilters<String> get thumbPath => $composableBuilder(
      column: $table.thumbPath, builder: (column) => ColumnFilters(column));

  ColumnFilters<DateTime> get addedAt => $composableBuilder(
      column: $table.addedAt, builder: (column) => ColumnFilters(column));
}

class $$LibraryEntriesTableOrderingComposer
    extends Composer<_$AppDatabase, $LibraryEntriesTable> {
  $$LibraryEntriesTableOrderingComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnOrderings<int> get id => $composableBuilder(
      column: $table.id, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<String> get url => $composableBuilder(
      column: $table.url, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<String> get urlKey => $composableBuilder(
      column: $table.urlKey, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<String> get title => $composableBuilder(
      column: $table.title, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<String> get thumbnail => $composableBuilder(
      column: $table.thumbnail, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<String> get thumbPath => $composableBuilder(
      column: $table.thumbPath, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<DateTime> get addedAt => $composableBuilder(
      column: $table.addedAt, builder: (column) => ColumnOrderings(column));
}

class $$LibraryEntriesTableAnnotationComposer
    extends Composer<_$AppDatabase, $LibraryEntriesTable> {
  $$LibraryEntriesTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<int> get id =>
      $composableBuilder(column: $table.id, builder: (column) => column);

  GeneratedColumn<String> get url =>
      $composableBuilder(column: $table.url, builder: (column) => column);

  GeneratedColumn<String> get urlKey =>
      $composableBuilder(column: $table.urlKey, builder: (column) => column);

  GeneratedColumn<String> get title =>
      $composableBuilder(column: $table.title, builder: (column) => column);

  GeneratedColumn<String> get thumbnail =>
      $composableBuilder(column: $table.thumbnail, builder: (column) => column);

  GeneratedColumn<String> get thumbPath =>
      $composableBuilder(column: $table.thumbPath, builder: (column) => column);

  GeneratedColumn<DateTime> get addedAt =>
      $composableBuilder(column: $table.addedAt, builder: (column) => column);
}

class $$LibraryEntriesTableTableManager extends RootTableManager<
    _$AppDatabase,
    $LibraryEntriesTable,
    LibraryEntry,
    $$LibraryEntriesTableFilterComposer,
    $$LibraryEntriesTableOrderingComposer,
    $$LibraryEntriesTableAnnotationComposer,
    $$LibraryEntriesTableCreateCompanionBuilder,
    $$LibraryEntriesTableUpdateCompanionBuilder,
    (
      LibraryEntry,
      BaseReferences<_$AppDatabase, $LibraryEntriesTable, LibraryEntry>
    ),
    LibraryEntry,
    PrefetchHooks Function()> {
  $$LibraryEntriesTableTableManager(
      _$AppDatabase db, $LibraryEntriesTable table)
      : super(TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$LibraryEntriesTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$LibraryEntriesTableOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () =>
              $$LibraryEntriesTableAnnotationComposer($db: db, $table: table),
          updateCompanionCallback: ({
            Value<int> id = const Value.absent(),
            Value<String> url = const Value.absent(),
            Value<String> urlKey = const Value.absent(),
            Value<String> title = const Value.absent(),
            Value<String?> thumbnail = const Value.absent(),
            Value<String?> thumbPath = const Value.absent(),
            Value<DateTime> addedAt = const Value.absent(),
          }) =>
              LibraryEntriesCompanion(
            id: id,
            url: url,
            urlKey: urlKey,
            title: title,
            thumbnail: thumbnail,
            thumbPath: thumbPath,
            addedAt: addedAt,
          ),
          createCompanionCallback: ({
            Value<int> id = const Value.absent(),
            required String url,
            required String urlKey,
            Value<String> title = const Value.absent(),
            Value<String?> thumbnail = const Value.absent(),
            Value<String?> thumbPath = const Value.absent(),
            required DateTime addedAt,
          }) =>
              LibraryEntriesCompanion.insert(
            id: id,
            url: url,
            urlKey: urlKey,
            title: title,
            thumbnail: thumbnail,
            thumbPath: thumbPath,
            addedAt: addedAt,
          ),
          withReferenceMapper: (p0) => p0
              .map((e) => (e.readTable(table), BaseReferences(db, table, e)))
              .toList(),
          prefetchHooksCallback: null,
        ));
}

typedef $$LibraryEntriesTableProcessedTableManager = ProcessedTableManager<
    _$AppDatabase,
    $LibraryEntriesTable,
    LibraryEntry,
    $$LibraryEntriesTableFilterComposer,
    $$LibraryEntriesTableOrderingComposer,
    $$LibraryEntriesTableAnnotationComposer,
    $$LibraryEntriesTableCreateCompanionBuilder,
    $$LibraryEntriesTableUpdateCompanionBuilder,
    (
      LibraryEntry,
      BaseReferences<_$AppDatabase, $LibraryEntriesTable, LibraryEntry>
    ),
    LibraryEntry,
    PrefetchHooks Function()>;
typedef $$DownloadRecordsTableCreateCompanionBuilder = DownloadRecordsCompanion
    Function({
  Value<int> id,
  required String sourceUrl,
  Value<String> title,
  required String option,
  required String savePath,
  required String status,
  Value<double> progress,
  Value<int> receivedBytes,
  Value<int?> totalBytes,
  Value<int> segmentsDone,
  Value<String?> error,
  required DateTime createdAt,
  required DateTime updatedAt,
});
typedef $$DownloadRecordsTableUpdateCompanionBuilder = DownloadRecordsCompanion
    Function({
  Value<int> id,
  Value<String> sourceUrl,
  Value<String> title,
  Value<String> option,
  Value<String> savePath,
  Value<String> status,
  Value<double> progress,
  Value<int> receivedBytes,
  Value<int?> totalBytes,
  Value<int> segmentsDone,
  Value<String?> error,
  Value<DateTime> createdAt,
  Value<DateTime> updatedAt,
});

class $$DownloadRecordsTableFilterComposer
    extends Composer<_$AppDatabase, $DownloadRecordsTable> {
  $$DownloadRecordsTableFilterComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnFilters<int> get id => $composableBuilder(
      column: $table.id, builder: (column) => ColumnFilters(column));

  ColumnFilters<String> get sourceUrl => $composableBuilder(
      column: $table.sourceUrl, builder: (column) => ColumnFilters(column));

  ColumnFilters<String> get title => $composableBuilder(
      column: $table.title, builder: (column) => ColumnFilters(column));

  ColumnFilters<String> get option => $composableBuilder(
      column: $table.option, builder: (column) => ColumnFilters(column));

  ColumnFilters<String> get savePath => $composableBuilder(
      column: $table.savePath, builder: (column) => ColumnFilters(column));

  ColumnFilters<String> get status => $composableBuilder(
      column: $table.status, builder: (column) => ColumnFilters(column));

  ColumnFilters<double> get progress => $composableBuilder(
      column: $table.progress, builder: (column) => ColumnFilters(column));

  ColumnFilters<int> get receivedBytes => $composableBuilder(
      column: $table.receivedBytes, builder: (column) => ColumnFilters(column));

  ColumnFilters<int> get totalBytes => $composableBuilder(
      column: $table.totalBytes, builder: (column) => ColumnFilters(column));

  ColumnFilters<int> get segmentsDone => $composableBuilder(
      column: $table.segmentsDone, builder: (column) => ColumnFilters(column));

  ColumnFilters<String> get error => $composableBuilder(
      column: $table.error, builder: (column) => ColumnFilters(column));

  ColumnFilters<DateTime> get createdAt => $composableBuilder(
      column: $table.createdAt, builder: (column) => ColumnFilters(column));

  ColumnFilters<DateTime> get updatedAt => $composableBuilder(
      column: $table.updatedAt, builder: (column) => ColumnFilters(column));
}

class $$DownloadRecordsTableOrderingComposer
    extends Composer<_$AppDatabase, $DownloadRecordsTable> {
  $$DownloadRecordsTableOrderingComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnOrderings<int> get id => $composableBuilder(
      column: $table.id, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<String> get sourceUrl => $composableBuilder(
      column: $table.sourceUrl, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<String> get title => $composableBuilder(
      column: $table.title, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<String> get option => $composableBuilder(
      column: $table.option, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<String> get savePath => $composableBuilder(
      column: $table.savePath, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<String> get status => $composableBuilder(
      column: $table.status, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<double> get progress => $composableBuilder(
      column: $table.progress, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<int> get receivedBytes => $composableBuilder(
      column: $table.receivedBytes,
      builder: (column) => ColumnOrderings(column));

  ColumnOrderings<int> get totalBytes => $composableBuilder(
      column: $table.totalBytes, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<int> get segmentsDone => $composableBuilder(
      column: $table.segmentsDone,
      builder: (column) => ColumnOrderings(column));

  ColumnOrderings<String> get error => $composableBuilder(
      column: $table.error, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<DateTime> get createdAt => $composableBuilder(
      column: $table.createdAt, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<DateTime> get updatedAt => $composableBuilder(
      column: $table.updatedAt, builder: (column) => ColumnOrderings(column));
}

class $$DownloadRecordsTableAnnotationComposer
    extends Composer<_$AppDatabase, $DownloadRecordsTable> {
  $$DownloadRecordsTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<int> get id =>
      $composableBuilder(column: $table.id, builder: (column) => column);

  GeneratedColumn<String> get sourceUrl =>
      $composableBuilder(column: $table.sourceUrl, builder: (column) => column);

  GeneratedColumn<String> get title =>
      $composableBuilder(column: $table.title, builder: (column) => column);

  GeneratedColumn<String> get option =>
      $composableBuilder(column: $table.option, builder: (column) => column);

  GeneratedColumn<String> get savePath =>
      $composableBuilder(column: $table.savePath, builder: (column) => column);

  GeneratedColumn<String> get status =>
      $composableBuilder(column: $table.status, builder: (column) => column);

  GeneratedColumn<double> get progress =>
      $composableBuilder(column: $table.progress, builder: (column) => column);

  GeneratedColumn<int> get receivedBytes => $composableBuilder(
      column: $table.receivedBytes, builder: (column) => column);

  GeneratedColumn<int> get totalBytes => $composableBuilder(
      column: $table.totalBytes, builder: (column) => column);

  GeneratedColumn<int> get segmentsDone => $composableBuilder(
      column: $table.segmentsDone, builder: (column) => column);

  GeneratedColumn<String> get error =>
      $composableBuilder(column: $table.error, builder: (column) => column);

  GeneratedColumn<DateTime> get createdAt =>
      $composableBuilder(column: $table.createdAt, builder: (column) => column);

  GeneratedColumn<DateTime> get updatedAt =>
      $composableBuilder(column: $table.updatedAt, builder: (column) => column);
}

class $$DownloadRecordsTableTableManager extends RootTableManager<
    _$AppDatabase,
    $DownloadRecordsTable,
    DownloadRecord,
    $$DownloadRecordsTableFilterComposer,
    $$DownloadRecordsTableOrderingComposer,
    $$DownloadRecordsTableAnnotationComposer,
    $$DownloadRecordsTableCreateCompanionBuilder,
    $$DownloadRecordsTableUpdateCompanionBuilder,
    (
      DownloadRecord,
      BaseReferences<_$AppDatabase, $DownloadRecordsTable, DownloadRecord>
    ),
    DownloadRecord,
    PrefetchHooks Function()> {
  $$DownloadRecordsTableTableManager(
      _$AppDatabase db, $DownloadRecordsTable table)
      : super(TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$DownloadRecordsTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$DownloadRecordsTableOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () =>
              $$DownloadRecordsTableAnnotationComposer($db: db, $table: table),
          updateCompanionCallback: ({
            Value<int> id = const Value.absent(),
            Value<String> sourceUrl = const Value.absent(),
            Value<String> title = const Value.absent(),
            Value<String> option = const Value.absent(),
            Value<String> savePath = const Value.absent(),
            Value<String> status = const Value.absent(),
            Value<double> progress = const Value.absent(),
            Value<int> receivedBytes = const Value.absent(),
            Value<int?> totalBytes = const Value.absent(),
            Value<int> segmentsDone = const Value.absent(),
            Value<String?> error = const Value.absent(),
            Value<DateTime> createdAt = const Value.absent(),
            Value<DateTime> updatedAt = const Value.absent(),
          }) =>
              DownloadRecordsCompanion(
            id: id,
            sourceUrl: sourceUrl,
            title: title,
            option: option,
            savePath: savePath,
            status: status,
            progress: progress,
            receivedBytes: receivedBytes,
            totalBytes: totalBytes,
            segmentsDone: segmentsDone,
            error: error,
            createdAt: createdAt,
            updatedAt: updatedAt,
          ),
          createCompanionCallback: ({
            Value<int> id = const Value.absent(),
            required String sourceUrl,
            Value<String> title = const Value.absent(),
            required String option,
            required String savePath,
            required String status,
            Value<double> progress = const Value.absent(),
            Value<int> receivedBytes = const Value.absent(),
            Value<int?> totalBytes = const Value.absent(),
            Value<int> segmentsDone = const Value.absent(),
            Value<String?> error = const Value.absent(),
            required DateTime createdAt,
            required DateTime updatedAt,
          }) =>
              DownloadRecordsCompanion.insert(
            id: id,
            sourceUrl: sourceUrl,
            title: title,
            option: option,
            savePath: savePath,
            status: status,
            progress: progress,
            receivedBytes: receivedBytes,
            totalBytes: totalBytes,
            segmentsDone: segmentsDone,
            error: error,
            createdAt: createdAt,
            updatedAt: updatedAt,
          ),
          withReferenceMapper: (p0) => p0
              .map((e) => (e.readTable(table), BaseReferences(db, table, e)))
              .toList(),
          prefetchHooksCallback: null,
        ));
}

typedef $$DownloadRecordsTableProcessedTableManager = ProcessedTableManager<
    _$AppDatabase,
    $DownloadRecordsTable,
    DownloadRecord,
    $$DownloadRecordsTableFilterComposer,
    $$DownloadRecordsTableOrderingComposer,
    $$DownloadRecordsTableAnnotationComposer,
    $$DownloadRecordsTableCreateCompanionBuilder,
    $$DownloadRecordsTableUpdateCompanionBuilder,
    (
      DownloadRecord,
      BaseReferences<_$AppDatabase, $DownloadRecordsTable, DownloadRecord>
    ),
    DownloadRecord,
    PrefetchHooks Function()>;

class $AppDatabaseManager {
  final _$AppDatabase _db;
  $AppDatabaseManager(this._db);
  $$LibraryEntriesTableTableManager get libraryEntries =>
      $$LibraryEntriesTableTableManager(_db, _db.libraryEntries);
  $$DownloadRecordsTableTableManager get downloadRecords =>
      $$DownloadRecordsTableTableManager(_db, _db.downloadRecords);
}
