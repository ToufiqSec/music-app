import 'dart:async';
import 'dart:convert';
import 'dart:ui';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:http/http.dart' as http;
import 'package:provider/provider.dart';
import '../providers/audio_provider.dart';
import '../features/music/models/music_models.dart';
import '../core/crypto/des_ecb.dart';
import '../core/services/curated_tracks.dart';
import '../core/services/artwork_resolver.dart';
import '../widgets/app_profile_avatar.dart';
import '../theme/app_colors.dart';
import '../theme/app_radii.dart';
import '../theme/app_text_styles.dart';

class AlbumData {
  final String id;
  final String title;
  final String artist;
  final String coverUrl;
  final int trackCount;
  final List<YoutubeTrack> tracks;

  const AlbumData({
    required this.id,
    required this.title,
    required this.artist,
    required this.coverUrl,
    required this.trackCount,
    required this.tracks,
  });

  bool get isPersonalPlaylist => id.startsWith('user_pl_');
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

class AlbumsScreen extends StatefulWidget {
  const AlbumsScreen({super.key});

  @override
  State<AlbumsScreen> createState() => _AlbumsScreenState();
}

class _AlbumsScreenState extends State<AlbumsScreen>
    with SingleTickerProviderStateMixin {
  final TextEditingController _searchController = TextEditingController();
  late final AnimationController _shimmerController;
  String _filterQuery = '';
  List<AlbumData> _dynamicAlbums = [];
  bool _isLoadingDynamicAlbums = false;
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
    _shimmerController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1100),
    )..repeat(reverse: true);
    _fetchDynamicAlbums(_categories[0].query);
  }

  @override
  void dispose() {
    _shimmerController.dispose();
    _searchController.dispose();
    _searchDebounce?.cancel();
    super.dispose();
  }

  /// Fetches real trending albums from JioSaavn catalog
  Future<void> _fetchDynamicAlbums(String query) async {
    if (query == '__playlists__') {
      if (mounted) {
        setState(() {
          _dynamicAlbums = [];
          _isLoadingDynamicAlbums = false;
        });
      }
      return;
    }

    if (mounted) {
      setState(() => _isLoadingDynamicAlbums = true);
    }
    final cleanQuery = query.trim().isNotEmpty ? query.trim() : 'trending 2026';

    try {
      final uri = Uri.parse(
        'https://www.jiosaavn.com/api.php?__call=search.getAlbumResults&_format=json&cc=in&n=20&p=1&q=${Uri.encodeComponent(cleanQuery)}',
      );
      final response = await http.get(uri, headers: {
        'User-Agent':
            'Mozilla/5.0 (Windows NT 10.0; Win64; x64) AppleWebKit/537.36',
        'Accept': 'application/json',
      }).timeout(const Duration(seconds: 7));

      if (response.statusCode == 200) {
        final data = json.decode(response.body);
        final results = data['results'] as List<dynamic>? ?? [];

        final fetched = <AlbumData>[];
        for (final item in results) {
          final rawId = item['albumid']?.toString() ?? '';
          if (rawId.isEmpty) continue;

          final title = _unescapeHtml(
            item['title']?.toString() ?? item['text']?.toString() ?? 'Album',
          );
          final artist = _unescapeHtml(
            item['primary_artists']?.toString() ??
                item['music']?.toString() ??
                'Various Artists',
          );
          var image = item['image']?.toString() ?? '';
          if (image.contains('150x150')) {
            image = image.replaceAll('150x150', '500x500');
          }

          fetched.add(
            AlbumData(
              id: 'saavn_album_$rawId',
              title: title,
              artist: artist,
              coverUrl: image,
              trackCount: 0, // Loaded dynamically on tap
              tracks: [],
            ),
          );
        }

        if (mounted) {
          setState(() {
            _dynamicAlbums = fetched;
            _isLoadingDynamicAlbums = false;
          });
        }
        return;
      }
    } catch (e) {
      debugPrint('[AlbumsScreen] Failed to fetch dynamic albums: $e');
    }

    if (mounted) {
      setState(() => _isLoadingDynamicAlbums = false);
    }
  }

  Future<void> _onRefresh() async {
    HapticFeedback.lightImpact();
    final activeQuery = _filterQuery.trim().length >= 3
        ? _filterQuery.trim()
        : _categories[_selectedCategoryIndex].query;
    await _fetchDynamicAlbums(activeQuery);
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
    setState(() => _filterQuery = val.trim());
    _searchDebounce?.cancel();
    if (val.trim().length >= 3) {
      _searchDebounce = Timer(const Duration(milliseconds: 550), () {
        _fetchDynamicAlbums(val.trim());
      });
    } else if (val.trim().isEmpty) {
      _fetchDynamicAlbums(_categories[_selectedCategoryIndex].query);
    }
  }

  void _clearSearch() {
    HapticFeedback.lightImpact();
    _searchController.clear();
    _onSearchChanged('');
  }

  String _unescapeHtml(String text) {
    return text
        .replaceAll('&quot;', '"')
        .replaceAll('&amp;', '&')
        .replaceAll('&#039;', "'")
        .replaceAll('&lt;', '<')
        .replaceAll('&gt;', '>');
  }

  String _formatTotalDuration(List<YoutubeTrack> tracks) {
    final totalSeconds =
        tracks.fold<int>(0, (sum, t) => sum + (t.durationSeconds > 0 ? t.durationSeconds : 0));
    if (totalSeconds <= 0) return '';
    final hours = totalSeconds ~/ 3600;
    final minutes = (totalSeconds % 3600) ~/ 60;
    if (hours > 0) {
      return '${hours}h ${minutes}m';
    }
    return '$minutes min';
  }

  List<AlbumData> _getAlbums(AudioProvider audio) {
    final List<AlbumData> albums = [];

    // 1. User Created Playlists / Albums
    for (final entry in audio.userPlaylists.entries) {
      final name = entry.key;
      albums.add(
        AlbumData(
          id: 'user_pl_$name',
          title: name,
          artist: 'Personal Playlist',
          coverUrl: '',
          trackCount: entry.value.length,
          tracks: [],
        ),
      );
    }

    // If User Selected "My Records" chip, only show user playlists & curated records
    if (_categories[_selectedCategoryIndex].query == '__playlists__') {
      if (albums.isEmpty) {
        albums.addAll(_getCuratedFallbackAlbums());
      }
      if (_filterQuery.isEmpty) return albums;
      final q = _filterQuery.toLowerCase();
      return albums
          .where((a) =>
              a.title.toLowerCase().contains(q) ||
              a.artist.toLowerCase().contains(q))
          .toList();
    }

    // 2. Dynamic Catalog Albums from API
    if (_dynamicAlbums.isNotEmpty) {
      albums.addAll(_dynamicAlbums);
    } else {
      // Curated Fallbacks if API request is pending or offline
      albums.addAll(_getCuratedFallbackAlbums());
    }

    if (_filterQuery.isEmpty) return albums;
    final q = _filterQuery.toLowerCase();
    return albums
        .where((a) =>
            a.title.toLowerCase().contains(q) ||
            a.artist.toLowerCase().contains(q))
        .toList();
  }

  List<AlbumData> _getCuratedFallbackAlbums() {
    return [
      AlbumData(
        id: 'curated_midnight',
        title: 'Midnight Melancholy',
        artist: 'Late Night Session',
        coverUrl: 'https://i.ytimg.com/vi/aJOTlE1K90k/hqdefault.jpg',
        trackCount: CuratedTracks.lateNightTracks.length,
        tracks: CuratedTracks.lateNightTracks,
      ),
      AlbumData(
        id: 'curated_sunset',
        title: 'Sunset Acoustic Vibes',
        artist: 'Acoustic Sessions',
        coverUrl: 'https://i.ytimg.com/vi/yKNxeF4KMsY/hqdefault.jpg',
        trackCount: CuratedTracks.chillTracks.length,
        tracks: CuratedTracks.chillTracks,
      ),
      AlbumData(
        id: 'curated_trending',
        title: 'Top Hits Billboard 2026',
        artist: 'Trending Chartbusters',
        coverUrl: 'https://i.ytimg.com/vi/RLzC55ai0eo/hqdefault.jpg',
        trackCount: CuratedTracks.trendingTracks.length,
        tracks: CuratedTracks.trendingTracks,
      ),
      AlbumData(
        id: 'curated_workout',
        title: 'High Energy Cardio & Bass',
        artist: 'Workout Motivation',
        coverUrl:
            'https://c.saavncdn.com/973/Brown-Munde-English-2020-20260520131422-500x500.jpg',
        trackCount: CuratedTracks.workoutTracks.length,
        tracks: CuratedTracks.workoutTracks,
      ),
      AlbumData(
        id: 'curated_focus',
        title: 'Deep Focus & Lo-Fi Beats',
        artist: 'Study Frequency',
        coverUrl: 'https://i.ytimg.com/vi/5qap5aO4i9A/hqdefault.jpg',
        trackCount: CuratedTracks.focusTracks.length,
        tracks: CuratedTracks.focusTracks,
      ),
    ];
  }

  Future<List<YoutubeTrack>> _loadAlbumTracks(
      AlbumData album, AudioProvider audio) async {
    List<YoutubeTrack> tracks = List.from(album.tracks);

    if (tracks.isEmpty && album.id.startsWith('saavn_album_')) {
      final rawAlbumId = album.id.replaceFirst('saavn_album_', '');
      try {
        final uri = Uri.parse(
          'https://www.jiosaavn.com/api.php?__call=content.getAlbumDetails&_format=json&cc=in&albumid=$rawAlbumId',
        );
        final resp = await http.get(uri).timeout(const Duration(seconds: 7));
        if (resp.statusCode == 200) {
          final data = json.decode(resp.body);
          final songs = data['songs'] as List<dynamic>? ?? [];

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
            var image = s['image']?.toString();
            if (image != null && image.contains('150x150')) {
              image = image.replaceAll('150x150', '500x500');
            }

            tracks.add(
              YoutubeTrack(
                id: trackId,
                title: title,
                artist: artist,
                durationSeconds: duration,
                thumbnailUrl: image ?? album.coverUrl,
                audioStreamUrl: streamUrl,
              ),
            );
          }
        }
      } catch (e) {
        debugPrint('[AlbumsScreen] Failed to load album tracks: $e');
      }
    } else if (tracks.isEmpty && album.id.startsWith('user_pl_')) {
      tracks = await audio.getPlaylistTracks(album.title);
    }

    return tracks;
  }

  void _quickPlayAlbum(AlbumData album, AudioProvider audio) async {
    HapticFeedback.mediumImpact();
    final tracks = await _loadAlbumTracks(album, audio);
    if (!mounted) return;
    if (tracks.isNotEmpty) {
      audio.playTrack(tracks.first, tracks);
      ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(
          SnackBar(
            content: Row(
              children: [
                const Icon(Icons.graphic_eq_rounded,
                    color: AppColors.primarySoft, size: 18),
                const SizedBox(width: 10),
                Expanded(
                  child: Text(
                    'Playing ${album.title}',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(color: Colors.white),
                  ),
                ),
              ],
            ),
            duration: const Duration(seconds: 2),
            backgroundColor: AppColors.surface2,
            behavior: SnackBarBehavior.floating,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(14),
              side: BorderSide(color: Colors.white.withValues(alpha: 0.1)),
            ),
          ),
        );
    } else {
      ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(
          SnackBar(
            content: const Text('No playable tracks found for this album.'),
            duration: const Duration(seconds: 2),
            backgroundColor: AppColors.surface2,
            behavior: SnackBarBehavior.floating,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(14),
            ),
          ),
        );
    }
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

            return DraggableScrollableSheet(
              expand: false,
              initialChildSize: 0.84,
              minChildSize: 0.52,
              maxChildSize: 0.96,
              builder: (_, scrollController) {
                return Container(
                  clipBehavior: Clip.antiAlias,
                  decoration: BoxDecoration(
                    color: AppColors.bgBase,
                    borderRadius:
                        const BorderRadius.vertical(top: Radius.circular(28)),
                    border: Border.all(
                      color: Colors.white.withValues(alpha: 0.1),
                      width: 1,
                    ),
                    boxShadow: [
                      BoxShadow(
                        color: Colors.black.withValues(alpha: 0.6),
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
                          height: 290,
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
                                filter:
                                    ImageFilter.blur(sigmaX: 38, sigmaY: 38),
                                child: const SizedBox.expand(),
                              ),
                              Container(
                                decoration: BoxDecoration(
                                  gradient: LinearGradient(
                                    begin: Alignment.topCenter,
                                    end: Alignment.bottomCenter,
                                    colors: [
                                      AppColors.bgBase.withValues(alpha: 0.45),
                                      AppColors.bgBase.withValues(alpha: 0.88),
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
                          // Handle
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
                            padding: const EdgeInsets.symmetric(horizontal: 20),
                            child: Row(
                              crossAxisAlignment: CrossAxisAlignment.center,
                              children: [
                                // Artwork + subtle vinyl peek
                                SizedBox(
                                  width: 132,
                                  height: 112,
                                  child: Stack(
                                    alignment: Alignment.centerLeft,
                                    clipBehavior: Clip.none,
                                    children: [
                                      Positioned(
                                        right: 0,
                                        child: Container(
                                          width: 102,
                                          height: 102,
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
                                                    .withValues(alpha: 0.55),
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
                                        width: 112,
                                        height: 112,
                                        decoration: BoxDecoration(
                                          borderRadius:
                                              BorderRadius.circular(16),
                                          border: Border.all(
                                            color: Colors.white
                                                .withValues(alpha: 0.14),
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
                                            width: 112,
                                            height: 112,
                                          ),
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                                const SizedBox(width: 16),

                                // Metadata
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
                                        style: AppTextStyles.subtitle.copyWith(
                                          color: Colors.white
                                              .withValues(alpha: 0.75),
                                          fontSize: 13,
                                        ),
                                      ),
                                      const SizedBox(height: 6),
                                      Text(
                                        isLoading
                                            ? 'Loading tracklist...'
                                            : [
                                                '${tracks.length} ${tracks.length == 1 ? 'track' : 'tracks'}',
                                                if (totalDuration.isNotEmpty)
                                                  totalDuration,
                                              ].join(' • '),
                                        style: AppTextStyles.subtitle.copyWith(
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
                          const SizedBox(height: 22),

                          // Primary Actions: Play All & Shuffle
                          Padding(
                            padding: const EdgeInsets.symmetric(horizontal: 20),
                            child: Row(
                              children: [
                                Expanded(
                                  child: Material(
                                    color: Colors.transparent,
                                    child: InkWell(
                                      borderRadius: BorderRadius.circular(14),
                                      onTap: tracks.isNotEmpty
                                          ? () {
                                              HapticFeedback.mediumImpact();
                                              Navigator.of(ctx).pop();
                                              audio.playTrack(
                                                  tracks.first, tracks);
                                            }
                                          : null,
                                      child: AnimatedOpacity(
                                        duration:
                                            const Duration(milliseconds: 200),
                                        opacity: tracks.isNotEmpty ? 1.0 : 0.45,
                                        child: Container(
                                          height: 48,
                                          decoration: BoxDecoration(
                                            gradient: const LinearGradient(
                                              colors: [
                                                AppColors.primary,
                                                AppColors.swarvaViolet,
                                              ],
                                              begin: Alignment.topLeft,
                                              end: Alignment.bottomRight,
                                            ),
                                            borderRadius:
                                                BorderRadius.circular(14),
                                            boxShadow: [
                                              BoxShadow(
                                                color: AppColors.primary
                                                    .withValues(alpha: 0.4),
                                                blurRadius: 16,
                                                offset: const Offset(0, 5),
                                              ),
                                            ],
                                          ),
                                          child: const Row(
                                            mainAxisAlignment:
                                                MainAxisAlignment.center,
                                            children: [
                                              Icon(Icons.play_arrow_rounded,
                                                  color: Colors.white,
                                                  size: 24),
                                              SizedBox(width: 6),
                                              Text(
                                                'Play All',
                                                style: TextStyle(
                                                  color: Colors.white,
                                                  fontWeight: FontWeight.w600,
                                                  fontSize: 14.5,
                                                ),
                                              ),
                                            ],
                                          ),
                                        ),
                                      ),
                                    ),
                                  ),
                                ),
                                const SizedBox(width: 12),
                                Expanded(
                                  child: Material(
                                    color: Colors.transparent,
                                    child: InkWell(
                                      borderRadius: BorderRadius.circular(14),
                                      onTap: tracks.isNotEmpty
                                          ? () {
                                              HapticFeedback.mediumImpact();
                                              Navigator.of(ctx).pop();
                                              final shuffled =
                                                  List<YoutubeTrack>.from(
                                                      tracks)
                                                    ..shuffle();
                                              audio.playTrack(
                                                  shuffled.first, shuffled);
                                            }
                                          : null,
                                      child: AnimatedOpacity(
                                        duration:
                                            const Duration(milliseconds: 200),
                                        opacity: tracks.isNotEmpty ? 1.0 : 0.45,
                                        child: Container(
                                          height: 48,
                                          decoration: BoxDecoration(
                                            color: Colors.white
                                                .withValues(alpha: 0.08),
                                            borderRadius:
                                                BorderRadius.circular(14),
                                            border: Border.all(
                                              color: Colors.white
                                                  .withValues(alpha: 0.14),
                                              width: 1,
                                            ),
                                          ),
                                          child: const Row(
                                            mainAxisAlignment:
                                                MainAxisAlignment.center,
                                            children: [
                                              Icon(Icons.shuffle_rounded,
                                                  color: Colors.white,
                                                  size: 20),
                                              SizedBox(width: 6),
                                              Text(
                                                'Shuffle',
                                                style: TextStyle(
                                                  color: Colors.white,
                                                  fontWeight: FontWeight.w600,
                                                  fontSize: 14.5,
                                                ),
                                              ),
                                            ],
                                          ),
                                        ),
                                      ),
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ),
                          const SizedBox(height: 18),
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
                                                    .withValues(alpha: 0.25),
                                                size: 40,
                                              ),
                                              const SizedBox(height: 10),
                                              Text(
                                                'No tracks available for this album.',
                                                textAlign: TextAlign.center,
                                                style: AppTextStyles.subtitle
                                                    .copyWith(
                                                  color: Colors.white
                                                      .withValues(alpha: 0.55),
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
                                          MediaQuery.of(ctx).padding.bottom +
                                              20,
                                        ),
                                        itemCount: tracks.length,
                                        separatorBuilder: (_, __) => Divider(
                                          color: Colors.white
                                              .withValues(alpha: 0.045),
                                          height: 1,
                                          indent: 52,
                                          endIndent: 12,
                                        ),
                                        itemBuilder: (_, i) {
                                          final track = tracks[i];
                                          final isPlayingThis =
                                              audio.currentTrack?.id ==
                                                  track.id;

                                          return Material(
                                            color: isPlayingThis
                                                ? AppColors.primary
                                                    .withValues(alpha: 0.14)
                                                : Colors.transparent,
                                            borderRadius:
                                                BorderRadius.circular(12),
                                            child: InkWell(
                                              borderRadius:
                                                  BorderRadius.circular(12),
                                              onTap: () {
                                                HapticFeedback.lightImpact();
                                                Navigator.of(ctx).pop();
                                                audio.playTrack(track, tracks);
                                              },
                                              child: Padding(
                                                padding:
                                                    const EdgeInsets.symmetric(
                                                  horizontal: 10,
                                                  vertical: 11,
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
                                                                        2, '0'),
                                                                style: TextStyle(
                                                                  color: Colors
                                                                      .white
                                                                      .withValues(
                                                                          alpha:
                                                                              0.38),
                                                                  fontWeight:
                                                                      FontWeight
                                                                          .w600,
                                                                  fontSize: 12.5,
                                                                ),
                                                              ),
                                                      ),
                                                    ),
                                                    const SizedBox(width: 12),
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
                                                            style: TextStyle(
                                                              color: isPlayingThis
                                                                  ? AppColors
                                                                      .primarySoft
                                                                  : Colors
                                                                      .white,
                                                              fontWeight:
                                                                  isPlayingThis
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
                                                            style: TextStyle(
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
                                                    const SizedBox(width: 10),
                                                    if (track.durationSeconds >
                                                        0)
                                                      Text(
                                                        '${track.durationSeconds ~/ 60}:${(track.durationSeconds % 60).toString().padLeft(2, '0')}',
                                                        style: TextStyle(
                                                          color: Colors.white
                                                              .withValues(
                                                                  alpha: 0.4),
                                                          fontSize: 12,
                                                        ),
                                                      ),
                                                    const SizedBox(width: 8),
                                                    Icon(
                                                      isPlayingThis &&
                                                              audio.isPlaying
                                                          ? Icons
                                                              .pause_circle_filled_rounded
                                                          : Icons
                                                              .play_circle_outline_rounded,
                                                      color: isPlayingThis
                                                          ? AppColors
                                                              .primarySoft
                                                          : Colors.white
                                                              .withValues(
                                                                  alpha: 0.6),
                                                      size: 26,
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
  }

  /// Animated pulse skeleton rows for the album tracklist modal
  Widget _buildTrackSkeletonList(ScrollController scrollController) {
    return AnimatedBuilder(
      animation: _shimmerController,
      builder: (context, _) {
        final alpha = 0.06 + (_shimmerController.value * 0.08);
        return ListView.builder(
          controller: scrollController,
          padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 14),
          itemCount: 7,
          itemBuilder: (_, __) => Padding(
            padding: const EdgeInsets.symmetric(vertical: 11),
            child: Row(
              children: [
                Container(
                  width: 24,
                  height: 14,
                  decoration: BoxDecoration(
                    color: Colors.white.withValues(alpha: alpha),
                    borderRadius: BorderRadius.circular(4),
                  ),
                ),
                const SizedBox(width: 16),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Container(
                        width: 170,
                        height: 13,
                        decoration: BoxDecoration(
                          color: Colors.white.withValues(alpha: alpha),
                          borderRadius: BorderRadius.circular(4),
                        ),
                      ),
                      const SizedBox(height: 6),
                      Container(
                        width: 105,
                        height: 10,
                        decoration: BoxDecoration(
                          color: Colors.white.withValues(alpha: alpha * 0.8),
                          borderRadius: BorderRadius.circular(4),
                        ),
                      ),
                    ],
                  ),
                ),
                Container(
                  width: 32,
                  height: 12,
                  decoration: BoxDecoration(
                    color: Colors.white.withValues(alpha: alpha * 0.8),
                    borderRadius: BorderRadius.circular(4),
                  ),
                ),
              ],
            ),
          ),
        );
      },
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

    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 6),
      child: Material(
        color: Colors.transparent,
        borderRadius: BorderRadius.circular(24),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: () => _openAlbumDetails(heroAlbum, audio),
          child: Container(
            height: 176,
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
                  color: Colors.black.withValues(alpha: 0.4),
                  blurRadius: 24,
                  offset: const Offset(0, 10),
                ),
              ],
            ),
            child: Stack(
              fit: StackFit.expand,
              children: [
                // Ambient blurred cover backdrop
                if (effectiveCover.isNotEmpty)
                  Opacity(
                    opacity: 0.42,
                    child: ImageFiltered(
                      imageFilter: ImageFilter.blur(sigmaX: 28, sigmaY: 28),
                      child: AppArtworkImage(
                        trackId: 'hero_bg_${heroAlbum.id}',
                        imageUrl: effectiveCover,
                        title: heroAlbum.title,
                        artist: heroAlbum.artist,
                        fit: BoxFit.cover,
                      ),
                    ),
                  ),

                // Smooth twilight gradient scrim for crisp readability
                Container(
                  decoration: BoxDecoration(
                    gradient: LinearGradient(
                      colors: [
                        const Color(0xFF151024).withValues(alpha: 0.65),
                        const Color(0xFF0E0B1A).withValues(alpha: 0.88),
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
                      // Album sleeve + subtle peeking vinyl disc
                      SizedBox(
                        width: 126,
                        height: 112,
                        child: Stack(
                          alignment: Alignment.centerLeft,
                          clipBehavior: Clip.none,
                          children: [
                            Positioned(
                              right: 0,
                              child: Container(
                                width: 98,
                                height: 98,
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
                              width: 108,
                              height: 108,
                              decoration: BoxDecoration(
                                borderRadius: BorderRadius.circular(16),
                                border: Border.all(
                                  color: Colors.white.withValues(alpha: 0.16),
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
                                  key: ValueKey('hero_spotlight_${heroAlbum.id}'),
                                  trackId: heroAlbum.id,
                                  imageUrl: effectiveCover,
                                  title: heroAlbum.title,
                                  artist: heroAlbum.artist,
                                  width: 108,
                                  height: 108,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(width: 16),

                      // Metadata & Clean Actions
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
                                color: AppColors.primarySoft,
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
                                fontSize: 17,
                                fontWeight: FontWeight.w700,
                                height: 1.2,
                                letterSpacing: -0.2,
                              ),
                            ),
                            const SizedBox(height: 3),
                            Text(
                              heroAlbum.artist,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: AppTextStyles.subtitle.copyWith(
                                color: Colors.white.withValues(alpha: 0.65),
                                fontSize: 12,
                              ),
                            ),
                            const SizedBox(height: 12),
                            Row(
                              children: [
                                Material(
                                  color: Colors.transparent,
                                  child: InkWell(
                                    borderRadius: BorderRadius.circular(999),
                                    onTap: () =>
                                        _quickPlayAlbum(heroAlbum, audio),
                                    child: Container(
                                      padding: const EdgeInsets.symmetric(
                                          horizontal: 15, vertical: 7),
                                      decoration: BoxDecoration(
                                        gradient: const LinearGradient(
                                          colors: [
                                            AppColors.primary,
                                            AppColors.swarvaViolet,
                                          ],
                                        ),
                                        borderRadius:
                                            BorderRadius.circular(999),
                                        boxShadow: [
                                          BoxShadow(
                                            color: AppColors.primary
                                                .withValues(alpha: 0.45),
                                            blurRadius: 12,
                                            offset: const Offset(0, 3),
                                          ),
                                        ],
                                      ),
                                      child: const Row(
                                        mainAxisSize: MainAxisSize.min,
                                        children: [
                                          Icon(Icons.play_arrow_rounded,
                                              color: Colors.white, size: 17),
                                          SizedBox(width: 4),
                                          Text(
                                            'Play',
                                            style: TextStyle(
                                              color: Colors.white,
                                              fontSize: 12.5,
                                              fontWeight: FontWeight.w600,
                                            ),
                                          ),
                                        ],
                                      ),
                                    ),
                                  ),
                                ),
                                const SizedBox(width: 8),
                                Material(
                                  color: Colors.transparent,
                                  child: InkWell(
                                    borderRadius: BorderRadius.circular(999),
                                    onTap: () =>
                                        _openAlbumDetails(heroAlbum, audio),
                                    child: Container(
                                      padding: const EdgeInsets.symmetric(
                                          horizontal: 13, vertical: 7),
                                      decoration: BoxDecoration(
                                        color: Colors.white
                                            .withValues(alpha: 0.1),
                                        borderRadius:
                                            BorderRadius.circular(999),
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

          return Material(
            color: Colors.transparent,
            child: InkWell(
              borderRadius: BorderRadius.circular(999),
              onTap: () => _onCategorySelected(i),
              child: AnimatedContainer(
                duration: const Duration(milliseconds: 220),
                curve: Curves.easeOutCubic,
                padding:
                    const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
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
                      color:
                          isSelected ? Colors.white : AppColors.textSecondary,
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
            ),
          );
        },
      ),
    );
  }

  /// Animated pulse shimmer skeleton cards displayed while loading
  Widget _buildSkeletonGrid(double cardWidth) {
    return AnimatedBuilder(
      animation: _shimmerController,
      builder: (context, _) {
        final alpha = 0.05 + (_shimmerController.value * 0.08);
        return GridView.builder(
          shrinkWrap: true,
          physics: const NeverScrollableScrollPhysics(),
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
          gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
            crossAxisCount: 2,
            crossAxisSpacing: 14,
            mainAxisSpacing: 18,
            childAspectRatio: cardWidth / (cardWidth + 56),
          ),
          itemCount: 6,
          itemBuilder: (_, __) {
            return Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Container(
                  height: cardWidth,
                  width: cardWidth,
                  decoration: BoxDecoration(
                    color: Colors.white.withValues(alpha: alpha),
                    borderRadius: BorderRadius.circular(18),
                  ),
                ),
                const SizedBox(height: 10),
                Container(
                  width: cardWidth * 0.72,
                  height: 12,
                  decoration: BoxDecoration(
                    color: Colors.white.withValues(alpha: alpha),
                    borderRadius: BorderRadius.circular(4),
                  ),
                ),
                const SizedBox(height: 6),
                Container(
                  width: cardWidth * 0.48,
                  height: 10,
                  decoration: BoxDecoration(
                    color: Colors.white.withValues(alpha: alpha * 0.8),
                    borderRadius: BorderRadius.circular(4),
                  ),
                ),
              ],
            );
          },
        );
      },
    );
  }

  /// Editorial Apple-Music / Spotify-inspired Album Card
  Widget _buildAlbumCard(
      BuildContext context, AlbumData album, double cardWidth) {
    final audio = context.read<AudioProvider>();
    final effectiveCover = album.coverUrl.trim().isNotEmpty
        ? album.coverUrl
        : (album.tracks.isNotEmpty ? album.tracks.first.thumbnailUrl : '');
    final subtitleText = album.isPersonalPlaylist
        ? '${album.trackCount} ${album.trackCount == 1 ? 'track' : 'tracks'} • Playlist'
        : (album.artist.isNotEmpty ? album.artist : 'Various Artists');

    return Material(
      color: Colors.transparent,
      child: InkWell(
        key: ValueKey('album_card_${album.id}'),
        borderRadius: BorderRadius.circular(18),
        onTap: () => _openAlbumDetails(album, audio),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // 1:1 Artwork with soft shadow & sleek floating play button
            Container(
              width: cardWidth,
              height: cardWidth,
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(18),
                border: Border.all(
                  color: Colors.white.withValues(alpha: 0.08),
                  width: 0.8,
                ),
                boxShadow: [
                  BoxShadow(
                    color: Colors.black.withValues(alpha: 0.35),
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
                    borderRadius: BorderRadius.circular(18),
                  ),

                  // Subtle bottom scrim for button contrast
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

                  // Badge only for personal playlists so catalog stays clean
                  if (album.isPersonalPlaylist)
                    Positioned(
                      top: 8,
                      left: 8,
                      child: Container(
                        padding: const EdgeInsets.symmetric(
                            horizontal: 8, vertical: 3),
                        decoration: BoxDecoration(
                          color: Colors.black.withValues(alpha: 0.55),
                          borderRadius: BorderRadius.circular(999),
                          border: Border.all(
                            color: Colors.white.withValues(alpha: 0.16),
                            width: 0.6,
                          ),
                        ),
                        child: const Text(
                          'PLAYLIST',
                          style: TextStyle(
                            color: Colors.white,
                            fontSize: 8.5,
                            fontWeight: FontWeight.w700,
                            letterSpacing: 0.7,
                          ),
                        ),
                      ),
                    ),

                  // Floating quick-play button
                  Positioned(
                    bottom: 8,
                    right: 8,
                    child: Material(
                      color: Colors.transparent,
                      child: InkWell(
                        customBorder: const CircleBorder(),
                        onTap: () => _quickPlayAlbum(album, audio),
                        child: Container(
                          width: 36,
                          height: 36,
                          decoration: BoxDecoration(
                            shape: BoxShape.circle,
                            color: AppColors.controlLight.withValues(alpha: 0.94),
                            boxShadow: [
                              BoxShadow(
                                color: Colors.black.withValues(alpha: 0.4),
                                blurRadius: 10,
                                offset: const Offset(0, 3),
                              ),
                            ],
                          ),
                          child: const Icon(
                            Icons.play_arrow_rounded,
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

            // Clean 2-line editorial metadata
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
    final audio = context.watch<AudioProvider>();
    final albums = _getAlbums(audio);
    final bottomInset =
        72.0 + 64.0 + MediaQuery.of(context).padding.bottom + 28.0;
    final AlbumData? heroAlbum = albums.isNotEmpty ? albums.first : null;
    final showHero =
        _filterQuery.isEmpty && heroAlbum != null && !_isLoadingDynamicAlbums;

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
                  style: const TextStyle(color: Colors.white, fontSize: 13.5),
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
                      borderSide: BorderSide(
                        color: Colors.white.withValues(alpha: 0.1),
                        width: 1,
                      ),
                    ),
                    enabledBorder: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(AppRadii.md),
                      borderSide: BorderSide(
                        color: Colors.white.withValues(alpha: 0.1),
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
                ),
              ),
              const SizedBox(height: 14),

              // Genre & Mood Filter Pills
              _buildCategoryPills(),

              // Featured Album Spotlight Hero
              if (showHero) _buildSpotlightHero(context, heroAlbum, audio),

              // Section Subheader
              Padding(
                padding: const EdgeInsets.fromLTRB(18, 16, 18, 6),
                child: Row(
                  children: [
                    Text(
                      _filterQuery.isNotEmpty
                          ? 'Search Results'
                          : _categories[_selectedCategoryIndex].query ==
                                  '__playlists__'
                              ? 'Your Collections'
                              : '${_categories[_selectedCategoryIndex].label} Albums',
                      style: AppTextStyles.sectionTitle.copyWith(
                        fontSize: 17,
                        letterSpacing: -0.2,
                      ),
                    ),
                    const Spacer(),
                    if (albums.isNotEmpty && !_isLoadingDynamicAlbums)
                      Text(
                        '${albums.length} ${albums.length == 1 ? 'record' : 'records'}',
                        style: AppTextStyles.meta.copyWith(
                          color: Colors.white.withValues(alpha: 0.45),
                          fontSize: 11.5,
                          letterSpacing: 0.2,
                        ),
                      ),
                  ],
                ),
              ),

              // Album Grid, Animated Skeleton, or Empty State
              LayoutBuilder(
                builder: (context, constraints) {
                  final double screenWidth = MediaQuery.of(context).size.width;
                  final double safeWidth = constraints.maxWidth.isFinite
                      ? constraints.maxWidth
                      : screenWidth;
                  final double cardWidth =
                      ((safeWidth - 46) / 2).clamp(120.0, 260.0);

                  if (_isLoadingDynamicAlbums && albums.isEmpty) {
                    return _buildSkeletonGrid(cardWidth);
                  }

                  if (albums.isEmpty) {
                    return _buildEmptyState();
                  }

                  final gridAlbums = (showHero && albums.length > 1)
                      ? albums.sublist(1)
                      : albums;

                  return GridView.builder(
                    shrinkWrap: true,
                    physics: const NeverScrollableScrollPhysics(),
                    padding:
                        const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                    gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
                      crossAxisCount: 2,
                      crossAxisSpacing: 14,
                      mainAxisSpacing: 18,
                      childAspectRatio: cardWidth / (cardWidth + 56),
                    ),
                    itemCount: gridAlbums.length,
                    itemBuilder: (context, index) {
                      final album = gridAlbums[index];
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
