import 'dart:convert';
import 'package:flutter/foundation.dart';
import '../../features/music/models/music_models.dart';
import 'hive_cache_service.dart';

class HomeCachedData {
  final List<YoutubeTrack> quickPicks;
  final List<YoutubeTrack> carousel1;
  final List<YoutubeTrack> carousel2;
  final List<YoutubeTrack> carousel3;
  final List<YoutubeTrack> carousel4;
  final List<YoutubeTrack> carousel5;
  final List<YoutubeTrack> carousel6;
  final DateTime timestamp;

  const HomeCachedData({
    required this.quickPicks,
    required this.carousel1,
    required this.carousel2,
    required this.carousel3,
    required this.carousel4,
    required this.carousel5,
    required this.carousel6,
    required this.timestamp,
  });

  bool get isExpired {
    return DateTime.now().difference(timestamp) > const Duration(minutes: 10);
  }
}

/// Hive-backed stale-while-revalidate cache store for Home sections.
/// Shows cached sections instantly on boot and filter switches, then refreshes in background.
class HomeSectionCacheStore {
  static final Map<String, HomeCachedData> _memoryCache = {};
  static bool _initialized = false;

  static Future<void> init() async {
    if (_initialized) return;
    try {
      await HiveCacheService.init();
      final box = HiveCacheService.homeBox;
      if (box != null) {
        for (final dynamic rawKey in box.keys) {
          final filter = rawKey.toString();
          final rawJson = box.get(filter);
          if (rawJson == null || rawJson.isEmpty) continue;
          try {
            final data = json.decode(rawJson) as Map<String, dynamic>;
            final timestamp = DateTime.parse(data['timestamp'] as String);

            List<YoutubeTrack> parseList(dynamic raw) {
              if (raw is! List) return [];
              return raw
                  .whereType<Map>()
                  .map((item) => YoutubeTrack.fromJson(Map<String, dynamic>.from(item)))
                  .toList();
            }

            _memoryCache[filter] = HomeCachedData(
              quickPicks: parseList(data['quickPicks']),
              carousel1: parseList(data['carousel1']),
              carousel2: parseList(data['carousel2']),
              carousel3: parseList(data['carousel3']),
              carousel4: parseList(data['carousel4']),
              carousel5: parseList(data['carousel5']),
              carousel6: parseList(data['carousel6']),
              timestamp: timestamp,
            );
          } catch (entryError) {
            debugPrint('[HomeSectionCacheStore] Skipping corrupt entry "$filter": $entryError');
          }
        }
      }
      _initialized = true;
    } catch (e) {
      debugPrint('[HomeSectionCacheStore] Init error: $e');
    }
  }

  static HomeCachedData? getCached(String filter) {
    return _memoryCache[filter];
  }

  static Future<void> save(String filter, HomeCachedData data) async {
    _memoryCache[filter] = data;

    try {
      final box = HiveCacheService.homeBox;
      if (box == null) return;

      List<Map<String, dynamic>> serializeList(List<YoutubeTrack> tracks) {
        return tracks.map((t) => t.toJson()).toList();
      }

      final payload = {
        'timestamp': data.timestamp.toIso8601String(),
        'quickPicks': serializeList(data.quickPicks),
        'carousel1': serializeList(data.carousel1),
        'carousel2': serializeList(data.carousel2),
        'carousel3': serializeList(data.carousel3),
        'carousel4': serializeList(data.carousel4),
        'carousel5': serializeList(data.carousel5),
        'carousel6': serializeList(data.carousel6),
      };

      await box.put(filter, json.encode(payload));
    } catch (e) {
      debugPrint('[HomeSectionCacheStore] Persist error: $e');
    }
  }

  static Future<void> clear() async {
    _memoryCache.clear();
    try {
      final box = HiveCacheService.homeBox;
      await box?.clear();
    } catch (_) {}
  }
}
