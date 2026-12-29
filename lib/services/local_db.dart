import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:path/path.dart' as p;
import 'package:sqflite/sqflite.dart';

import 'package:bagan_pilgrimage/models/personal_transit.dart';
import 'package:bagan_pilgrimage/services/app_settings.dart';

/// On-device SQLite database for everything that must work offline.
///
/// Split of responsibilities (agreed plan):
/// - Local DB (this file, per account): YBS/transit route cache,
///   recommended-places cache, the user's own locations, personal
///   transit lines (only the owner sees them), search history, trip
///   drafts, local settings and a generic sync queue. Trip GPS tracks,
///   the photo/video upload queue and want/visited marks already live
///   in the per-account JourneyStore file and keep syncing from there;
///   map tiles are cached by the tile layer (see MapBasemap).
/// - Backend (online only): account/sign-up, friends, posts,
///   like/comment, notifications, shared places, corrections and the
///   admin-managed transit lines every logged-in user sees.
/// - Sync: trip finish uploads track/media/caption, marks and custom
///   places sync up, transit/recommended data is version-checked and
///   refreshed into this cache when the server version changes.
///
/// One database file per account (keyed by [AppSettings.accountKey],
/// guest separate) so 2–3 accounts on one phone never mix local data.
/// Sign-up still needs internet; offline use is for logged-in users
/// whose data is already cached. Every operation fails soft (empty /
/// no-op) where SQLite is unavailable (web) so the app never crashes
/// because of the local DB.
class LocalDb {
  LocalDb._();
  static final LocalDb instance = LocalDb._();

  static const _dbVersion = 1;

  Database? _db;
  String? _openForKey;
  Future<Database?>? _opening;

  /// Database file name for an account key ('' = guest). Pure, tested.
  static String databaseFileNameFor(String accountKey) {
    final safe = accountKey.replaceAll(RegExp(r'[^A-Za-z0-9_-]'), '_');
    return safe.isEmpty
        ? 'travel_note_local_guest.db'
        : 'travel_note_local_$safe.db';
  }

  Future<Database?> _database() {
    if (kIsWeb) return Future.value(null);
    final key = AppSettings.instance.accountKey;
    if (_db != null && _openForKey == key) return Future.value(_db);
    return _opening ??= _open(key).whenComplete(() => _opening = null);
  }

  Future<Database?> _open(String key) async {
    try {
      if (_db != null && _openForKey != key) {
        await _db!.close();
        _db = null;
      }
      final dir = await getDatabasesPath();
      _db = await openDatabase(
        p.join(dir, databaseFileNameFor(key)),
        version: _dbVersion,
        onCreate: (db, version) async {
          await db.execute('''
            CREATE TABLE cache_entries (
              cache_key TEXT PRIMARY KEY,
              payload TEXT NOT NULL,
              version TEXT NOT NULL DEFAULT '',
              etag TEXT NOT NULL DEFAULT '',
              updated_at TEXT NOT NULL
            )''');
          await db.execute('''
            CREATE TABLE personal_transit_lines (
              id TEXT PRIMARY KEY,
              city_id TEXT NOT NULL,
              payload TEXT NOT NULL,
              updated_at TEXT NOT NULL
            )''');
          await db.execute('''
            CREATE TABLE saved_locations (
              id TEXT PRIMARY KEY,
              payload TEXT NOT NULL,
              updated_at TEXT NOT NULL
            )''');
          await db.execute('''
            CREATE TABLE search_history (
              scope TEXT NOT NULL,
              query TEXT NOT NULL,
              created_at TEXT NOT NULL,
              PRIMARY KEY (scope, query)
            )''');
          await db.execute('''
            CREATE TABLE trip_drafts (
              id TEXT PRIMARY KEY,
              payload TEXT NOT NULL,
              updated_at TEXT NOT NULL
            )''');
          await db.execute('''
            CREATE TABLE local_settings (
              setting_key TEXT PRIMARY KEY,
              value TEXT NOT NULL
            )''');
          await db.execute('''
            CREATE TABLE sync_queue (
              id TEXT PRIMARY KEY,
              kind TEXT NOT NULL,
              payload TEXT NOT NULL,
              attempts INTEGER NOT NULL DEFAULT 0,
              created_at TEXT NOT NULL
            )''');
        },
      );
      _openForKey = key;
      return _db;
    } catch (_) {
      _db = null;
      _openForKey = null;
      return null;
    }
  }

  // --- Generic JSON cache (transit routes, recommended places, …) ---

  Future<({Object? payload, String version, String etag})?> cacheGet(
    String key,
  ) async {
    final db = await _database();
    if (db == null) return null;
    try {
      final rows = await db.query(
        'cache_entries',
        where: 'cache_key = ?',
        whereArgs: [key],
        limit: 1,
      );
      if (rows.isEmpty) return null;
      return (
        payload: jsonDecode(rows.first['payload'] as String),
        version: rows.first['version'] as String? ?? '',
        etag: rows.first['etag'] as String? ?? '',
      );
    } catch (_) {
      return null;
    }
  }

  Future<void> cachePut(
    String key,
    Object? payload, {
    String version = '',
    String etag = '',
  }) async {
    final db = await _database();
    if (db == null) return;
    try {
      await db.insert('cache_entries', {
        'cache_key': key,
        'payload': jsonEncode(payload),
        'version': version,
        'etag': etag,
        'updated_at': DateTime.now().toUtc().toIso8601String(),
      }, conflictAlgorithm: ConflictAlgorithm.replace);
    } catch (_) {}
  }

  // --- Personal transit lines (local; shared copy on server only
  // when the owner posts it to friends/public) ---

  Future<List<PersonalTransitLine>> personalTransitLines(
    String cityId,
  ) async {
    final db = await _database();
    if (db == null) return const [];
    try {
      final rows = await db.query(
        'personal_transit_lines',
        where: 'city_id = ?',
        whereArgs: [cityId],
        orderBy: 'updated_at DESC',
      );
      return [
        for (final row in rows)
          PersonalTransitLine.fromJson(
            Map<String, dynamic>.from(
              jsonDecode(row['payload'] as String) as Map,
            ),
          ),
      ];
    } catch (_) {
      return const [];
    }
  }

  Future<void> savePersonalTransitLine(PersonalTransitLine line) async {
    final db = await _database();
    if (db == null) return;
    final stamped = line.copyWith(updatedAt: DateTime.now());
    try {
      await db.insert('personal_transit_lines', {
        'id': stamped.id,
        'city_id': stamped.cityId,
        'payload': jsonEncode(stamped.toJson()),
        'updated_at': stamped.updatedAt!.toUtc().toIso8601String(),
      }, conflictAlgorithm: ConflictAlgorithm.replace);
    } catch (_) {}
  }

  Future<void> deletePersonalTransitLine(String id) async {
    final db = await _database();
    if (db == null) return;
    try {
      await db.delete(
        'personal_transit_lines',
        where: 'id = ?',
        whereArgs: [id],
      );
    } catch (_) {}
  }

  // --- Own / saved-copy locations ---

  Future<List<SavedLocalLocation>> savedLocations() async {
    final db = await _database();
    if (db == null) return const [];
    try {
      final rows = await db.query(
        'saved_locations',
        orderBy: 'updated_at DESC',
      );
      return [
        for (final row in rows)
          SavedLocalLocation.fromJson(
            Map<String, dynamic>.from(
              jsonDecode(row['payload'] as String) as Map,
            ),
          ),
      ];
    } catch (_) {
      return const [];
    }
  }

  Future<void> saveLocation(SavedLocalLocation location) async {
    final db = await _database();
    if (db == null) return;
    try {
      await db.insert('saved_locations', {
        'id': location.id,
        'payload': jsonEncode(location.toJson()),
        'updated_at': (location.updatedAt ?? DateTime.now())
            .toUtc()
            .toIso8601String(),
      }, conflictAlgorithm: ConflictAlgorithm.replace);
    } catch (_) {}
  }

  Future<void> deleteSavedLocation(String id) async {
    final db = await _database();
    if (db == null) return;
    try {
      await db.delete('saved_locations', where: 'id = ?', whereArgs: [id]);
    } catch (_) {}
  }

  // --- Search history ---

  Future<void> addSearchHistory(String scope, String query) async {
    final trimmed = query.trim();
    if (trimmed.isEmpty) return;
    final db = await _database();
    if (db == null) return;
    try {
      await db.insert('search_history', {
        'scope': scope,
        'query': trimmed,
        'created_at': DateTime.now().toUtc().toIso8601String(),
      }, conflictAlgorithm: ConflictAlgorithm.replace);
      // Keep only the newest 30 per scope so the DB stays small.
      await db.rawDelete(
        'DELETE FROM search_history WHERE scope = ? AND query NOT IN '
        '(SELECT query FROM search_history WHERE scope = ? '
        'ORDER BY created_at DESC LIMIT 30)',
        [scope, scope],
      );
    } catch (_) {}
  }

  Future<List<String>> searchHistory(String scope) async {
    final db = await _database();
    if (db == null) return const [];
    try {
      final rows = await db.query(
        'search_history',
        columns: ['query'],
        where: 'scope = ?',
        whereArgs: [scope],
        orderBy: 'created_at DESC',
        limit: 30,
      );
      return [for (final row in rows) row['query'] as String];
    } catch (_) {
      return const [];
    }
  }

  // --- Trip drafts (unfinished trips kept on device) ---

  Future<void> saveTripDraft(String id, Map<String, dynamic> payload) async {
    final db = await _database();
    if (db == null) return;
    try {
      await db.insert('trip_drafts', {
        'id': id,
        'payload': jsonEncode(payload),
        'updated_at': DateTime.now().toUtc().toIso8601String(),
      }, conflictAlgorithm: ConflictAlgorithm.replace);
    } catch (_) {}
  }

  Future<List<Map<String, dynamic>>> tripDrafts() async {
    final db = await _database();
    if (db == null) return const [];
    try {
      final rows = await db.query('trip_drafts', orderBy: 'updated_at DESC');
      return [
        for (final row in rows)
          Map<String, dynamic>.from(
            jsonDecode(row['payload'] as String) as Map,
          ),
      ];
    } catch (_) {
      return const [];
    }
  }

  Future<void> deleteTripDraft(String id) async {
    final db = await _database();
    if (db == null) return;
    try {
      await db.delete('trip_drafts', where: 'id = ?', whereArgs: [id]);
    } catch (_) {}
  }

  // --- Local-only settings ---

  Future<String?> localSetting(String key) async {
    final db = await _database();
    if (db == null) return null;
    try {
      final rows = await db.query(
        'local_settings',
        where: 'setting_key = ?',
        whereArgs: [key],
        limit: 1,
      );
      return rows.isEmpty ? null : rows.first['value'] as String?;
    } catch (_) {
      return null;
    }
  }

  Future<void> setLocalSetting(String key, String value) async {
    final db = await _database();
    if (db == null) return;
    try {
      await db.insert('local_settings', {
        'setting_key': key,
        'value': value,
      }, conflictAlgorithm: ConflictAlgorithm.replace);
    } catch (_) {}
  }

  // --- Generic sync queue (offline writes waiting for the server) ---

  Future<void> enqueueSync(String kind, Map<String, dynamic> payload) async {
    final db = await _database();
    if (db == null) return;
    try {
      await db.insert('sync_queue', {
        'id': 'sync-${DateTime.now().microsecondsSinceEpoch}',
        'kind': kind,
        'payload': jsonEncode(payload),
        'attempts': 0,
        'created_at': DateTime.now().toUtc().toIso8601String(),
      });
    } catch (_) {}
  }

  Future<List<({String id, String kind, Map<String, dynamic> payload})>>
  pendingSync() async {
    final db = await _database();
    if (db == null) return const [];
    try {
      final rows = await db.query('sync_queue', orderBy: 'created_at ASC');
      return [
        for (final row in rows)
          (
            id: row['id'] as String,
            kind: row['kind'] as String,
            payload: Map<String, dynamic>.from(
              jsonDecode(row['payload'] as String) as Map,
            ),
          ),
      ];
    } catch (_) {
      return const [];
    }
  }

  Future<void> removeSync(String id) async {
    final db = await _database();
    if (db == null) return;
    try {
      await db.delete('sync_queue', where: 'id = ?', whereArgs: [id]);
    } catch (_) {}
  }
}
