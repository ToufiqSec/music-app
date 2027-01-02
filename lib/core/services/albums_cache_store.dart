import 'dart:convert';
import 'package:flutter/foundation.dart';
import '../../features/music/models/music_models.dart';
import 'hive_cache_service.dart';

class AlbumsCachedEntry {
  final List<Map<String, dynamic>> albumsJson;
  final DateTime timestamp;

  const AlbumsCachedEntry({
    required this.albumsJson,
    required this.timestamp,
  });

  bool get isExpired {
    return DateTime.now().difference(timestamp) > const Duration(minutes: 10);
  }
}

class AlbumTracksCachedEntry {
  final List<YoutubeTrack> tracks;
  final DateTime timestamp;

  const AlbumTracksCachedEntry({
    required this.tracks,
    required this.timestamp,
  });

  bool get isExpired {
    return DateTime.now().difference(timestamp) > const Duration(minutes: 30);
  }
}

/// Hive-backed persistent cache store for Albums catalog lists and album tracklists.
/// Enables instant rendering of cached albums followed by silent background refresh.
class AlbumsCacheStore {
  AlbumsCacheStore._();

  static const String _categoryPrefix = 'cat:';
  static const String _tracksPrefix = 'tracks:';

  static final Map<String, AlbumsCachedEntry> _albumsMemoryCache = {};
  static final Map<String, AlbumTracksCachedEntry> _tracksMemoryCache = {};
  static bool _initialized = false;

  static Future<void> init() async {
    if (_initialized) return;
    try {
      await HiveCacheService.init();
      final box = HiveCacheService.albumsBox;
      if (box != null) {
        for (final dynamic rawKey in box.keys) {
          final key = rawKey.toString();
          final rawJson = box.get(key);
          if (rawJson == null || rawJson.isEmpty) continue;
          try {
            final data = json.decode(rawJson) as Map<String, dynamic>;
            final timestamp = DateTime.parse(data['timestamp'] as String);

            if (key.startsWith(_categoryPrefix)) {
              final cacheKey = key.substring(_categoryPrefix.length);
              final rawAlbums = data['albums'];
              if (rawAlbums is List) {
                final albumsJson = rawAlbums
                    .whereType<Map>()
                    .map((item) => Map<String, dynamic>.from(item))
                    .toList();
                _albumsMemoryCache[cacheKey] = AlbumsCachedEntry(
                  albumsJson: albumsJson,
                  timestamp: timestamp,
                );
              }
            } else if (key.startsWith(_tracksPrefix)) {
              final albumId = key.substring(_tracksPrefix.length);
              final rawTracks = data['tracks'];
              if (rawTracks is List) {
                final tracks = rawTracks
                    .whereType<Map>()
                    .map((item) => YoutubeTrack.fromJson(Map<String, dynamic>.from(item)))
                    .where((t) => t.id.isNotEmpty)
                    .toList();
                _tracksMemoryCache[albumId] = AlbumTracksCachedEntry(
                  tracks: tracks,
                  timestamp: timestamp,
                );
              }
            }
          } catch (entryError) {
            debugPrint('[AlbumsCacheStore] Skipping corrupt entry "$key": $entryError');
          }
        }
      }
      _initialized = true;
    } catch (e) {
      debugPrint('[AlbumsCacheStore] Init error: $e');
    }
  }

  static AlbumsCachedEntry? getCachedAlbums(String cacheKey) {
    return _albumsMemoryCache[cacheKey.trim().toLowerCase()];
  }

  static Future<void> saveAlbums(
    String cacheKey,
    List<Map<String, dynamic>> albumsJson,
  ) async {
    final normalizedKey = cacheKey.trim().toLowerCase();
    final now = DateTime.now();
    _albumsMemoryCache[normalizedKey] = AlbumsCachedEntry(
      albumsJson: albumsJson,
      timestamp: now,
    );

    try {
      final box = HiveCacheService.albumsBox;
      if (box == null) return;
      await box.put(
        '$_categoryPrefix$normalizedKey',
        json.encode({
          'timestamp': now.toIso8601String(),
          'albums': albumsJson,
        }),
      );
    } catch (e) {
      debugPrint('[AlbumsCacheStore] Persist albums error: $e');
    }
  }

  static AlbumTracksCachedEntry? getCachedTracks(String albumId) {
    return _tracksMemoryCache[albumId];
  }

  static Future<void> saveTracks(String albumId, List<YoutubeTrack> tracks) async {
    final now = DateTime.now();
    _tracksMemoryCache[albumId] = AlbumTracksCachedEntry(
      tracks: tracks,
      timestamp: now,
    );

    try {
      final box = HiveCacheService.albumsBox;
      if (box == null) return;
      await box.put(
        '$_tracksPrefix$albumId',
        json.encode({
          'timestamp': now.toIso8601String(),
          'tracks': tracks.map((t) => t.toJson()).toList(),
        }),
      );
    } catch (e) {
      debugPrint('[AlbumsCacheStore] Persist tracks error: $e');
    }
  }

  static Future<void> clear() async {
    _albumsMemoryCache.clear();
    _tracksMemoryCache.clear();
    try {
      final box = HiveCacheService.albumsBox;
      await box?.clear();
    } catch (_) {}
  }
}
