import 'package:flutter/foundation.dart';
import '../../features/music/models/music_models.dart';
import 'audio_cache_service.dart';
import 'playback_resolver.dart';
import 'track_metadata_store.dart';
import 'youtube_music_service.dart';

/// Offline-first Repository (Single Source of Truth) inspired by Echo-Music.
/// Separates fast metadata access from background stream URL pre-warming.
class MusicRepository {
  final YoutubeMusicService _musicService;
  final Map<String, String> _prewarmedStreamUrls = {};

  MusicRepository(this._musicService);

  /// Returns track metadata from local store first, or null if not yet cached.
  Future<YoutubeTrack?> getLocalTrack(String trackId) async {
    return TrackMetadataStore.getTrackMetadata(trackId);
  }

  /// Resolves a playable stream or local file, using pre-warmed URLs when available.
  Future<PlaybackResolutionResult> resolvePlayableSource(
    YoutubeTrack track, {
    bool forceRefresh = false,
  }) async {
    if (!forceRefresh) {
      final cachedFile = await AudioCacheService.getCachedTrackFile(track.id);
      if (cachedFile != null && await cachedFile.exists()) {
        return PlaybackResolutionResult.success(
          url: cachedFile.path,
          sourceType: 'local_cache',
        );
      }

      final prewarmed = _prewarmedStreamUrls.remove(track.id);
      if (prewarmed != null && prewarmed.isNotEmpty) {
        debugPrint('[MusicRepository] Using pre-warmed stream URL for ${track.title}');
        return PlaybackResolutionResult.success(
          url: prewarmed,
          sourceType: 'prewarmed_stream',
        );
      }
    } else {
      _prewarmedStreamUrls.remove(track.id);
    }

    return PlaybackResolver.resolveAudioSource(
      track: track,
      musicService: _musicService,
      forceRefresh: forceRefresh,
    );
  }

  /// Pre-warms the stream URL for the upcoming track in the background
  /// without blocking playback or competing for full-file download bandwidth.
  Future<void> prewarmNextTrack(YoutubeTrack nextTrack) async {
    if (_prewarmedStreamUrls.containsKey(nextTrack.id)) return;
    try {
      final res = await PlaybackResolver.resolveAudioSource(
        track: nextTrack,
        musicService: _musicService,
      );
      if (res.isPlayable && res.url != null && res.url!.isNotEmpty) {
        _prewarmedStreamUrls[nextTrack.id] = res.url!;
        debugPrint('[MusicRepository] Pre-warmed next track: ${nextTrack.title}');
      }
    } catch (_) {}
  }
}
