import 'dart:async';
import 'package:flutter/foundation.dart';
import 'package:audio_service/audio_service.dart';
import 'package:just_audio/just_audio.dart';
import '../features/music/models/music_models.dart';
import '../core/services/audio_cache_service.dart';
import '../core/services/youtube_music_service.dart';
import '../core/services/track_metadata_store.dart';
import '../core/services/supabase_service.dart';
import '../core/services/related_tracks_engine.dart';
import '../core/services/taste_engine.dart';
import '../core/services/curated_tracks.dart';
import '../widgets/generated_cover_art.dart';
import '../services/audio_handler.dart';
import '../core/services/playback_resolver.dart';
import '../core/services/playback_transition_controller.dart';
import '../core/services/music_repository.dart';
import '../core/services/sponsor_block_service.dart';

enum RepeatMode { off, all, one }

class AudioProvider extends ChangeNotifier {
  final MyAudioHandler _audioHandler;
  final YoutubeMusicService _musicService = YoutubeMusicService();
  final PlaybackTransitionController _transitionController = PlaybackTransitionController();
  late final RelatedTracksEngine _relatedEngine;
  late final MusicRepository _repository = MusicRepository(_musicService);

  bool _sponsorSkipEnabled = true;
  List<SkipSegment> _activeSkipSegments = const [];
  String? _lastSkippedSegmentKey;

  YoutubeTrack? _currentTrack;
  List<YoutubeTrack> _playlistQueue = [];
  List<YoutubeTrack> _originalQueue = [];
  int _currentIndex = -1;
  int _consecutivePlaybackFailures = 0;
  static const int _maxConsecutiveFailures = 3;

  bool _isPlaying = false;
  bool _isBuffering = false;
  bool _isShuffle = false;
  RepeatMode _repeatMode = RepeatMode.off;

  // Autoplay & Smooth Transition controls (Issue 8)
  bool _autoplayEnabled = true;
  double _crossfadeSeconds = 2.0;
  int _lastSavedPositionSecond = 0;

  Duration _position = Duration.zero;
  Duration _duration = Duration.zero;
  Duration _bufferedPosition = Duration.zero;

  // Track pre-fetch flag to avoid duplicate trigger per song
  bool _preFetchedNextTrack = false;
  String? _playbackErrorMessage;
  final ValueNotifier<String?> playbackErrorNotifier = ValueNotifier<String?>(null);
  final Set<String> _retriedPreviewCutoffTrackIds = {};
  Timer? _seekDebounceTimer;
  Timer? _backgroundCacheTimer;
  final List<StreamSubscription<dynamic>> _subscriptions = [];

  // Listen Together Room delegate callback (Spec Section 1 & 6)
  Future<bool> Function()? onTrackCompletedInRoom;

  // Download states for offline tracks
  final Map<String, double> _downloadProgress = {};
  StreamSubscription<double>? _currentDownloadSubscription;
  Timer? _bufferingWatchdogTimer;

  void _startBufferingWatchdog() {
    _bufferingWatchdogTimer?.cancel();
    _bufferingWatchdogTimer = Timer(const Duration(seconds: 8), () {
      if (_isBuffering) {
        debugPrint('[AudioProvider] Watchdog: Buffering timed out. Attempting resume.');
        _isBuffering = false;
        notifyListeners();
        if (_isPlaying && _audioHandler.player.processingState != ProcessingState.completed) {
          _audioHandler.play().catchError((_) {});
        }
      }
    });
  }

  // Persistent Favorites & Playlists state
  Set<String> _favoriteIds = {};
  List<YoutubeTrack> _historyTracks = [];
  Map<String, List<String>> _userPlaylists = {};

  AudioProvider(this._audioHandler) {
    _relatedEngine = RelatedTracksEngine(_musicService);
    _initListeners();
    _loadUserLibrary();
  }

  // Getters
  YoutubeTrack? get currentTrack => _currentTrack;
  List<YoutubeTrack> get playlistQueue => _playlistQueue;
  int get currentIndex => _currentIndex;
  bool get isPlaying => _isPlaying;
  bool get isBuffering => _isBuffering;
  bool get isShuffle => _isShuffle;
  RepeatMode get repeatMode => _repeatMode;
  bool get autoplayEnabled => _autoplayEnabled;
  bool get sponsorSkipEnabled => _sponsorSkipEnabled;
  double get crossfadeSeconds => _crossfadeSeconds;

  void toggleSponsorSkip() {
    _sponsorSkipEnabled = !_sponsorSkipEnabled;
    notifyListeners();
  }

  // Sleep Timer
  Timer? _sleepTimer;
  DateTime? _sleepTimerEndTime;

  bool get hasActiveSleepTimer => _sleepTimer != null && _sleepTimer!.isActive;
  int get sleepTimerRemainingMinutes {
    if (_sleepTimerEndTime == null) return 0;
    final diff = _sleepTimerEndTime!.difference(DateTime.now()).inMinutes;
    return diff > 0 ? diff + 1 : 0;
  }

  void setSleepTimer(int minutes) {
    _sleepTimer?.cancel();
    if (minutes <= 0) {
      _sleepTimer = null;
      _sleepTimerEndTime = null;
      notifyListeners();
      return;
    }

    _sleepTimerEndTime = DateTime.now().add(Duration(minutes: minutes));
    _sleepTimer = Timer(Duration(minutes: minutes), () async {
      await _audioHandler.pause();
      _sleepTimer = null;
      _sleepTimerEndTime = null;
      notifyListeners();
    });
    notifyListeners();
  }

  void cancelSleepTimer() {
    setSleepTimer(0);
  }
  Duration get position => _position;
  Duration get duration => _duration;
  Duration get bufferedPosition => _bufferedPosition;
  Map<String, double> get downloadProgress => _downloadProgress;
  YoutubeMusicService get musicService => _musicService;
  Set<String> get favoriteIds => _favoriteIds;
  List<YoutubeTrack> get historyTracks => _historyTracks;
  Map<String, List<String>> get userPlaylists => _userPlaylists;
  String? get playbackErrorMessage => _playbackErrorMessage;

  void clearPlaybackErrorMessage() {
    _playbackErrorMessage = null;
    playbackErrorNotifier.value = null;
  }

  Future<void> retryCurrentTrack() async {
    if (_currentTrack != null) {
      _playbackErrorMessage = null;
      playbackErrorNotifier.value = null;
      _musicService.invalidateCache(_currentTrack!.id);
      await playTrack(_currentTrack!, _playlistQueue.isNotEmpty ? _playlistQueue : null);
    }
  }

  bool isTrackLiked(String trackId) => _favoriteIds.contains(trackId);

  void toggleAutoplay() {
    _autoplayEnabled = !_autoplayEnabled;
    notifyListeners();
  }

  void setCrossfadeSeconds(double seconds) {
    _crossfadeSeconds = seconds.clamp(0.0, 5.0);
    notifyListeners();
  }

  Future<void> _loadUserLibrary() async {
    await TrackMetadataStore.init();
    _favoriteIds = await TrackMetadataStore.getFavoriteIds();
    _historyTracks = await TrackMetadataStore.getListeningHistory();
    _userPlaylists = await TrackMetadataStore.getUserPlaylists();
    notifyListeners();

    // If authenticated with Supabase, sync down cloud data to local disk cache
    if (SupabaseService.isAuthenticated) {
      SupabaseService.syncDownAllUserData().then((_) async {
        _favoriteIds = await TrackMetadataStore.getFavoriteIds();
        _historyTracks = await TrackMetadataStore.getListeningHistory();
        _userPlaylists = await TrackMetadataStore.getUserPlaylists();
        notifyListeners();
      });
    }
  }

  void _initListeners() {
    // Wire OS lockscreen, notification, and headphone skip buttons to AudioProvider queue
    _audioHandler.onSkipToNext = playNext;
    _audioHandler.onSkipToPrevious = playPrevious;

    _subscriptions.add(
      _audioHandler.playbackState.listen((state) {
        _isPlaying = state.playing;
        final wasBuffering = _isBuffering;
        _isBuffering = state.processingState == AudioProcessingState.buffering ||
            state.processingState == AudioProcessingState.loading;
        if (_isBuffering && !wasBuffering) {
          _startBufferingWatchdog();
        } else if (!_isBuffering) {
          _bufferingWatchdogTimer?.cancel();
        }
        notifyListeners();
      }),
    );

    _subscriptions.add(
      _audioHandler.player.positionStream.listen((pos) {
        _position = pos;
        _checkAndPrefetchNextTrack(pos);
        _checkAndSaveResumePosition(pos);
        if (_sponsorSkipEnabled && _activeSkipSegments.isNotEmpty && _currentTrack != null) {
          for (final seg in _activeSkipSegments) {
            if (seg.contains(pos)) {
              final key = '${_currentTrack!.id}_${seg.start.inMilliseconds}';
              if (_lastSkippedSegmentKey != key) {
                _lastSkippedSegmentKey = key;
                debugPrint('[SponsorBlock] Skipping ${seg.category} segment (${seg.start.inSeconds}s -> ${seg.end.inSeconds}s)');
                seekImmediate(seg.end);
                break;
              }
            }
          }
        }
        // Fallback auto-progression trigger if stream finishes without emitting ProcessingState.completed
        if (_duration > Duration.zero &&
            pos >= _duration &&
            !_transitionController.isCompleting &&
            _isPlaying) {
          _onTrackCompleted();
        }
        notifyListeners();
      }),
    );

    _subscriptions.add(
      _audioHandler.player.durationStream.listen((dur) {
        if (dur != null) {
          _duration = dur;
          notifyListeners();
        }
      }),
    );

    _subscriptions.add(
      _audioHandler.player.bufferedPositionStream.listen((buffered) {
        _bufferedPosition = buffered;
        notifyListeners();
      }),
    );

    // Auto-advance, repeat one, or Autoplay next related track on completion (Single owner via state machine)
    _subscriptions.add(
      _audioHandler.player.playerStateStream.listen((state) {
        if (state.processingState == ProcessingState.completed &&
            !_transitionController.isCompleting) {
          _onTrackCompleted();
        }
      }),
    );
  }

  /// Handles track completion with queue precedence and dynamic related autoplay
  Future<void> _onTrackCompleted() async {
    final completingRequestId = _transitionController.currentRequestId;
    if (!_transitionController.tryBeginCompletion(completingRequestId)) return;

    try {
      if (_currentTrack != null) {
        TrackMetadataStore.clearPlaybackPosition(_currentTrack!.id);
        _relatedEngine.markTrackPlayed(_currentTrack!.id);
        TasteEngine.recordPlaySignal(_currentTrack!.artist).catchError((_) {});
      }

      // 1. Repeat One
      if (_repeatMode == RepeatMode.one && _currentTrack != null) {
        seekTo(Duration.zero);
        await _audioHandler.play();
        return;
      }

      // Check if Listen Together room is active and delegates queue progression
      if (onTrackCompletedInRoom != null) {
        final handled = await onTrackCompletedInRoom!();
        if (handled) return;
      }

      // Check for true premature preview cutoff (e.g. 30s preview when full track is >60s)
      // Only runs if stream duration was actually short and we haven't already retried this track
      if (_currentTrack != null &&
          _currentTrack!.durationSeconds > 60 &&
          _duration.inSeconds > 0 &&
          _duration.inSeconds < 45 &&
          !_retriedPreviewCutoffTrackIds.contains(_currentTrack!.id)) {
        _retriedPreviewCutoffTrackIds.add(_currentTrack!.id);
        debugPrint('[AudioProvider] Detected premature preview cutoff for ${_currentTrack!.title}. Resolving full stream...');
        final fullStreamUrl = await _musicService.getAudioStreamUrl(
          _currentTrack!.id,
          fallbackQuery: '${_currentTrack!.title} ${_currentTrack!.artist} full audio',
          forceRefresh: true,
        );
        if (fullStreamUrl != null) {
          await _audioHandler.playTrackUrl(_currentTrack!.toMediaItem(), fullStreamUrl);
          return;
        }
      }

      // 2. Play remaining queue first
      final nextIdx = _getNextIndex();
      if (nextIdx != null && nextIdx < _playlistQueue.length) {
        _currentIndex = nextIdx;
        await playTrack(_playlistQueue[nextIdx]);
        return;
      }

      // 3. Queue ended -> Continue with Autoplay related track if enabled
      if (_autoplayEnabled && _currentTrack != null) {
        YoutubeTrack? nextTrack;
        try {
          nextTrack = await _relatedEngine.findNextRelatedTrack(_currentTrack!).timeout(
            const Duration(seconds: 6),
            onTimeout: () => null,
          );
        } catch (e) {
          debugPrint('[AudioProvider] Autoplay findNextRelatedTrack failed: $e');
        }

        // Fallback: If related track query returned nothing, pick fallback catalog track
        nextTrack ??= _findFallbackAutoplayTrack();

        if (nextTrack != null) {
          _playlistQueue.add(nextTrack);
          _currentIndex = _playlistQueue.length - 1;
          await playTrack(nextTrack);
          return;
        }
      }

      // 4. Fallback queue wrap (Repeat All or Queue loop)
      if (_playlistQueue.isNotEmpty) {
        if (_repeatMode == RepeatMode.all || _autoplayEnabled) {
          _currentIndex = 0;
          await playTrack(_playlistQueue[0]);
          return;
        }
      }
    } catch (e) {
      debugPrint('[AudioProvider] _onTrackCompleted error: $e');
    } finally {
      _transitionController.finishCompletion();
    }
  }

  /// Finds a non-duplicate fallback track from listening history or curated catalog
  YoutubeTrack? _findFallbackAutoplayTrack() {
    final currentId = _currentTrack?.id;
    final queueIds = _playlistQueue.map((t) => t.id).toSet();

    // 1. Check history tracks
    for (final h in _historyTracks) {
      if (h.id != currentId && !queueIds.contains(h.id)) {
        return h;
      }
    }

    // 2. Check verified catalog tracks
    for (final t in CuratedTracks.allCatalogTracks) {
      if (t.id != currentId && !queueIds.contains(t.id)) {
        return t;
      }
    }

    // 3. Fallback to any curated track
    if (CuratedTracks.allCatalogTracks.isNotEmpty) {
      return CuratedTracks.allCatalogTracks.first;
    }

    return null;
  }

  /// Gapless pre-fetching & related candidate prefetch
  void _checkAndPrefetchNextTrack(Duration currentPos) {
    if (_duration.inMilliseconds > 0 && !_preFetchedNextTrack) {
      final progressRatio = currentPos.inMilliseconds / _duration.inMilliseconds;
      if (progressRatio >= 0.80) {
        _preFetchedNextTrack = true;
        _prefetchNextInQueue();
        if (_autoplayEnabled && _currentTrack != null) {
          _relatedEngine.prefetchForTrack(_currentTrack!);
        }
      }
    }
  }

  /// Long Audio Playback Position Memory (Issue 6 Part A)
  void _checkAndSaveResumePosition(Duration pos) {
    if (_currentTrack == null) return;
    final isLong = _currentTrack!.durationSeconds > 900 ||
        AudioTypeDetector.detect(_currentTrack!.title, _currentTrack!.artist, _currentTrack!.durationSeconds) != AudioContentType.song;
    if (!isLong) return;

    final sec = pos.inSeconds;
    if (sec > 15 && (sec - _lastSavedPositionSecond).abs() >= 10) {
      _lastSavedPositionSecond = sec;
      TrackMetadataStore.savePlaybackPosition(_currentTrack!.id, sec);
    }
  }

  Future<void> _prefetchNextInQueue() async {
    final nextIdx = _getNextIndex();
    if (nextIdx != null && nextIdx < _playlistQueue.length) {
      final nextTrack = _playlistQueue[nextIdx];
      await _repository.prewarmNextTrack(nextTrack);
      final url = (nextTrack.audioStreamUrl != null && nextTrack.audioStreamUrl!.isNotEmpty)
          ? nextTrack.audioStreamUrl
          : await _musicService.getAudioStreamUrl(nextTrack.id);
      if (url != null && !await AudioCacheService.isTrackCached(nextTrack.id)) {
        // Pre-cache next track into disk silently with metadata
        AudioCacheService.downloadAndCacheTrack(
          nextTrack.id,
          url,
          trackMetadata: nextTrack,
        ).listen(null, onError: (_) {});
      }
    }
  }

  TransitionRepeatMode get _transitionRepeatMode {
    switch (_repeatMode) {
      case RepeatMode.off:
        return TransitionRepeatMode.off;
      case RepeatMode.all:
        return TransitionRepeatMode.all;
      case RepeatMode.one:
        return TransitionRepeatMode.one;
    }
  }

  int? _getNextIndex() {
    return _transitionController.computeNextIndex(
      currentIndex: _currentIndex,
      queueLength: _playlistQueue.length,
      repeatMode: _transitionRepeatMode,
    );
  }

  int? _getPreviousIndex() {
    return _transitionController.computePreviousIndex(
      currentIndex: _currentIndex,
      queueLength: _playlistQueue.length,
      repeatMode: _transitionRepeatMode,
    );
  }

  /// Plays a track using the multi-tier zero-delay pipeline:
  /// Tier 3: Local cache -> Tier 1: JioSaavn -> Tier 2: YouTube
  Future<void> playTrack(YoutubeTrack track, [List<YoutubeTrack>? queue]) async {
    final requestId = _transitionController.beginPlayRequest();

    if (queue != null) {
      _playlistQueue = List.from(queue);
      _currentIndex = _playlistQueue.indexWhere((t) => t.id == track.id);
      if (_currentIndex == -1) {
        _playlistQueue.insert(0, track);
        _currentIndex = 0;
      }
    } else {
      final existingIdx = _playlistQueue.indexWhere((t) => t.id == track.id);
      if (existingIdx != -1) {
        _currentIndex = existingIdx;
      } else {
        _playlistQueue.add(track);
        _currentIndex = _playlistQueue.length - 1;
      }
    }

    _currentTrack = track;
    _preFetchedNextTrack = false;
    _isBuffering = true;
    _startBufferingWatchdog();
    notifyListeners();

    // Check long audio resume position (Issue 6 Part A)
    final isLong = track.durationSeconds > 900 ||
        AudioTypeDetector.detect(track.title, track.artist, track.durationSeconds) != AudioContentType.song;
    int resumeSeconds = 0;
    if (isLong) {
      resumeSeconds = await TrackMetadataStore.getPlaybackPosition(track.id);
      // Reset if already near the end of the episode to avoid immediate completion/skip
      if (track.durationSeconds > 0 && resumeSeconds >= (track.durationSeconds - 15)) {
        resumeSeconds = 0;
      }
    }

    // Record to listening history & adaptive taste engine
    TasteEngine.recordPlaySignal(track.artist).catchError((_) {});
    TrackMetadataStore.addToHistory(track).then((_) {
      TrackMetadataStore.getListeningHistory().then((h) {
        _historyTracks = h;
        notifyListeners();
      });
    });
    SupabaseService.syncAddListeningHistory(track).catchError((_) {});

    String? resolvedUrl;
    try {
      // 1. Unified audio resolution via offline-first MusicRepository
      _activeSkipSegments = const [];
      _lastSkippedSegmentKey = null;
      if (_sponsorSkipEnabled) {
        SponsorBlockService.fetchSegments(track.id).then((segs) {
          if (_currentTrack?.id == track.id) {
            _activeSkipSegments = segs;
          }
        }).catchError((_) {});
      }

      var resolution = await _repository.resolvePlayableSource(track);
      if (!_transitionController.isCurrentRequest(requestId)) return;

      // Retry once on failure with forceRefresh if initial resolution failed (Issue 2)
      if (!resolution.isPlayable || resolution.url == null) {
        debugPrint('[AudioProvider] Initial resolution failed for "${track.title}". Retrying once with forceRefresh: true...');
        _musicService.invalidateCache(track.id);
        resolution = await PlaybackResolver.resolveAudioSource(
          track: track,
          musicService: _musicService,
          forceRefresh: true,
        );
        if (!_transitionController.isCurrentRequest(requestId)) return;
      }

      if (!resolution.isPlayable || resolution.url == null) {
        final isPodcast = track.durationSeconds > 1200 ||
            track.title.toLowerCase().contains('podcast') ||
            track.title.toLowerCase().contains('suspense') ||
            track.title.toLowerCase().contains('episode');
        final msg = isPodcast ? 'Audio not available for this episode' : 'Audio stream currently unavailable';
        _playbackErrorMessage = msg;
        playbackErrorNotifier.value = msg;
        debugPrint('[AudioProvider] Playback failure for "${track.title}" (ID: ${track.id}) - Requested URL: "${track.audioStreamUrl}" - Player/Resolver Error: "${resolution.failureReason}"');
        _isBuffering = false;
        _bufferingWatchdogTimer?.cancel();
        notifyListeners();

        // Clear error message after 6 seconds so user has time to tap Retry
        Timer(const Duration(seconds: 6), () {
          if (_playbackErrorMessage == msg) {
            _playbackErrorMessage = null;
            playbackErrorNotifier.value = null;
            notifyListeners();
          }
        });

        // Gracefully advance to next track without entering an infinite skip loop
        if (_transitionController.recordFailureAndShouldAdvance(queueLength: _playlistQueue.length)) {
          Future.delayed(const Duration(milliseconds: 600), () {
            if (_transitionController.isCurrentRequest(requestId)) {
              playNext();
            }
          });
        }
        return;
      }

      resolvedUrl = resolution.url!;

      // 2. Play via AudioHandler with automated fallback recovery (Requirement A2.3 & A2.4)
      try {
        await _audioHandler.playTrackUrl(track.toMediaItem(), resolvedUrl);
        _consecutivePlaybackFailures = 0;
      } catch (playErr) {
        if (!_transitionController.isCurrentRequest(requestId)) return;
        debugPrint('[AudioProvider] Primary playback failed: $playErr. Attempting direct fallback...');
        _musicService.invalidateCache(track.id);
        final fbResolution = await PlaybackResolver.resolveAudioSource(
          track: track,
          musicService: _musicService,
          forceRefresh: true,
        );
        if (!_transitionController.isCurrentRequest(requestId)) return;
        if (fbResolution.isPlayable && fbResolution.url != null) {
          resolvedUrl = fbResolution.url!;
          await _audioHandler.playTrackUrl(track.toMediaItem(), resolvedUrl);
          _consecutivePlaybackFailures = 0;
        } else {
          rethrow;
        }
      }

      if (!_transitionController.isCurrentRequest(requestId)) return;
      _transitionController.recordSuccess();

      // Seek to resume position for long narrative audio / podcast safely
      if (resumeSeconds > 15) {
        Future.delayed(const Duration(milliseconds: 350), () {
          if (_transitionController.isCurrentRequest(requestId)) {
            _audioHandler.seek(Duration(seconds: resumeSeconds)).catchError((_) {});
          }
        });
      }

      // 3. Network protocol check (robust for Windows & Unix)
      // Note: We do NOT auto-download the active stream concurrently over HTTP to prevent
      // network bandwidth contention and YouTube CDN 403 / connection drop at 0:20-0:25.
      // Offline caching is initiated on user action or prefetch when idle.
      _backgroundCacheTimer?.cancel();
    } catch (e) {
      if (!_transitionController.isCurrentRequest(requestId)) return;
      debugPrint('==================== [PLAYBACK DIAGNOSTIC] ====================');
      debugPrint('Track ID: ${track.id}');
      debugPrint('Track Title: "${track.title}" by ${track.artist}');
      debugPrint('Source Type: ${track.audioStreamUrl != null ? "Direct Enclosure" : "Streaming Resolver"}');
      debugPrint('Resolved Stream URL: $resolvedUrl');
      debugPrint('Exact Error: $e');
      debugPrint('===============================================================');

      _isBuffering = false;
      _bufferingWatchdogTimer?.cancel();
      const msg = 'Skipped a track that is unavailable';
      _playbackErrorMessage = msg;
      notifyListeners();

      // Clear error message within 2 seconds (Issue 2)
      Timer(const Duration(seconds: 2), () {
        if (_playbackErrorMessage == msg) {
          _playbackErrorMessage = null;
          notifyListeners();
        }
      });

      // If a track in queue fails to load, gracefully advance to next track up to maxConsecutiveFailures
      if (_transitionController.recordFailureAndShouldAdvance(queueLength: _playlistQueue.length)) {
        Future.delayed(const Duration(milliseconds: 600), () {
          if (_transitionController.isCurrentRequest(requestId)) {
            playNext();
          }
        });
      }
    } finally {
      if (_transitionController.isCurrentRequest(requestId)) {
        _isBuffering = false;
        _bufferingWatchdogTimer?.cancel();
        notifyListeners();
      }
    }
  }

  Future<void> play() async {
    final pState = _audioHandler.player.processingState;
    if (pState == ProcessingState.completed) {
      await seekImmediate(Duration.zero);
    } else if (pState == ProcessingState.idle && _currentTrack != null) {
      await playTrack(_currentTrack!);
      return;
    }
    await _audioHandler.play();
  }

  Future<void> pause() async {
    await _audioHandler.pause();
  }

  Future<void> togglePlayPause() async {
    if (_isPlaying) {
      await pause();
    } else {
      await play();
    }
  }

  Future<void> seekImmediate(Duration targetPosition) async {
    _seekDebounceTimer?.cancel();
    _position = targetPosition;
    notifyListeners();
    await _audioHandler.seek(targetPosition);
  }

  void seekTo(Duration targetPosition) {
    _position = targetPosition;
    notifyListeners();

    _seekDebounceTimer?.cancel();
    _seekDebounceTimer = Timer(const Duration(milliseconds: 150), () {
      _audioHandler.seek(targetPosition);
    });
  }

  Future<void> playNext() async {
    if (_currentTrack != null && _position.inSeconds > 0 && _position.inSeconds < 15) {
      TasteEngine.recordSkipSignal(_currentTrack!, _position);
    }
    final nextIdx = _getNextIndex();
    if (nextIdx != null && nextIdx < _playlistQueue.length) {
      _currentIndex = nextIdx;
      await playTrack(_playlistQueue[nextIdx]);
    } else if (_autoplayEnabled && _currentTrack != null) {
      YoutubeTrack? candidate;
      try {
        candidate = await _relatedEngine.findNextRelatedTrack(_currentTrack!).timeout(
          const Duration(seconds: 6),
          onTimeout: () => null,
        );
      } catch (_) {}
      candidate ??= _findFallbackAutoplayTrack();
      if (candidate != null) {
        _playlistQueue.add(candidate);
        _currentIndex = _playlistQueue.length - 1;
        await playTrack(candidate);
      }
    } else if (_playlistQueue.isNotEmpty) {
      _currentIndex = 0;
      await playTrack(_playlistQueue[0]);
    }
  }

  Future<void> playPrevious() async {
    // If more than 3 seconds into track, restart current track
    if (_position.inSeconds > 3) {
      seekTo(Duration.zero);
      await _audioHandler.play();
      return;
    }

    final prevIdx = _getPreviousIndex();
    if (prevIdx != null && prevIdx >= 0 && prevIdx < _playlistQueue.length) {
      _currentIndex = prevIdx;
      await playTrack(_playlistQueue[prevIdx]);
    } else if (_playlistQueue.isNotEmpty) {
      seekTo(Duration.zero);
    }
  }

  void toggleShuffle() {
    _isShuffle = !_isShuffle;
    if (_isShuffle && _playlistQueue.isNotEmpty) {
      _originalQueue = List.from(_playlistQueue);
      final current = _currentTrack;
      if (current != null) {
        final remaining = _playlistQueue.where((t) => t.id != current.id).toList()..shuffle();
        _playlistQueue = [current, ...remaining];
        _currentIndex = 0;
      } else {
        _playlistQueue.shuffle();
      }
    } else if (!_isShuffle && _originalQueue.isNotEmpty) {
      _playlistQueue = List.from(_originalQueue);
      _originalQueue = [];
      if (_currentTrack != null) {
        final idx = _playlistQueue.indexWhere((t) => t.id == _currentTrack!.id);
        _currentIndex = idx != -1 ? idx : 0;
      }
    }
    notifyListeners();
  }

  void toggleRepeatMode() {
    if (_repeatMode == RepeatMode.off) {
      _repeatMode = RepeatMode.all;
    } else if (_repeatMode == RepeatMode.all) {
      _repeatMode = RepeatMode.one;
    } else {
      _repeatMode = RepeatMode.off;
    }
    notifyListeners();
  }

  void toggleRepeat() => toggleRepeatMode();

  /// Persistent Favorite toggle
  Future<bool> toggleFavorite(YoutubeTrack track) async {
    final result = await TrackMetadataStore.toggleFavorite(track);
    _favoriteIds = await TrackMetadataStore.getFavoriteIds();
    if (result) {
      TasteEngine.recordPlaySignal(track.artist).catchError((_) {});
    }
    notifyListeners();
    SupabaseService.syncToggleLikedSong(track, result).catchError((_) {});
    return result;
  }

  /// Playlist management
  Future<void> createPlaylist(String name) async {
    await TrackMetadataStore.createPlaylist(name);
    _userPlaylists = await TrackMetadataStore.getUserPlaylists();
    notifyListeners();
    SupabaseService.syncCreatePlaylist(name).catchError((_) {});
  }

  Future<void> addTrackToPlaylist(String playlistName, YoutubeTrack track) async {
    await TrackMetadataStore.addTrackToPlaylist(playlistName, track);
    _userPlaylists = await TrackMetadataStore.getUserPlaylists();
    notifyListeners();
    SupabaseService.syncAddSongToPlaylist(playlistName, track).catchError((_) {});
  }

  Future<void> removeTrackFromPlaylist(String playlistName, String trackId) async {
    await TrackMetadataStore.removeTrackFromPlaylist(playlistName, trackId);
    _userPlaylists = await TrackMetadataStore.getUserPlaylists();
    notifyListeners();
    SupabaseService.syncRemoveSongFromPlaylist(playlistName, trackId).catchError((_) {});
  }

  Future<void> deletePlaylist(String playlistName) async {
    await TrackMetadataStore.deletePlaylist(playlistName);
    _userPlaylists = await TrackMetadataStore.getUserPlaylists();
    notifyListeners();
    SupabaseService.syncDeletePlaylist(playlistName).catchError((_) {});
  }

  Future<void> reloadUserLibrary() async {
    await _loadUserLibrary();
  }

  Future<List<YoutubeTrack>> getPlaylistTracks(String playlistName) async {
    final list = await TrackMetadataStore.getPlaylistTracks(playlistName);
    return list;
  }

  /// Downloads a track for offline storage with progress tracking & metadata preservation
  Future<void> downloadTrackForOffline(YoutubeTrack track) async {
    if (await AudioCacheService.isTrackCached(track.id)) return;

    final streamUrl = (track.audioStreamUrl != null && track.audioStreamUrl!.isNotEmpty)
        ? track.audioStreamUrl
        : await _musicService.getAudioStreamUrl(track.id);
    if (streamUrl == null) return;

    _downloadProgress[track.id] = 0.0;
    notifyListeners();

    await _currentDownloadSubscription?.cancel();
    _currentDownloadSubscription = AudioCacheService.downloadAndCacheTrack(
      track.id,
      streamUrl,
      trackMetadata: track,
      isUserDownload: true,
    ).listen(
      (progress) {
        _downloadProgress[track.id] = progress;
        notifyListeners();
      },
      onDone: () {
        _downloadProgress.remove(track.id);
        notifyListeners();
      },
      onError: (_) {
        _downloadProgress.remove(track.id);
        notifyListeners();
      },
    );
  }

  @override
  void dispose() {
    for (final sub in _subscriptions) {
      sub.cancel();
    }
    _subscriptions.clear();
    _bufferingWatchdogTimer?.cancel();
    _sleepTimer?.cancel();
    _seekDebounceTimer?.cancel();
    _backgroundCacheTimer?.cancel();
    _bufferingWatchdogTimer?.cancel();
    _sleepTimer?.cancel();
    _currentDownloadSubscription?.cancel();
    playbackErrorNotifier.dispose();
    _musicService.dispose();
    super.dispose();
  }
}
