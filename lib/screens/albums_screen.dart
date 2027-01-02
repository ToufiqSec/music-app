import 'dart:async';
import 'dart:ui';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';
import 'package:skeletonizer/skeletonizer.dart';
import '../providers/audio_provider.dart';
import '../features/music/models/music_models.dart';
import '../core/crypto/des_ecb.dart';
import '../core/network/app_http_client.dart';
import '../core/services/curated_tracks.dart';
import '../core/services/artwork_resolver.dart';
import '../core/services/albums_cache_store.dart';
import '../core/utils/app_logger.dart';
import '../widgets/app_profile_avatar.dart';
import '../widgets/swarva_skeleton.dart';
import '../widgets/pressable_card.dart';
import '../theme/app_colors.dart';
import '../theme/app_radii.dart';
import '../theme/app_spacing.dart';
import '../theme/app_text_styles.dart';

class AlbumData {
  final String id;
  final String title;
  final String artist;
  final String coverUrl;
  final int trackCount;
  final String? year;
  final String? language;
  final String? subtitle;
  final List<YoutubeTrack> tracks;

  const AlbumData({
    required this.id,
    required this.title,
    required this.artist,
    required this.coverUrl,
    required this.trackCount,
    this.year,
    this.language,
    this.subtitle,
    required this.tracks,
  });

  bool get isPersonalPlaylist => id.startsWith('user_pl_');

  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'title': title,
      'artist': artist,
      'coverUrl': coverUrl,
      'trackCount': trackCount,
      'year': year,
      'language': language,
      'subtitle': subtitle,
      'tracks': tracks.map((t) => t.toJson()).toList(),
    };
  }

  factory AlbumData.fromJson(Map<String, dynamic> json) {
    final rawTracks = json['tracks'];
    return AlbumData(
      id: json['id']?.toString() ?? '',
      title: json['title']?.toString() ?? 'Album',
      artist: json['artist']?.toString() ?? 'Various Artists',
      coverUrl: json['coverUrl']?.toString() ?? '',
      trackCount: (json['trackCount'] as num?)?.toInt() ?? 0,
      year: json['year']?.toString(),
      language: json['language']?.toString(),
      subtitle: json['subtitle']?.toString(),
      tracks: rawTracks is List
          ? rawTracks
              .whereType<Map>()
              .map((t) => YoutubeTrack.fromJson(Map<String, dynamic>.from(t)))
              .toList()
          : const [],
    );
  }

  String get metaSummary {
    final parts = <String>[];
    if (year != null && year!.trim().isNotEmpty) {
      parts.add(year!.trim());
    }
    if (language != null && language!.trim().isNotEmpty) {
      final lang = language!.trim();
      parts.add(lang[0].toUpperCase() + lang.substring(1).toLowerCase());
    }
    if (trackCount > 0) {
      parts.add('$trackCount ${trackCount == 1 ? 'track' : 'tracks'}');
    }
    return parts.join(' • ');
  }
}

class _CategoryFilter {
  final String label;
  final IconData icon;
  final String query;

  const _CategoryFilter({
    required this.label,
    required this.icon,
    required this.query,
  });
}

enum _AlbumSortMode { featured, titleAZ, artistAZ }

class AlbumsScreen extends StatefulWidget {
  const AlbumsScreen({super.key});

  @override
  State<AlbumsScreen> createState() => _AlbumsScreenState();
}

class _AlbumsScreenState extends State<AlbumsScreen>
    with AutomaticKeepAliveClientMixin {
  @override
  bool get wantKeepAlive => true;

  final TextEditingController _searchController = TextEditingController();

  String _filterQuery = '';
  List<AlbumData> _dynamicAlbums = [];
  final Map<String, List<AlbumData>> _categoryCache = {};
  final Map<String, List<YoutubeTrack>> _tracksCache = {};
  final Set<String> _refreshedCategoriesThisSession = {};
  int _albumFetchEpoch = 0;

  bool _isLoadingDynamicAlbums = false;
  String? _loadingQuickPlayAlbumId;
  bool _isGridView = true;
  _AlbumSortMode _sortMode = _AlbumSortMode.featured;
  Timer? _searchDebounce;
  int _selectedCategoryIndex = 0;

  static const List<_CategoryFilter> _categories = [
    _CategoryFilter(
      label: 'Trending',
      icon: Icons.local_fire_department_rounded,
      query: 'trending 2026',
    ),
    _CategoryFilter(
      label: 'Top Hits',
      icon: Icons.auto_awesome_rounded,
      query: 'top hits billboard 2026',
    ),
    _CategoryFilter(
      label: 'Romantic',
      icon: Icons.favorite_rounded,
      query: 'romantic love hits 2026',
    ),
    _CategoryFilter(
      label: 'Energy',
      icon: Icons.bolt_rounded,
      query: 'punjabi workout party',
    ),
    _CategoryFilter(
      label: 'Lo-Fi',
      icon: Icons.nightlight_round,
      query: 'chill lofi acoustic beats',
    ),
    _CategoryFilter(
      label: 'Classics',
      icon: Icons.radio_rounded,
      query: 'retro evergreen bollywood',
    ),
    _CategoryFilter(
      label: 'My Records',
      icon: Icons.library_music_rounded,
      query: '__playlists__',
    ),
  ];

  @override
  void initState() {
    super.initState();
    _hydrateAndRefreshInitialCategory();
  }

  Future<void> _hydrateAndRefreshInitialCategory() async {
    await AlbumsCacheStore.init();
    final initialQuery = _categories[0].query;
    final initialKey = initialQuery.toLowerCase();
    final cachedEntry = AlbumsCacheStore.getCachedAlbums(initialKey);
    if (cachedEntry != null && cachedEntry.albumsJson.isNotEmpty) {
      final cachedAlbums = cachedEntry.albumsJson
          .map(AlbumData.fromJson)
          .where((a) => a.id.isNotEmpty)
          .toList();
      if (cachedAlbums.isNotEmpty) {
        _categoryCache[initialKey] = cachedAlbums;
        if (mounted && _selectedCategoryIndex == 0 && _filterQuery.isEmpty) {
          setState(() {
            _dynamicAlbums = cachedAlbums;
            _isLoadingDynamicAlbums = false;
          });
        }
      }
    }
    await _fetchDynamicAlbums(initialQuery);
  }

  @override
  void dispose() {
    _searchController.dispose();
    _searchDebounce?.cancel();
    super.dispose();
  }

  String _upgradeArtworkUrl(String? raw) {
    if (raw == null || raw.trim().isEmpty) return '';
    return raw
        .trim()
        .replaceAll('50x50', '500x500')
        .replaceAll('150x150', '500x500');
  }

  /// Fetches albums from JioSaavn with Hive-backed cache and silent background refresh.
  Future<void> _fetchDynamicAlbums(String query, {bool forceRefresh = false}) async {
    if (query == '__playlists__') {
      _albumFetchEpoch++;
      if (mounted) {
        setState(() {
          _dynamicAlbums = [];
          _isLoadingDynamicAlbums = false;
        });
      }
      return;
    }

    final cleanQuery = query.trim().isNotEmpty ? query.trim() : 'trending 2026';
    final cacheKey = cleanQuery.toLowerCase();

    await AlbumsCacheStore.init();

    // Check in-memory cache first, then Hive persistent cache.
    List<AlbumData>? cachedAlbums = _categoryCache[cacheKey];
    bool isExpired = true;
    final hiveEntry = AlbumsCacheStore.getCachedAlbums(cacheKey);
    if (hiveEntry != null) {
      isExpired = hiveEntry.isExpired;
      if (cachedAlbums == null || cachedAlbums.isEmpty) {
        final hydrated = hiveEntry.albumsJson
            .map(AlbumData.fromJson)
            .where((a) => a.id.isNotEmpty)
            .toList();
        if (hydrated.isNotEmpty) {
          cachedAlbums = hydrated;
          _categoryCache[cacheKey] = hydrated;
        }
      }
    }

    final hasCached = cachedAlbums != null && cachedAlbums.isNotEmpty;
    if (hasCached) {
      if (mounted) {
        setState(() {
          _dynamicAlbums = cachedAlbums!;
          _isLoadingDynamicAlbums = false;
        });
      }
      if (!forceRefresh &&
          _refreshedCategoriesThisSession.contains(cacheKey) &&
          !isExpired) {
        return; // Already refreshed this session and still fresh.
      }
    } else if (mounted) {
      setState(() => _isLoadingDynamicAlbums = true);
    }

    final epoch = ++_albumFetchEpoch;

    final uri = Uri.parse(
      'https://www.jiosaavn.com/api.php?__call=search.getAlbumResults&_format=json&cc=in&n=24&p=1&q=${Uri.encodeComponent(cleanQuery)}',
    );
    final result = await AppHttpClient.instance.getJson(
      uri,
      timeout: const Duration(seconds: 7),
    );

    result.fold(
      onSuccess: (data) {
        final results = (data is Map ? data['results'] : null) as List<dynamic>? ?? [];
        final fetched = <AlbumData>[];
        final seenIds = <String>{};

        for (final item in results) {
          final rawId = item['albumid']?.toString() ?? '';
          if (rawId.isEmpty || !seenIds.add(rawId)) continue;

          final title = _unescapeHtml(
            item['title']?.toString() ?? item['text']?.toString() ?? 'Album',
          );
          final artist = _unescapeHtml(
            item['primary_artists']?.toString() ??
                item['music']?.toString() ??
                item['more_info']?['music']?.toString() ??
                'Various Artists',
          );
          final image = _upgradeArtworkUrl(item['image']?.toString());
          final year = item['year']?.toString();
          final language = item['language']?.toString();
          final subtitle = item['subtitle']?.toString();

          fetched.add(
            AlbumData(
              id: 'saavn_album_$rawId',
              title: title,
              artist: artist.isNotEmpty ? artist : 'Various Artists',
              coverUrl: image,
              trackCount: 0, // Loaded on tap & cached
              year: year,
              language: language,
              subtitle: subtitle != null ? _unescapeHtml(subtitle) : null,
              tracks: const [],
            ),
          );
        }

        if (fetched.isNotEmpty) {
          _categoryCache[cacheKey] = fetched;
          _refreshedCategoriesThisSession.add(cacheKey);
          unawaited(
            AlbumsCacheStore.saveAlbums(
              cacheKey,
              fetched.map((a) => a.toJson()).toList(),
            ),
          );
        }

        if (mounted && epoch == _albumFetchEpoch) {
          setState(() {
            if (fetched.isNotEmpty || !hasCached) {
              _dynamicAlbums = fetched;
            }
            _isLoadingDynamicAlbums = false;
          });
        }
      },
      onFailure: (error) {
        AppLogger.warn('AlbumsScreen', 'Failed to fetch dynamic albums', error);
        if (mounted && epoch == _albumFetchEpoch) {
          setState(() => _isLoadingDynamicAlbums = false);
        }
      },
    );
  }

  Future<void> _onRefresh() async {
    HapticFeedback.lightImpact();
    final activeQuery = _filterQuery.trim().length >= 2
        ? _filterQuery.trim()
        : _categories[_selectedCategoryIndex].query;
    await _fetchDynamicAlbums(activeQuery, forceRefresh: true);
  }

  void _onCategorySelected(int index) {
    if (_selectedCategoryIndex == index) return;
    HapticFeedback.lightImpact();
    setState(() {
      _selectedCategoryIndex = index;
      _filterQuery = '';
      _searchController.clear();
    });
    _fetchDynamicAlbums(_categories[index].query);
  }

  void _onSearchChanged(String val) {
    final trimmed = val.trim();
    setState(() => _filterQuery = trimmed);
    _searchDebounce?.cancel();
    if (trimmed.length >= 2) {
      _searchDebounce = Timer(const Duration(milliseconds: 500), () {
        _fetchDynamicAlbums(trimmed);
      });
    } else if (trimmed.isEmpty) {
      _fetchDynamicAlbums(_categories[_selectedCategoryIndex].query);
    }
  }

  void _onSearchSubmitted(String val) {
    _searchDebounce?.cancel();
    final trimmed = val.trim();
    if (trimmed.isEmpty) {
      _fetchDynamicAlbums(_categories[_selectedCategoryIndex].query);
      return;
    }
    FocusScope.of(context).unfocus();
    setState(() => _filterQuery = trimmed);
    _fetchDynamicAlbums(trimmed, forceRefresh: true);
  }

  void _clearSearch() {
    HapticFeedback.lightImpact();
    _searchDebounce?.cancel();
    _searchController.clear();
    _onSearchChanged('');
  }

  void _cycleSortMode() {
    HapticFeedback.selectionClick();
    setState(() {
      const values = _AlbumSortMode.values;
      _sortMode = values[(_sortMode.index + 1) % values.length];
    });
  }

  String get _sortLabel {
    switch (_sortMode) {
      case _AlbumSortMode.featured:
        return 'Featured';
      case _AlbumSortMode.titleAZ:
        return 'Title A–Z';
      case _AlbumSortMode.artistAZ:
        return 'Artist A–Z';
    }
  }

  String _unescapeHtml(String text) {
    return text
        .replaceAll('&quot;', '"')
        .replaceAll('&amp;', '&')
        .replaceAll('&#039;', "'")
        .replaceAll('&apos;', "'")
        .replaceAll('&lt;', '<')
        .replaceAll('&gt;', '>');
  }

  String _formatTotalDuration(List<YoutubeTrack> tracks) {
    final totalSeconds = tracks.fold<int>(
      0,
      (sum, t) => sum + (t.durationSeconds > 0 ? t.durationSeconds : 0),
    );
    if (totalSeconds <= 0) return '';
    final hours = totalSeconds ~/ 3600;
    final minutes = (totalSeconds % 3600) ~/ 60;
    if (hours > 0) {
      return '${hours}h ${minutes}m';
    }
    return '$minutes min';
  }

  List<AlbumData> _getPersonalPlaylists(AudioProvider audio) {
    final playlists = <AlbumData>[];
    for (final entry in audio.userPlaylists.entries) {
      playlists.add(
        AlbumData(
          id: 'user_pl_${entry.key}',
          title: entry.key,
          artist: 'Personal Playlist',
          coverUrl: '',
          trackCount: entry.value.length,
          tracks: const [],
        ),
      );
    }
    return playlists;
  }

  List<AlbumData> _getCatalogAlbums(AudioProvider audio) {
    final isMyRecords =
        _categories[_selectedCategoryIndex].query == '__playlists__';

    List<AlbumData> source;
    if (isMyRecords) {
      final personal = _getPersonalPlaylists(audio);
      source = personal.isNotEmpty ? personal : _getCuratedFallbackAlbums();
    } else if (_dynamicAlbums.isNotEmpty) {
      source = List<AlbumData>.from(_dynamicAlbums);
    } else {
      source = _getCuratedFallbackAlbums();
    }

    if (_filterQuery.isNotEmpty) {
      final q = _filterQuery.toLowerCase();
      final filtered = source
          .where((a) =>
              a.title.toLowerCase().contains(q) ||
              a.artist.toLowerCase().contains(q))
          .toList();
      // If API returned albums matching the query (even by track/subtitle), keep them
      source = filtered.isNotEmpty
          ? filtered
          : (_dynamicAlbums.isNotEmpty && !isMyRecords
              ? List<AlbumData>.from(_dynamicAlbums)
              : filtered);
    }

    if (_sortMode == _AlbumSortMode.titleAZ) {
      source.sort((a, b) => a.title.toLowerCase().compareTo(b.title.toLowerCase()));
    } else if (_sortMode == _AlbumSortMode.artistAZ) {
      source.sort((a, b) => a.artist.toLowerCase().compareTo(b.artist.toLowerCase()));
    }

    return source;
  }

  /// High-quality 1:1 album artwork fallback catalog using existing curated tracks
  List<AlbumData> _getCuratedFallbackAlbums() {
    return [
      AlbumData(
        id: 'curated_popular_albums',
        title: 'Iconic Bollywood Soundtracks',
        artist: 'A.R. Rahman, Arijit Singh, Pritam',
        coverUrl:
            'https://c.saavncdn.com/430/Aashiqui-2-Hindi-2013-500x500.jpg',
        trackCount: CuratedTracks.popularAlbumsTracks.length,
        year: '2026',
        language: 'Hindi',
        tracks: CuratedTracks.popularAlbumsTracks,
      ),
      AlbumData(
        id: 'curated_rockstar_era',
        title: 'Timeless Soul & Anthems',
        artist: 'A.R. Rahman, Mohit Chauhan',
        coverUrl:
            'https://c.saavncdn.com/408/Rockstar-Hindi-2011-20221212023139-500x500.jpg',
        trackCount: CuratedTracks.arRahmanTracks.length,
        year: '2011',
        language: 'Hindi',
        tracks: CuratedTracks.arRahmanTracks,
      ),
      AlbumData(
        id: 'curated_featuring_likes',
        title: 'Heartbreak & Cinema Classics',
        artist: 'Arijit Singh, Alka Yagnik, Pritam',
        coverUrl:
            'https://c.saavncdn.com/608/Ae-Dil-Hai-Mushkil-Deluxe-Edition-Hindi-2016-500x500.jpg',
        trackCount: CuratedTracks.featuringSongsTracks.length,
        year: '2016',
        language: 'Hindi',
        tracks: CuratedTracks.featuringSongsTracks,
      ),
      AlbumData(
        id: 'curated_trending',
        title: 'Today\'s Biggest Hits',
        artist: 'Global & India Top Charts',
        coverUrl:
            'https://c.saavncdn.com/871/Brahmastra-Original-Motion-Picture-Soundtrack-Hindi-2022-20221006155213-500x500.jpg',
        trackCount: CuratedTracks.trendingTracks.length,
        year: '2026',
        language: 'Multi',
        tracks: CuratedTracks.trendingTracks,
      ),
      AlbumData(
        id: 'curated_workout',
        title: 'High Energy Cardio & Bass',
        artist: 'Workout Motivation',
        coverUrl:
            'https://c.saavncdn.com/973/Brown-Munde-English-2020-20260520131422-500x500.jpg',
        trackCount: CuratedTracks.workoutTracks.length,
        year: '2026',
        language: 'Punjabi',
        tracks: CuratedTracks.workoutTracks,
      ),
      AlbumData(
        id: 'curated_midnight',
        title: 'Midnight Melancholy',
        artist: 'Late Night Sessions',
        coverUrl:
            'https://c.saavncdn.com/870/Dil-Bechara-Hindi-2020-20200709070438-500x500.jpg',
        trackCount: CuratedTracks.lateNightTracks.length,
        year: '2026',
        language: 'Hindi',
        tracks: CuratedTracks.lateNightTracks,
      ),
    ];
  }

  Future<List<YoutubeTrack>> _loadAlbumTracks(
      AlbumData album, AudioProvider audio) async {
    if (!album.isPersonalPlaylist) {
      if (_tracksCache.containsKey(album.id)) {
        return _tracksCache[album.id]!;
      }
      await AlbumsCacheStore.init();
      final cachedTracks = AlbumsCacheStore.getCachedTracks(album.id);
      if (cachedTracks != null && cachedTracks.tracks.isNotEmpty) {
        _tracksCache[album.id] = cachedTracks.tracks;
        return cachedTracks.tracks;
      }
    }

    List<YoutubeTrack> tracks = List.from(album.tracks);

    if (tracks.isEmpty && album.id.startsWith('saavn_album_')) {
      final rawAlbumId = album.id.replaceFirst('saavn_album_', '');
      final uri = Uri.parse(
        'https://www.jiosaavn.com/api.php?__call=content.getAlbumDetails&_format=json&cc=in&albumid=$rawAlbumId',
      );
      final result = await AppHttpClient.instance.getJson(
        uri,
        timeout: const Duration(seconds: 7),
      );

      result.fold(
        onSuccess: (data) {
          final songs = (data is Map ? data['songs'] : null) as List<dynamic>? ?? [];

          for (final s in songs) {
            final encryptedUrl = s['encrypted_media_url'] as String? ?? '';
            final has320 = s['320kbps'] == 'true' || s['320kbps'] == true;
            String? streamUrl;
            if (encryptedUrl.isNotEmpty) {
              streamUrl = DesEcbDecryptor.decryptMediaUrl(
                encryptedUrl,
                is320Available: has320,
              );
            }

            final trackId = s['id']?.toString() ??
                DateTime.now().microsecondsSinceEpoch.toString();
            final title = _unescapeHtml(s['song']?.toString() ??
                s['title']?.toString() ??
                'Unknown Song');
            final artist = _unescapeHtml(s['primary_artists']?.toString() ??
                s['singers']?.toString() ??
                album.artist);
            final duration = int.tryParse(s['duration']?.toString() ?? '0') ?? 0;
            final image = _upgradeArtworkUrl(s['image']?.toString());

            tracks.add(
              YoutubeTrack(
                id: trackId,
                title: title,
                artist: artist,
                album: album.title,
                durationSeconds: duration,
                thumbnailUrl: image.isNotEmpty ? image : album.coverUrl,
                audioStreamUrl: streamUrl,
              ),
            );
          }

          if (tracks.isNotEmpty) {
            _tracksCache[album.id] = tracks;
            unawaited(AlbumsCacheStore.saveTracks(album.id, tracks));
          }
        },
        onFailure: (error) {
          AppLogger.warn('AlbumsScreen', 'Failed to load album tracks', error);
        },
      );
    } else if (tracks.isEmpty && album.isPersonalPlaylist) {
      tracks = await audio.getPlaylistTracks(album.title);
    }

    return tracks;
  }

  void _showToast(String message, {IconData icon = Icons.graphic_eq_rounded}) {
    if (!mounted) return;
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          content: Row(
            children: [
              Icon(icon, color: AppColors.primarySoft, size: 18),
              const SizedBox(width: 10),
              Expanded(
                child: Text(
                  message,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    color: Colors.white,
                    fontSize: 13,
                    fontWeight: FontWeight.w500,
                  ),
                ),
              ),
            ],
          ),
          duration: const Duration(seconds: 2),
          backgroundColor: AppColors.swarvaBlack,
          behavior: SnackBarBehavior.floating,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(14),
          ),
        ),
      );
  }

  Future<void> _quickPlayAlbum(AlbumData album, AudioProvider audio) async {
    if (_loadingQuickPlayAlbumId == album.id) return;
    HapticFeedback.mediumImpact();
    setState(() => _loadingQuickPlayAlbumId = album.id);
    try {
      final tracks = await _loadAlbumTracks(album, audio);
      if (!mounted) return;
      if (tracks.isNotEmpty) {
        audio.playTrack(tracks.first, tracks);
        _showToast('Playing ${album.title}');
      } else {
        _showToast(
          'No playable tracks found for this album.',
          icon: Icons.music_off_rounded,
        );
      }
    } finally {
      if (mounted) {
        setState(() => _loadingQuickPlayAlbumId = null);
      }
    }
  }

  bool _isAlbumCurrentlyActive(AlbumData album, AudioProvider audio) {
    final current = audio.currentTrack;
    if (current == null) return false;
    if (current.album != null &&
        current.album!.isNotEmpty &&
        current.album!.toLowerCase() == album.title.toLowerCase()) {
      return true;
    }
    final cached = _tracksCache[album.id];
    if (cached != null && cached.any((t) => t.id == current.id)) {
      return true;
    }
    return album.tracks.any((t) => t.id == current.id);
  }

  void _openAlbumDetails(AlbumData album, AudioProvider audio) {
    HapticFeedback.lightImpact();
    // Cache future once before opening sheet so rebuilds never re-fetch
    final tracksFuture = _loadAlbumTracks(album, audio);

    showModalBottomSheet(
      context: context,
      backgroundColor: Colors.transparent,
      isScrollControlled: true,
      builder: (ctx) {
        return Consumer<AudioProvider>(
          builder: (context, liveAudio, _) {
            return FutureBuilder<List<YoutubeTrack>>(
              future: tracksFuture,
              builder: (context, snapshot) {
                final isLoading =
                    snapshot.connectionState == ConnectionState.waiting;
                final tracks = snapshot.data ?? album.tracks;
                final effectiveCover = album.coverUrl.trim().isNotEmpty
                    ? album.coverUrl
                    : (tracks.isNotEmpty ? tracks.first.thumbnailUrl : '');
                final totalDuration = _formatTotalDuration(tracks);

                final metaItems = <String>[
                  if (album.year != null && album.year!.trim().isNotEmpty)
                    album.year!.trim(),
                  if (album.language != null &&
                      album.language!.trim().isNotEmpty)
                    album.language!.trim()[0].toUpperCase() +
                        album.language!.trim().substring(1).toLowerCase(),
                  if (!isLoading)
                    '${tracks.length} ${tracks.length == 1 ? 'track' : 'tracks'}',
                  if (!isLoading && totalDuration.isNotEmpty) totalDuration,
                ];

                return DraggableScrollableSheet(
                  expand: false,
                  initialChildSize: 0.86,
                  minChildSize: 0.54,
                  maxChildSize: 0.96,
                  builder: (_, scrollController) {
                    return Container(
                      clipBehavior: Clip.antiAlias,
                      decoration: BoxDecoration(
                        color: AppColors.bgBase,
                        borderRadius: const BorderRadius.vertical(
                            top: Radius.circular(28)),
                        border: Border.all(
                          color: Colors.white.withValues(alpha: 0.1),
                          width: 1,
                        ),
                        boxShadow: [
                          BoxShadow(
                            color: Colors.black.withValues(alpha: 0.65),
                            blurRadius: 36,
                            offset: const Offset(0, -8),
                          ),
                        ],
                      ),
                      child: Stack(
                        children: [
                          // Ambient blurred artwork backdrop
                          if (effectiveCover.isNotEmpty)
                            Positioned(
                              top: 0,
                              left: 0,
                              right: 0,
                              height: 310,
                              child: Stack(
                                fit: StackFit.expand,
                                children: [
                                  AppArtworkImage(
                                    trackId: '${album.id}_bg',
                                    imageUrl: effectiveCover,
                                    title: album.title,
                                    artist: album.artist,
                                    fit: BoxFit.cover,
                                  ),
                                  BackdropFilter(
                                    filter: ImageFilter.blur(
                                        sigmaX: 42, sigmaY: 42),
                                    child: const SizedBox.expand(),
                                  ),
                                  Container(
                                    decoration: BoxDecoration(
                                      gradient: LinearGradient(
                                        begin: Alignment.topCenter,
                                        end: Alignment.bottomCenter,
                                        colors: [
                                          AppColors.bgBase
                                              .withValues(alpha: 0.4),
                                          AppColors.bgBase
                                              .withValues(alpha: 0.86),
                                          AppColors.bgBase,
                                        ],
                                        stops: const [0.0, 0.72, 1.0],
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                            ),

                          Column(
                            children: [
                              const SizedBox(height: 10),
                              Container(
                                width: 40,
                                height: 4,
                                decoration: BoxDecoration(
                                  color: Colors.white.withValues(alpha: 0.28),
                                  borderRadius: BorderRadius.circular(2),
                                ),
                              ),
                              const SizedBox(height: 18),

                              // Editorial Album Header
                              Padding(
                                padding:
                                    const EdgeInsets.symmetric(horizontal: 20),
                                child: Row(
                                  crossAxisAlignment: CrossAxisAlignment.center,
                                  children: [
                                    SizedBox(
                                      width: 134,
                                      height: 114,
                                      child: Stack(
                                        alignment: Alignment.centerLeft,
                                        clipBehavior: Clip.none,
                                        children: [
                                          Positioned(
                                            right: 0,
                                            child: Container(
                                              width: 104,
                                              height: 104,
                                              decoration: BoxDecoration(
                                                shape: BoxShape.circle,
                                                gradient: const RadialGradient(
                                                  colors: [
                                                    Color(0xFF282436),
                                                    Color(0xFF0E0D14),
                                                    Color(0xFF262234),
                                                    Color(0xFF09080E),
                                                  ],
                                                  stops: [0.0, 0.45, 0.76, 1.0],
                                                ),
                                                border: Border.all(
                                                  color: Colors.white
                                                      .withValues(alpha: 0.08),
                                                  width: 1,
                                                ),
                                                boxShadow: [
                                                  BoxShadow(
                                                    color: Colors.black
                                                        .withValues(
                                                            alpha: 0.55),
                                                    blurRadius: 12,
                                                    offset: const Offset(4, 3),
                                                  ),
                                                ],
                                              ),
                                              alignment: Alignment.center,
                                              child: Container(
                                                width: 28,
                                                height: 28,
                                                decoration: BoxDecoration(
                                                  shape: BoxShape.circle,
                                                  gradient:
                                                      const LinearGradient(
                                                    colors: [
                                                      AppColors.primary,
                                                      AppColors.pinkAccent,
                                                    ],
                                                  ),
                                                  border: Border.all(
                                                    color: Colors.black,
                                                    width: 2,
                                                  ),
                                                ),
                                              ),
                                            ),
                                          ),
                                          Container(
                                            width: 114,
                                            height: 114,
                                            decoration: BoxDecoration(
                                              borderRadius:
                                                  BorderRadius.circular(16),
                                              border: Border.all(
                                                color: Colors.white
                                                    .withValues(alpha: 0.16),
                                                width: 0.8,
                                              ),
                                              boxShadow: [
                                                BoxShadow(
                                                  color: Colors.black
                                                      .withValues(alpha: 0.55),
                                                  blurRadius: 20,
                                                  offset: const Offset(0, 8),
                                                ),
                                              ],
                                            ),
                                            child: ClipRRect(
                                              borderRadius:
                                                  BorderRadius.circular(15),
                                              child: AppArtworkImage(
                                                key: ValueKey(
                                                    'album_modal_${album.id}'),
                                                trackId: album.id,
                                                imageUrl: effectiveCover,
                                                title: album.title,
                                                artist: album.artist,
                                                width: 114,
                                                height: 114,
                                              ),
                                            ),
                                          ),
                                        ],
                                      ),
                                    ),
                                    const SizedBox(width: 16),
                                    Expanded(
                                      child: Column(
                                        crossAxisAlignment:
                                            CrossAxisAlignment.start,
                                        children: [
                                          Text(
                                            album.isPersonalPlaylist
                                                ? 'PERSONAL PLAYLIST'
                                                : 'ALBUM',
                                            style: AppTextStyles.meta.copyWith(
                                              color: AppColors.primarySoft,
                                              fontSize: 10,
                                              fontWeight: FontWeight.w700,
                                              letterSpacing: 1.4,
                                            ),
                                          ),
                                          const SizedBox(height: 6),
                                          Text(
                                            album.title,
                                            maxLines: 2,
                                            overflow: TextOverflow.ellipsis,
                                            style: AppTextStyles.h2.copyWith(
                                              fontSize: 19,
                                              height: 1.2,
                                              letterSpacing: -0.3,
                                            ),
                                          ),
                                          const SizedBox(height: 5),
                                          Text(
                                            album.artist,
                                            maxLines: 1,
                                            overflow: TextOverflow.ellipsis,
                                            style:
                                                AppTextStyles.subtitle.copyWith(
                                              color: Colors.white
                                                  .withValues(alpha: 0.78),
                                              fontSize: 13,
                                            ),
                                          ),
                                          const SizedBox(height: 6),
                                          Text(
                                            isLoading
                                                ? 'Loading tracklist...'
                                                : metaItems.join(' • '),
                                            maxLines: 1,
                                            overflow: TextOverflow.ellipsis,
                                            style:
                                                AppTextStyles.subtitle.copyWith(
                                              color: Colors.white
                                                  .withValues(alpha: 0.5),
                                              fontSize: 11.5,
                                            ),
                                          ),
                                        ],
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                              const SizedBox(height: 20),

                              // Spotify / YT Music Action Row: Play All, Shuffle, Queue
                              Padding(
                                padding:
                                    const EdgeInsets.symmetric(horizontal: 20),
                                child: Row(
                                  children: [
                                    Expanded(
                                      flex: 5,
                                      child: PressableCard(
                                        onTap: tracks.isNotEmpty
                                            ? () {
                                                Navigator.of(ctx).pop();
                                                liveAudio.playTrack(
                                                    tracks.first, tracks);
                                              }
                                            : null,
                                        child: AnimatedOpacity(
                                          duration: const Duration(
                                              milliseconds: 200),
                                          opacity:
                                              tracks.isNotEmpty ? 1.0 : 0.45,
                                          child: Container(
                                            height: 46,
                                            decoration: BoxDecoration(
                                              color: AppColors.controlLight,
                                              borderRadius:
                                                  BorderRadius.circular(999),
                                              boxShadow: [
                                                BoxShadow(
                                                  color: Colors.black
                                                      .withValues(alpha: 0.35),
                                                  blurRadius: 14,
                                                  offset: const Offset(0, 4),
                                                ),
                                              ],
                                            ),
                                            child: const Row(
                                              mainAxisAlignment:
                                                  MainAxisAlignment.center,
                                              children: [
                                                Icon(Icons.play_arrow_rounded,
                                                    color: AppColors
                                                        .controlLightIcon,
                                                    size: 24),
                                                SizedBox(width: 5),
                                                Text(
                                                  'Play All',
                                                  style: TextStyle(
                                                    color: AppColors
                                                        .controlLightIcon,
                                                    fontWeight: FontWeight.w700,
                                                    fontSize: 14,
                                                  ),
                                                ),
                                              ],
                                            ),
                                          ),
                                        ),
                                      ),
                                    ),
                                    const SizedBox(width: 10),
                                    Expanded(
                                      flex: 4,
                                      child: PressableCard(
                                        onTap: tracks.isNotEmpty
                                            ? () {
                                                Navigator.of(ctx).pop();
                                                final shuffled =
                                                    List<YoutubeTrack>.from(
                                                        tracks)
                                                      ..shuffle();
                                                liveAudio.playTrack(
                                                    shuffled.first, shuffled);
                                              }
                                            : null,
                                        child: AnimatedOpacity(
                                          duration: const Duration(
                                              milliseconds: 200),
                                          opacity:
                                              tracks.isNotEmpty ? 1.0 : 0.45,
                                          child: Container(
                                            height: 46,
                                            decoration: BoxDecoration(
                                              color: Colors.white
                                                  .withValues(alpha: 0.1),
                                              borderRadius:
                                                  BorderRadius.circular(999),
                                              border: Border.all(
                                                color: Colors.white
                                                    .withValues(alpha: 0.16),
                                                width: 1,
                                              ),
                                            ),
                                            child: const Row(
                                              mainAxisAlignment:
                                                  MainAxisAlignment.center,
                                              children: [
                                                Icon(Icons.shuffle_rounded,
                                                    color: Colors.white,
                                                    size: 19),
                                                SizedBox(width: 5),
                                                Text(
                                                  'Shuffle',
                                                  style: TextStyle(
                                                    color: Colors.white,
                                                    fontWeight: FontWeight.w600,
                                                    fontSize: 13.5,
                                                  ),
                                                ),
                                              ],
                                            ),
                                          ),
                                        ),
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                              const SizedBox(height: 16),
                              Divider(
                                color: Colors.white.withValues(alpha: 0.07),
                                height: 1,
                              ),

                              // Tracks List
                              Expanded(
                                child: isLoading
                                    ? _buildTrackSkeletonList(scrollController)
                                    : tracks.isEmpty
                                        ? Center(
                                            child: Padding(
                                              padding: const EdgeInsets.all(24),
                                              child: Column(
                                                mainAxisSize: MainAxisSize.min,
                                                children: [
                                                  Icon(
                                                    Icons.music_off_rounded,
                                                    color: Colors.white
                                                        .withValues(
                                                            alpha: 0.25),
                                                    size: 40,
                                                  ),
                                                  const SizedBox(height: 10),
                                                  Text(
                                                    'No tracks available for this album.',
                                                    textAlign: TextAlign.center,
                                                    style: AppTextStyles
                                                        .subtitle
                                                        .copyWith(
                                                      color: Colors.white
                                                          .withValues(
                                                              alpha: 0.55),
                                                    ),
                                                  ),
                                                ],
                                              ),
                                            ),
                                          )
                                        : ListView.separated(
                                            controller: scrollController,
                                            physics:
                                                const BouncingScrollPhysics(),
                                            padding: EdgeInsets.fromLTRB(
                                              12,
                                              8,
                                              12,
                                              MediaQuery.of(ctx)
                                                      .padding
                                                      .bottom +
                                                  20,
                                            ),
                                            itemCount: tracks.length,
                                            separatorBuilder: (_, __) =>
                                                Divider(
                                              color: Colors.white
                                                  .withValues(alpha: 0.045),
                                              height: 1,
                                              indent: 52,
                                              endIndent: 12,
                                            ),
                                            itemBuilder: (_, i) {
                                              final track = tracks[i];
                                              final isPlayingThis =
                                                  liveAudio.currentTrack?.id ==
                                                      track.id;
                                              final isLiked = liveAudio
                                                  .favoriteIds
                                                  .contains(track.id);

                                              return Material(
                                                color: isPlayingThis
                                                    ? AppColors.primary
                                                        .withValues(alpha: 0.16)
                                                    : Colors.transparent,
                                                borderRadius:
                                                    BorderRadius.circular(12),
                                                child: InkWell(
                                                  borderRadius:
                                                      BorderRadius.circular(12),
                                                  onTap: () {
                                                    HapticFeedback
                                                        .lightImpact();
                                                    if (isPlayingThis) {
                                                      liveAudio
                                                          .togglePlayPause();
                                                    } else {
                                                      Navigator.of(ctx).pop();
                                                      liveAudio.playTrack(
                                                          track, tracks);
                                                    }
                                                  },
                                                  child: Padding(
                                                    padding: const EdgeInsets
                                                        .symmetric(
                                                      horizontal: 10,
                                                      vertical: 10,
                                                    ),
                                                    child: Row(
                                                      children: [
                                                        SizedBox(
                                                          width: 30,
                                                          child: Center(
                                                            child: isPlayingThis
                                                                ? const Icon(
                                                                    Icons
                                                                        .equalizer_rounded,
                                                                    color: AppColors
                                                                        .primarySoft,
                                                                    size: 20,
                                                                  )
                                                                : Text(
                                                                    '${i + 1}'
                                                                        .padLeft(
                                                                            2,
                                                                            '0'),
                                                                    style:
                                                                        TextStyle(
                                                                      color: Colors
                                                                          .white
                                                                          .withValues(
                                                                              alpha: 0.38),
                                                                      fontWeight:
                                                                          FontWeight
                                                                              .w600,
                                                                      fontSize:
                                                                          12.5,
                                                                    ),
                                                                  ),
                                                          ),
                                                        ),
                                                        const SizedBox(
                                                            width: 12),
                                                        Expanded(
                                                          child: Column(
                                                            crossAxisAlignment:
                                                                CrossAxisAlignment
                                                                    .start,
                                                            children: [
                                                              Text(
                                                                track.title,
                                                                maxLines: 1,
                                                                overflow:
                                                                    TextOverflow
                                                                        .ellipsis,
                                                                style:
                                                                    TextStyle(
                                                                  color: isPlayingThis
                                                                      ? AppColors
                                                                          .primarySoft
                                                                      : Colors
                                                                          .white,
                                                                  fontWeight: isPlayingThis
                                                                      ? FontWeight
                                                                          .w600
                                                                      : FontWeight
                                                                          .w500,
                                                                  fontSize: 14,
                                                                ),
                                                              ),
                                                              const SizedBox(
                                                                  height: 2),
                                                              Text(
                                                                track.artist,
                                                                maxLines: 1,
                                                                overflow:
                                                                    TextOverflow
                                                                        .ellipsis,
                                                                style:
                                                                    TextStyle(
                                                                  color: Colors
                                                                      .white
                                                                      .withValues(
                                                                          alpha:
                                                                              0.5),
                                                                  fontSize: 12,
                                                                ),
                                                              ),
                                                            ],
                                                          ),
                                                        ),
                                                        const SizedBox(
                                                            width: 6),
                                                        if (track
                                                                .durationSeconds >
                                                            0)
                                                          Text(
                                                            '${track.durationSeconds ~/ 60}:${(track.durationSeconds % 60).toString().padLeft(2, '0')}',
                                                            style: TextStyle(
                                                              color: Colors
                                                                  .white
                                                                  .withValues(
                                                                      alpha:
                                                                          0.4),
                                                              fontSize: 11.5,
                                                            ),
                                                          ),
                                                        IconButton(
                                                          tooltip: isLiked
                                                              ? 'Remove from Liked Songs'
                                                              : 'Like Song',
                                                          visualDensity:
                                                              VisualDensity
                                                                  .compact,
                                                          icon: Icon(
                                                            isLiked
                                                                ? Icons
                                                                    .favorite_rounded
                                                                : Icons
                                                                    .favorite_border_rounded,
                                                            color: isLiked
                                                                ? AppColors
                                                                    .swarvaCoral
                                                                : Colors.white
                                                                    .withValues(
                                                                        alpha:
                                                                            0.42),
                                                            size: 19,
                                                          ),
                                                          onPressed: () {
                                                            HapticFeedback
                                                                .selectionClick();
                                                            liveAudio
                                                                .toggleFavorite(
                                                                    track);
                                                          },
                                                        ),
                                                      ],
                                                    ),
                                                  ),
                                                ),
                                              );
                                            },
                                          ),
                              ),
                            ],
                          ),
                        ],
                      ),
                    );
                  },
                );
              },
            );
          },
        );
      },
    );
  }

  /// Skeletonizer rows matching the album tracklist modal layout
  Widget _buildTrackSkeletonList(ScrollController scrollController) {
    return SwarvaSkeletonizer(
      enabled: true,
      dark: true,
      child: ListView.builder(
        controller: scrollController,
        padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 14),
        itemCount: 7,
        itemBuilder: (_, __) => const Padding(
          padding: EdgeInsets.symmetric(vertical: 11),
          child: Row(
            children: [
              Bone.text(fontSize: 12.5, width: 22),
              SizedBox(width: 16),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Bone.text(fontSize: 14, width: 170),
                    SizedBox(height: 6),
                    Bone.text(fontSize: 11.5, width: 105),
                  ],
                ),
              ),
              SizedBox(width: 12),
              Bone.text(fontSize: 12, width: 32),
            ],
          ),
        ),
      ),
    );
  }

  /// Compact horizontal shelf for personal playlists (never hijacks Spotlight Hero)
  Widget _buildPersonalPlaylistsShelf(
      List<AlbumData> playlists, AudioProvider audio) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(
            AppSpacing.screenHorizontal,
            AppSpacing.sectionSpacing,
            AppSpacing.screenHorizontal,
            AppSpacing.sectionTitleToContent,
          ),
          child: Row(
            children: [
              Text(
                'Your Collections',
                style: AppTextStyles.sectionTitle.copyWith(
                  fontSize: 16.5,
                  letterSpacing: -0.2,
                ),
              ),
              const Spacer(),
              GestureDetector(
                onTap: () => _onCategorySelected(_categories.length - 1),
                child: Text(
                  'See all',
                  style: AppTextStyles.meta.copyWith(
                    color: AppColors.primarySoft,
                    fontSize: 12,
                    fontWeight: FontWeight.w600,
                    letterSpacing: 0,
                  ),
                ),
              ),
            ],
          ),
        ),
        SizedBox(
          height: 68,
          child: ListView.separated(
            physics: const BouncingScrollPhysics(),
            padding: AppSpacing.screenPadding,
            scrollDirection: Axis.horizontal,
            itemCount: playlists.length,
            separatorBuilder: (_, __) => const SizedBox(width: AppSpacing.cardGap),
            itemBuilder: (_, i) {
              final pl = playlists[i];
              return Material(
                color: Colors.transparent,
                child: InkWell(
                  borderRadius: BorderRadius.circular(14),
                  onTap: () => _openAlbumDetails(pl, audio),
                  child: Container(
                    width: 185,
                    padding: const EdgeInsets.all(10),
                    decoration: BoxDecoration(
                      color: AppColors.surface1,
                      borderRadius: BorderRadius.circular(14),
                      border: Border.all(
                        color: AppColors.cardBorder,
                        width: 1.0,
                      ),
                    ),
                    child: Row(
                      children: [
                        Container(
                          width: 46,
                          height: 46,
                          decoration: BoxDecoration(
                            borderRadius: BorderRadius.circular(10),
                            gradient: const LinearGradient(
                              colors: [
                                AppColors.primary,
                                AppColors.swarvaViolet,
                              ],
                              begin: Alignment.topLeft,
                              end: Alignment.bottomRight,
                            ),
                          ),
                          child: const Icon(
                            Icons.queue_music_rounded,
                            color: Colors.white,
                            size: 22,
                          ),
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: Column(
                            mainAxisAlignment: MainAxisAlignment.center,
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                pl.title,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: const TextStyle(
                                  color: AppColors.textPrimary,
                                  fontSize: 13,
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                              const SizedBox(height: 2),
                              Text(
                                '${pl.trackCount} ${pl.trackCount == 1 ? 'track' : 'tracks'}',
                                style: const TextStyle(
                                  color: AppColors.textSecondary,
                                  fontSize: 11,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              );
            },
          ),
        ),
      ],
    );
  }

  /// Premium Spotlight Hero Banner with ambient blurred artwork glow
  Widget _buildSpotlightHero(
      BuildContext context, AlbumData heroAlbum, AudioProvider audio) {
    final effectiveCover = heroAlbum.coverUrl.trim().isNotEmpty
        ? heroAlbum.coverUrl
        : (heroAlbum.tracks.isNotEmpty
            ? heroAlbum.tracks.first.thumbnailUrl
            : '');
    final isLoadingPlay = _loadingQuickPlayAlbumId == heroAlbum.id;

    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 14, 16, 4),
      child: Material(
        color: Colors.transparent,
        borderRadius: BorderRadius.circular(24),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: () => _openAlbumDetails(heroAlbum, audio),
          child: Container(
            height: 180,
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(24),
              gradient: const LinearGradient(
                colors: [Color(0xFF281C44), Color(0xFF141122)],
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
              ),
              border: Border.all(
                color: Colors.white.withValues(alpha: 0.14),
                width: 1,
              ),
              boxShadow: [
                BoxShadow(
                  color: Colors.black.withValues(alpha: 0.42),
                  blurRadius: 24,
                  offset: const Offset(0, 10),
                ),
              ],
            ),
            child: Stack(
              fit: StackFit.expand,
              children: [
                if (effectiveCover.isNotEmpty)
                  Opacity(
                    opacity: 0.45,
                    child: ImageFiltered(
                      imageFilter: ImageFilter.blur(sigmaX: 30, sigmaY: 30),
                      child: AppArtworkImage(
                        trackId: 'hero_bg_${heroAlbum.id}',
                        imageUrl: effectiveCover,
                        title: heroAlbum.title,
                        artist: heroAlbum.artist,
                        fit: BoxFit.cover,
                      ),
                    ),
                  ),
                Container(
                  decoration: BoxDecoration(
                    gradient: LinearGradient(
                      colors: [
                        const Color(0xFF151024).withValues(alpha: 0.64),
                        const Color(0xFF0E0B1A).withValues(alpha: 0.92),
                      ],
                      begin: Alignment.topLeft,
                      end: Alignment.bottomRight,
                    ),
                  ),
                ),
                Padding(
                  padding: const EdgeInsets.all(16),
                  child: Row(
                    children: [
                      SizedBox(
                        width: 128,
                        height: 114,
                        child: Stack(
                          alignment: Alignment.centerLeft,
                          clipBehavior: Clip.none,
                          children: [
                            Positioned(
                              right: 0,
                              child: Container(
                                width: 100,
                                height: 100,
                                decoration: BoxDecoration(
                                  shape: BoxShape.circle,
                                  gradient: const RadialGradient(
                                    colors: [
                                      Color(0xFF282436),
                                      Color(0xFF0F0E14),
                                      Color(0xFF262234),
                                      Color(0xFF09080D),
                                    ],
                                    stops: [0.0, 0.45, 0.75, 1.0],
                                  ),
                                  border: Border.all(
                                    color: Colors.white.withValues(alpha: 0.1),
                                    width: 1,
                                  ),
                                ),
                                alignment: Alignment.center,
                                child: Container(
                                  width: 26,
                                  height: 26,
                                  decoration: BoxDecoration(
                                    shape: BoxShape.circle,
                                    gradient: const LinearGradient(
                                      colors: [
                                        AppColors.primary,
                                        AppColors.pinkAccent,
                                      ],
                                    ),
                                    border: Border.all(
                                      color: Colors.black,
                                      width: 2,
                                    ),
                                  ),
                                ),
                              ),
                            ),
                            Container(
                              width: 110,
                              height: 110,
                              decoration: BoxDecoration(
                                borderRadius: BorderRadius.circular(16),
                                border: Border.all(
                                  color: Colors.white.withValues(alpha: 0.18),
                                  width: 0.8,
                                ),
                                boxShadow: [
                                  BoxShadow(
                                    color: Colors.black.withValues(alpha: 0.55),
                                    blurRadius: 16,
                                    offset: const Offset(0, 6),
                                  ),
                                ],
                              ),
                              child: ClipRRect(
                                borderRadius: BorderRadius.circular(15),
                                child: AppArtworkImage(
                                  key:
                                      ValueKey('hero_spotlight_${heroAlbum.id}'),
                                  trackId: heroAlbum.id,
                                  imageUrl: effectiveCover,
                                  title: heroAlbum.title,
                                  artist: heroAlbum.artist,
                                  width: 110,
                                  height: 110,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(width: 16),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            Text(
                              heroAlbum.isPersonalPlaylist
                                  ? 'YOUR COLLECTION'
                                  : 'FEATURED ALBUM',
                              style: AppTextStyles.meta.copyWith(
                                color: AppColors.swarvaSkyLight,
                                fontSize: 9.5,
                                fontWeight: FontWeight.w700,
                                letterSpacing: 1.3,
                              ),
                            ),
                            const SizedBox(height: 5),
                            Text(
                              heroAlbum.title,
                              maxLines: 2,
                              overflow: TextOverflow.ellipsis,
                              style: AppTextStyles.cardTitle.copyWith(
                                color: Colors.white,
                                fontSize: 17,
                                fontWeight: FontWeight.w700,
                                height: 1.2,
                                letterSpacing: -0.2,
                                shadows: const [
                                  Shadow(
                                    color: Color(0x88000000),
                                    blurRadius: 8,
                                    offset: Offset(0, 1),
                                  ),
                                ],
                              ),
                            ),
                            const SizedBox(height: 3),
                            Text(
                              heroAlbum.metaSummary.isNotEmpty
                                  ? '${heroAlbum.artist} • ${heroAlbum.metaSummary}'
                                  : heroAlbum.artist,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: AppTextStyles.subtitle.copyWith(
                                color: Colors.white.withValues(alpha: 0.82),
                                fontSize: 11.5,
                              ),
                            ),
                            const SizedBox(height: 12),
                            Row(
                              children: [
                                PressableCard(
                                  onTap: () => _quickPlayAlbum(heroAlbum, audio),
                                  child: Container(
                                    padding: const EdgeInsets.symmetric(
                                        horizontal: 15, vertical: 7),
                                    decoration: BoxDecoration(
                                      color: AppColors.controlLight,
                                      borderRadius: BorderRadius.circular(999),
                                      boxShadow: [
                                        BoxShadow(
                                          color: Colors.black
                                              .withValues(alpha: 0.35),
                                          blurRadius: 12,
                                          offset: const Offset(0, 3),
                                        ),
                                      ],
                                    ),
                                    child: Row(
                                      mainAxisSize: MainAxisSize.min,
                                      children: [
                                        if (isLoadingPlay)
                                          const SizedBox(
                                            width: 14,
                                            height: 14,
                                            child: CircularProgressIndicator(
                                              strokeWidth: 2,
                                              color: AppColors.controlLightIcon,
                                            ),
                                          )
                                        else
                                          const Icon(
                                            Icons.play_arrow_rounded,
                                            color: AppColors.controlLightIcon,
                                            size: 18,
                                          ),
                                        const SizedBox(width: 4),
                                        const Text(
                                          'Play',
                                          style: TextStyle(
                                            color: AppColors.controlLightIcon,
                                            fontSize: 12.5,
                                            fontWeight: FontWeight.w700,
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                ),
                                const SizedBox(width: 8),
                                PressableCard(
                                  onTap: () =>
                                      _openAlbumDetails(heroAlbum, audio),
                                  child: Container(
                                    padding: const EdgeInsets.symmetric(
                                        horizontal: 13, vertical: 7),
                                    decoration: BoxDecoration(
                                      color:
                                          Colors.white.withValues(alpha: 0.1),
                                      borderRadius: BorderRadius.circular(999),
                                      border: Border.all(
                                        color: Colors.white
                                            .withValues(alpha: 0.16),
                                        width: 0.8,
                                      ),
                                    ),
                                    child: const Text(
                                      'Details',
                                      style: TextStyle(
                                        color: Colors.white,
                                        fontSize: 12.5,
                                        fontWeight: FontWeight.w500,
                                      ),
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  /// Sleek category filter pills with Material icons (no emojis)
  Widget _buildCategoryPills() {
    return SizedBox(
      height: 38,
      child: ListView.separated(
        physics: const BouncingScrollPhysics(),
        padding: const EdgeInsets.symmetric(horizontal: 16),
        scrollDirection: Axis.horizontal,
        itemCount: _categories.length,
        separatorBuilder: (_, __) => const SizedBox(width: 8),
        itemBuilder: (_, i) {
          final cat = _categories[i];
          final isSelected = _selectedCategoryIndex == i;

          return PressableCard(
            onTap: () => _onCategorySelected(i),
            child: AnimatedContainer(
              duration: const Duration(milliseconds: 220),
              curve: Curves.easeOutCubic,
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
              decoration: BoxDecoration(
                gradient: isSelected
                    ? const LinearGradient(
                        colors: [AppColors.primary, AppColors.swarvaViolet],
                        begin: Alignment.topLeft,
                        end: Alignment.bottomRight,
                      )
                    : null,
                color: isSelected
                    ? null
                    : AppColors.surface1.withValues(alpha: 0.72),
                borderRadius: BorderRadius.circular(999),
                border: Border.all(
                  color: isSelected
                      ? AppColors.primarySoft.withValues(alpha: 0.7)
                      : Colors.white.withValues(alpha: 0.1),
                  width: 1,
                ),
                boxShadow: isSelected
                    ? [
                        BoxShadow(
                          color: AppColors.primary.withValues(alpha: 0.35),
                          blurRadius: 12,
                          offset: const Offset(0, 3),
                        ),
                      ]
                    : null,
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(
                    cat.icon,
                    size: 15,
                    color: isSelected ? Colors.white : AppColors.textSecondary,
                  ),
                  const SizedBox(width: 6),
                  Text(
                    cat.label,
                    style: TextStyle(
                      color:
                          isSelected ? Colors.white : AppColors.textSecondary,
                      fontWeight:
                          isSelected ? FontWeight.w600 : FontWeight.w500,
                      fontSize: 12.5,
                    ),
                  ),
                ],
              ),
            ),
          );
        },
      ),
    );
  }

  /// Skeletonizer placeholder matching the Spotlight Hero banner size and shape
  Widget _buildSpotlightHeroSkeleton() {
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 14, 16, 4),
      child: SwarvaSkeletonizer(
        enabled: true,
        child: Container(
          height: 180,
          decoration: BoxDecoration(
            color: AppColors.surface1,
            borderRadius: BorderRadius.circular(24),
            border: Border.all(color: AppColors.cardBorder),
          ),
          padding: const EdgeInsets.all(16),
          child: const Row(
            children: [
              Bone.square(
                size: 110,
                borderRadius: BorderRadius.all(Radius.circular(16)),
              ),
              SizedBox(width: 18),
              Expanded(
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Bone.text(fontSize: 11, width: 76),
                    SizedBox(height: 8),
                    Bone.text(fontSize: 18, width: 150),
                    SizedBox(height: 6),
                    Bone.text(fontSize: 12.5, width: 110),
                    SizedBox(height: 14),
                    Bone(
                      width: 96,
                      height: 36,
                      borderRadius: BorderRadius.all(Radius.circular(999)),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  /// Skeletonizer cards matching the exact size and shape of album grid cards
  Widget _buildSkeletonGrid(double cardWidth) {
    return SwarvaSkeletonizer(
      enabled: true,
      child: GridView.builder(
        shrinkWrap: true,
        physics: const NeverScrollableScrollPhysics(),
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
        gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
          crossAxisCount: 2,
          crossAxisSpacing: 14,
          mainAxisSpacing: 18,
          childAspectRatio: cardWidth / (cardWidth + 58),
        ),
        itemCount: 6,
        itemBuilder: (_, __) {
          return Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Bone(
                height: cardWidth,
                width: cardWidth,
                borderRadius: BorderRadius.circular(18),
              ),
              const SizedBox(height: 10),
              Bone.text(fontSize: 13, width: cardWidth * 0.72),
              const SizedBox(height: 6),
              Bone.text(fontSize: 11, width: cardWidth * 0.48),
            ],
          );
        },
      ),
    );
  }

  /// Skeletonizer rows matching the exact size and shape of album list tiles
  Widget _buildSkeletonList() {
    return SwarvaSkeletonizer(
      enabled: true,
      child: ListView.separated(
        shrinkWrap: true,
        physics: const NeverScrollableScrollPhysics(),
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
        itemCount: 6,
        separatorBuilder: (_, __) => const SizedBox(height: 2),
        itemBuilder: (_, __) => const Padding(
          padding: EdgeInsets.symmetric(horizontal: 10, vertical: 8),
          child: Row(
            children: [
              Bone.square(
                size: 58,
                borderRadius: BorderRadius.all(Radius.circular(12)),
              ),
              SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Bone.text(fontSize: 14, width: 150),
                    SizedBox(height: 6),
                    Bone.text(fontSize: 12, width: 105),
                  ],
                ),
              ),
              SizedBox(width: 10),
              Bone.circle(size: 32),
            ],
          ),
        ),
      ),
    );
  }

  /// Editorial Spotify / YouTube Music Album Card with active & loading states
  Widget _buildAlbumCard(
      BuildContext context, AlbumData album, double cardWidth) {
    final audio = context.read<AudioProvider>();
    final effectiveCover = album.coverUrl.trim().isNotEmpty
        ? album.coverUrl
        : (album.tracks.isNotEmpty ? album.tracks.first.thumbnailUrl : '');
    final isActive = _isAlbumCurrentlyActive(album, audio);
    final isLoadingPlay = _loadingQuickPlayAlbumId == album.id;

    final subtitleParts = <String>[
      album.artist.isNotEmpty ? album.artist : 'Various Artists',
      if (album.year != null && album.year!.trim().isNotEmpty) album.year!.trim(),
    ];
    final subtitleText = album.isPersonalPlaylist
        ? '${album.trackCount} ${album.trackCount == 1 ? 'track' : 'tracks'} • Playlist'
        : subtitleParts.join(' • ');

    return PressableCard(
      key: ValueKey('album_card_${album.id}'),
      onTap: () => _openAlbumDetails(album, audio),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
            Container(
              width: cardWidth,
              height: cardWidth,
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(18),
                border: Border.all(
                  color: isActive
                      ? AppColors.primarySoft.withValues(alpha: 0.75)
                      : Colors.white.withValues(alpha: 0.08),
                  width: isActive ? 1.4 : 0.8,
                ),
                boxShadow: [
                  BoxShadow(
                    color: isActive
                        ? AppColors.primary.withValues(alpha: 0.28)
                        : Colors.black.withValues(alpha: 0.35),
                    blurRadius: 14,
                    offset: const Offset(0, 6),
                  ),
                ],
              ),
              clipBehavior: Clip.antiAlias,
              child: Stack(
                fit: StackFit.expand,
                children: [
                  AppArtworkImage(
                    key: ValueKey('album_cover_${album.id}'),
                    trackId: album.id,
                    imageUrl: effectiveCover,
                    title: album.title,
                    artist: album.artist,
                    width: cardWidth,
                    height: cardWidth,
                    fit: BoxFit.cover,
                    borderRadius: BorderRadius.circular(17),
                  ),
                  Positioned(
                    left: 0,
                    right: 0,
                    bottom: 0,
                    height: 54,
                    child: DecoratedBox(
                      decoration: BoxDecoration(
                        gradient: LinearGradient(
                          begin: Alignment.topCenter,
                          end: Alignment.bottomCenter,
                          colors: [
                            Colors.transparent,
                            Colors.black.withValues(alpha: 0.45),
                          ],
                        ),
                      ),
                    ),
                  ),
                  if (album.isPersonalPlaylist || isActive)
                    Positioned(
                      top: 8,
                      left: 8,
                      child: Container(
                        padding: const EdgeInsets.symmetric(
                            horizontal: 8, vertical: 3),
                        decoration: BoxDecoration(
                          color: isActive
                              ? AppColors.primary.withValues(alpha: 0.88)
                              : Colors.black.withValues(alpha: 0.55),
                          borderRadius: BorderRadius.circular(999),
                          border: Border.all(
                            color: Colors.white.withValues(alpha: 0.2),
                            width: 0.6,
                          ),
                        ),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            if (isActive) ...[
                              const Icon(Icons.equalizer_rounded,
                                  color: Colors.white, size: 10),
                              const SizedBox(width: 3),
                            ],
                            Text(
                              isActive ? 'PLAYING' : 'PLAYLIST',
                              style: const TextStyle(
                                color: Colors.white,
                                fontSize: 8.5,
                                fontWeight: FontWeight.w700,
                                letterSpacing: 0.7,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  Positioned(
                    bottom: 8,
                    right: 8,
                    child: Material(
                      color: Colors.transparent,
                      child: InkWell(
                        customBorder: const CircleBorder(),
                        onTap: () => isActive
                            ? audio.togglePlayPause()
                            : _quickPlayAlbum(album, audio),
                        child: Container(
                          width: 36,
                          height: 36,
                          decoration: BoxDecoration(
                            shape: BoxShape.circle,
                            color: AppColors.controlLight.withValues(alpha: 0.95),
                            boxShadow: [
                              BoxShadow(
                                color: Colors.black.withValues(alpha: 0.4),
                                blurRadius: 10,
                                offset: const Offset(0, 3),
                              ),
                            ],
                          ),
                          child: isLoadingPlay
                              ? const Padding(
                                  padding: EdgeInsets.all(10),
                                  child: CircularProgressIndicator(
                                    strokeWidth: 2,
                                    color: AppColors.controlLightIcon,
                                  ),
                                )
                              : Icon(
                                  isActive && audio.isPlaying
                                      ? Icons.pause_rounded
                                      : Icons.play_arrow_rounded,
                                  color: AppColors.controlLightIcon,
                                  size: 22,
                                ),
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 9),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 2),
              child: Text(
                album.title.isNotEmpty ? album.title : 'Unknown Album',
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: AppTextStyles.cardTitle.copyWith(
                  fontSize: 13.5,
                  fontWeight: FontWeight.w600,
                  color: isActive ? AppColors.primarySoft : AppColors.textPrimary,
                  height: 1.25,
                ),
              ),
            ),
            const SizedBox(height: 2),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 2),
              child: Text(
                subtitleText,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: AppTextStyles.subtitle.copyWith(
                  fontSize: 11.5,
                  color: AppColors.textSecondary,
                  height: 1.25,
                ),
              ),
            ),
          ],
        ),
    );
  }

  /// Spotify-style compact List Row view mode
  Widget _buildAlbumListTile(
      BuildContext context, AlbumData album, AudioProvider audio) {
    final effectiveCover = album.coverUrl.trim().isNotEmpty
        ? album.coverUrl
        : (album.tracks.isNotEmpty ? album.tracks.first.thumbnailUrl : '');
    final isActive = _isAlbumCurrentlyActive(album, audio);
    final isLoadingPlay = _loadingQuickPlayAlbumId == album.id;

    final subtitleParts = <String>[
      album.isPersonalPlaylist ? 'Playlist' : 'Album',
      album.artist,
      if (album.year != null && album.year!.trim().isNotEmpty) album.year!.trim(),
    ];

    return PressableCard(
      key: ValueKey('album_card_${album.id}'),
      onTap: () => _openAlbumDetails(album, audio),
      child: Container(
        decoration: BoxDecoration(
          color: isActive
              ? AppColors.primary.withValues(alpha: 0.12)
              : Colors.transparent,
          borderRadius: BorderRadius.circular(14),
        ),
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
        child: Row(
            children: [
              Container(
                width: 58,
                height: 58,
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(
                    color: isActive
                        ? AppColors.primarySoft.withValues(alpha: 0.7)
                        : AppColors.cardBorder,
                    width: 0.9,
                  ),
                ),
                clipBehavior: Clip.antiAlias,
                child: AppArtworkImage(
                  key: ValueKey('album_cover_${album.id}'),
                  trackId: album.id,
                  imageUrl: effectiveCover,
                  title: album.title,
                  artist: album.artist,
                  width: 58,
                  height: 58,
                  fit: BoxFit.cover,
                  borderRadius: BorderRadius.circular(11),
                ),
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      album.title,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: AppTextStyles.cardTitle.copyWith(
                        fontSize: 14.5,
                        fontWeight: FontWeight.w600,
                        color: isActive ? AppColors.primarySoft : AppColors.textPrimary,
                      ),
                    ),
                    const SizedBox(height: 3),
                    Text(
                      subtitleParts.join(' • '),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: AppTextStyles.subtitle.copyWith(
                        fontSize: 12,
                        color: AppColors.textSecondary,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              IconButton(
                onPressed: () => isActive
                    ? audio.togglePlayPause()
                    : _quickPlayAlbum(album, audio),
                icon: isLoadingPlay
                    ? const SizedBox(
                        width: 18,
                        height: 18,
                        child: CircularProgressIndicator(
                          strokeWidth: 2,
                          color: AppColors.primarySoft,
                        ),
                      )
                    : Icon(
                        isActive && audio.isPlaying
                            ? Icons.pause_circle_filled_rounded
                            : Icons.play_circle_filled_rounded,
                        color: isActive
                            ? AppColors.primarySoft
                            : AppColors.swarvaBlack,
                        size: 30,
                      ),
              ),
            ],
          ),
      ),
    );
  }

  Widget _buildEmptyState() {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 32, vertical: 48),
      child: Column(
        children: [
          Container(
            width: 60,
            height: 60,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: Colors.white.withValues(alpha: 0.06),
              border: Border.all(color: Colors.white.withValues(alpha: 0.1)),
            ),
            child: Icon(
              Icons.album_outlined,
              size: 28,
              color: Colors.white.withValues(alpha: 0.45),
            ),
          ),
          const SizedBox(height: 14),
          Text(
            'No matching albums found',
            style: AppTextStyles.sectionTitle.copyWith(fontSize: 16),
            textAlign: TextAlign.center,
          ),
          const SizedBox(height: 6),
          Text(
            'Try searching for another artist, album title, or clear your filter.',
            style: AppTextStyles.subtitle.copyWith(
              color: AppColors.textSecondary,
              fontSize: 12.5,
            ),
            textAlign: TextAlign.center,
          ),
          if (_filterQuery.isNotEmpty) ...[
            const SizedBox(height: 16),
            TextButton.icon(
              onPressed: _clearSearch,
              icon: const Icon(Icons.close_rounded,
                  size: 16, color: AppColors.primarySoft),
              label: const Text(
                'Clear search',
                style: TextStyle(
                  color: AppColors.primarySoft,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    super.build(context);
    final audio = context.watch<AudioProvider>();
    final personalPlaylists = _getPersonalPlaylists(audio);
    final albums = _getCatalogAlbums(audio);
    final isMyRecords =
        _categories[_selectedCategoryIndex].query == '__playlists__';

    final bottomInset =
        72.0 + 64.0 + MediaQuery.of(context).padding.bottom + 28.0;
    final showAlbumSkeleton =
        _isLoadingDynamicAlbums && _dynamicAlbums.isEmpty && !isMyRecords;
    final AlbumData? heroAlbum = albums.isNotEmpty ? albums.first : null;
    final showHero =
        _filterQuery.isEmpty && heroAlbum != null && !showAlbumSkeleton;
    final showPersonalShelf = _filterQuery.isEmpty &&
        !isMyRecords &&
        personalPlaylists.isNotEmpty;

    return Scaffold(
      backgroundColor: Colors.transparent,
      body: SafeArea(
        bottom: false,
        child: RefreshIndicator(
          onRefresh: _onRefresh,
          color: AppColors.primarySoft,
          backgroundColor: AppColors.surface2,
          child: ListView(
            physics: const BouncingScrollPhysics(
              parent: AlwaysScrollableScrollPhysics(),
            ),
            padding: EdgeInsets.fromLTRB(0, 12, 0, bottomInset),
            children: [
              // Clean Editorial Header matching LibraryScreen
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 16),
                child: Row(
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'Albums',
                            style: AppTextStyles.h1.copyWith(
                              fontSize: 26,
                              letterSpacing: -0.4,
                            ),
                          ),
                          const SizedBox(height: 2),
                          Text(
                            'Curated records & personal collections',
                            style: AppTextStyles.subtitle.copyWith(
                              color: AppColors.textSecondary,
                              fontSize: 12.5,
                            ),
                          ),
                        ],
                      ),
                    ),
                    const AppProfileAvatar(),
                  ],
                ),
              ),
              const SizedBox(height: 16),

              // Translucent Glass Search Bar
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 16),
                child: TextField(
                  controller: _searchController,
                  textInputAction: TextInputAction.search,
                  style: const TextStyle(color: AppColors.textPrimary, fontSize: 13.5),
                  cursorColor: AppColors.primarySoft,
                  decoration: InputDecoration(
                    hintText: 'Search albums or artists...',
                    hintStyle: const TextStyle(
                      color: AppColors.textTertiary,
                      fontSize: 13.5,
                    ),
                    prefixIcon: const Icon(
                      Icons.search_rounded,
                      color: AppColors.textSecondary,
                      size: 21,
                    ),
                    suffixIcon: _filterQuery.isNotEmpty
                        ? IconButton(
                            icon: const Icon(
                              Icons.close_rounded,
                              color: AppColors.iconIdle,
                              size: 18,
                            ),
                            onPressed: _clearSearch,
                          )
                        : (_isLoadingDynamicAlbums
                            ? const Padding(
                                padding: EdgeInsets.all(13),
                                child: SizedBox(
                                  width: 16,
                                  height: 16,
                                  child: CircularProgressIndicator(
                                    strokeWidth: 2,
                                    color: AppColors.primarySoft,
                                  ),
                                ),
                              )
                            : null),
                    filled: true,
                    fillColor: AppColors.surface1.withValues(alpha: 0.72),
                    contentPadding: const EdgeInsets.symmetric(
                      vertical: 12,
                      horizontal: 16,
                    ),
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(AppRadii.md),
                      borderSide: const BorderSide(
                        color: AppColors.cardBorder,
                        width: 1,
                      ),
                    ),
                    enabledBorder: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(AppRadii.md),
                      borderSide: const BorderSide(
                        color: AppColors.cardBorder,
                        width: 1,
                      ),
                    ),
                    focusedBorder: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(AppRadii.md),
                      borderSide: BorderSide(
                        color: AppColors.primarySoft.withValues(alpha: 0.7),
                        width: 1.2,
                      ),
                    ),
                  ),
                  onChanged: _onSearchChanged,
                  onSubmitted: _onSearchSubmitted,
                ),
              ),
              const SizedBox(height: 14),

              // Genre & Mood Filter Pills
              _buildCategoryPills(),

              // Featured Album Spotlight Hero (skeleton only when uncached & loading)
              if (showAlbumSkeleton && _filterQuery.isEmpty)
                _buildSpotlightHeroSkeleton()
              else if (showHero)
                _buildSpotlightHero(context, heroAlbum, audio),

              // Personal Playlists Horizontal Shelf
              if (showPersonalShelf)
                _buildPersonalPlaylistsShelf(personalPlaylists, audio),

              // Section Subheader with Sort & Grid/List View Toggle (Spotify style)
              Padding(
                padding: const EdgeInsets.fromLTRB(18, 18, 12, 6),
                child: Row(
                  children: [
                    Expanded(
                      child: Text(
                        _filterQuery.isNotEmpty
                            ? 'Search Results'
                            : isMyRecords
                                ? 'Your Collections'
                                : '${_categories[_selectedCategoryIndex].label} Albums',
                        style: AppTextStyles.sectionTitle.copyWith(
                          fontSize: 17,
                          letterSpacing: -0.2,
                        ),
                      ),
                    ),
                    if (albums.isNotEmpty && !_isLoadingDynamicAlbums)
                      InkWell(
                        borderRadius: BorderRadius.circular(999),
                        onTap: _cycleSortMode,
                        child: Padding(
                          padding: const EdgeInsets.symmetric(
                              horizontal: 8, vertical: 5),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              const Icon(
                                Icons.sort_rounded,
                                size: 15,
                                color: AppColors.textSecondary,
                              ),
                              const SizedBox(width: 4),
                              Text(
                                _sortLabel,
                                style: const TextStyle(
                                  color: AppColors.textSecondary,
                                  fontSize: 11.5,
                                  fontWeight: FontWeight.w500,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    IconButton(
                      tooltip: _isGridView ? 'List view' : 'Grid view',
                      visualDensity: VisualDensity.compact,
                      icon: Icon(
                        _isGridView
                            ? Icons.view_list_rounded
                            : Icons.grid_view_rounded,
                        color: AppColors.textSecondary,
                        size: 20,
                      ),
                      onPressed: () {
                        HapticFeedback.selectionClick();
                        setState(() => _isGridView = !_isGridView);
                      },
                    ),
                  ],
                ),
              ),

              // Album Grid / List View, Animated Skeleton, or Empty State
              LayoutBuilder(
                builder: (context, constraints) {
                  final double screenWidth = MediaQuery.of(context).size.width;
                  final double safeWidth = constraints.maxWidth.isFinite
                      ? constraints.maxWidth
                      : screenWidth;
                  final double cardWidth =
                      ((safeWidth - 46) / 2).clamp(120.0, 260.0);

                  if (showAlbumSkeleton) {
                    return _isGridView
                        ? _buildSkeletonGrid(cardWidth)
                        : _buildSkeletonList();
                  }

                  if (albums.isEmpty) {
                    return _buildEmptyState();
                  }

                  final displayAlbums = (showHero && albums.length > 1)
                      ? albums.sublist(1)
                      : albums;

                  if (!_isGridView) {
                    return ListView.separated(
                      shrinkWrap: true,
                      physics: const NeverScrollableScrollPhysics(),
                      padding: const EdgeInsets.symmetric(
                          horizontal: 10, vertical: 4),
                      itemCount: displayAlbums.length,
                      separatorBuilder: (_, __) => const SizedBox(height: 2),
                      itemBuilder: (context, index) => _buildAlbumListTile(
                        context,
                        displayAlbums[index],
                        audio,
                      ),
                    );
                  }

                  return GridView.builder(
                    shrinkWrap: true,
                    physics: const NeverScrollableScrollPhysics(),
                    padding:
                        const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                    gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
                      crossAxisCount: 2,
                      crossAxisSpacing: 14,
                      mainAxisSpacing: 18,
                      childAspectRatio: cardWidth / (cardWidth + 58),
                    ),
                    itemCount: displayAlbums.length,
                    itemBuilder: (context, index) {
                      final album = displayAlbums[index];
                      return _buildAlbumCard(context, album, cardWidth);
                    },
                  );
                },
              ),
            ],
          ),
        ),
      ),
    );
  }
}
