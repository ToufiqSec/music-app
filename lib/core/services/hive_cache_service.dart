import 'package:flutter/foundation.dart';
import 'package:hive_flutter/hive_flutter.dart';

/// Centralized Hive initialization for lightweight JSON-string caches.
/// Degrades gracefully if local storage cannot be initialized (e.g., in headless tests).
class HiveCacheService {
  HiveCacheService._();

  static const String homeBoxName = 'home_sections_cache';
  static const String albumsBoxName = 'albums_cache';

  static bool _initialized = false;
  static Box<String>? _homeBox;
  static Box<String>? _albumsBox;

  static Box<String>? get homeBox => _homeBox;
  static Box<String>? get albumsBox => _albumsBox;
  static bool get isReady => _initialized && _homeBox != null && _albumsBox != null;

  static Future<void> init() async {
    if (_initialized && _homeBox != null && _albumsBox != null) return;
    try {
      await Hive.initFlutter();
      _homeBox = await _openStringBox(homeBoxName);
      _albumsBox = await _openStringBox(albumsBoxName);
      _initialized = true;
    } catch (e) {
      debugPrint('[HiveCacheService] Init error: $e');
    }
  }

  static Future<Box<String>?> _openStringBox(String name) async {
    try {
      if (Hive.isBoxOpen(name)) {
        return Hive.box<String>(name);
      }
      return await Hive.openBox<String>(name);
    } catch (e) {
      debugPrint('[HiveCacheService] Failed to open box "$name": $e');
      return null;
    }
  }
}
