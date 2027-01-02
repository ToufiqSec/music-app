import 'dart:ui';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../features/music/models/music_models.dart';
import '../providers/audio_provider.dart';
import '../screens/now_playing_screen.dart';
import '../theme/app_colors.dart';
import '../theme/app_motion.dart';
import 'cascading_artwork.dart';

/// Frosted-white floating Docked Mini-Player matching the SWARVA reference UI.
/// Sky-blue top progress bar, black prev/next controls, and solid black Play/Pause circle.
class MiniPlayer extends StatelessWidget {
  const MiniPlayer({super.key});

  @override
  Widget build(BuildContext context) {
    final audioProvider = context.read<AudioProvider>();

    return Selector<AudioProvider, (YoutubeTrack?, bool, bool)>(
      selector: (_, ap) => (
        ap.currentTrack,
        ap.isPlaying,
        ap.isBuffering,
      ),
      builder: (context, data, child) {
        final (track, isPlaying, isBuffering) = data;

        if (track == null) {
          return const SizedBox.shrink();
        }

        return Padding(
          padding: const EdgeInsets.symmetric(horizontal: 14.0, vertical: 6.0),
          child: GestureDetector(
            onTap: () {
              Navigator.of(context).push(
                PageRouteBuilder(
                  pageBuilder: (context, animation, secondaryAnimation) =>
                      const NowPlayingScreen(),
                  transitionsBuilder:
                      (context, animation, secondaryAnimation, child) {
                    final curved = CurvedAnimation(
                      parent: animation,
                      curve: AppMotion.curveEmphasizedDecelerate,
                    );
                    return SlideTransition(
                      position: Tween<Offset>(
                        begin: const Offset(0, 1),
                        end: Offset.zero,
                      ).animate(curved),
                      child: child,
                    );
                  },
                ),
              );
            },
            child: ClipRRect(
              borderRadius: BorderRadius.circular(22),
              child: BackdropFilter(
                filter: ImageFilter.blur(sigmaX: 18, sigmaY: 18),
                child: Container(
                  height: 68,
                  decoration: BoxDecoration(
                    color: Colors.white.withValues(alpha: 0.96),
                    borderRadius: BorderRadius.circular(22),
                    boxShadow: const [
                      BoxShadow(
                        color: Color(0x1F0B3B66),
                        blurRadius: 20,
                        offset: Offset(0, 6),
                      ),
                      BoxShadow(
                        color: Color(0x140EA5E9),
                        blurRadius: 12,
                        spreadRadius: -2,
                      ),
                    ],
                    border: Border.all(
                      color: AppColors.cardBorder,
                      width: 1.2,
                    ),
                  ),
                  child: Stack(
                    children: [
                      // Sky-Blue Progress Bar Along Top
                      Positioned(
                        top: 0,
                        left: 0,
                        right: 0,
                        height: 3.0,
                        child: Selector<AudioProvider, double>(
                          selector: (_, ap) => (ap.duration.inMilliseconds > 0)
                              ? (ap.position.inMilliseconds / ap.duration.inMilliseconds).clamp(0.0, 1.0)
                              : 0.0,
                          builder: (_, progress, __) => LinearProgressIndicator(
                            value: progress,
                            backgroundColor: AppColors.swarvaSkyPale,
                            valueColor: const AlwaysStoppedAnimation<Color>(
                              AppColors.swarvaSky,
                            ),
                          ),
                        ),
                      ),

                      // Main Content Row
                      Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 10.0),
                        child: Row(
                          children: [
                            // Album Artwork Thumbnail
                            Hero(
                              tag: 'album_art_${track.id}',
                              child: ClipRRect(
                                borderRadius: BorderRadius.circular(12),
                                child: SizedBox(
                                  width: 48,
                                  height: 48,
                                  child: CascadingArtwork(
                                    key: ValueKey('mini_art_${track.id}_${track.thumbnailUrl}'),
                                    trackId: track.id,
                                    imageUrl: track.thumbnailUrl,
                                    title: track.title,
                                    artist: track.artist,
                                    width: 48,
                                    height: 48,
                                    borderRadius: BorderRadius.circular(12),
                                  ),
                                ),
                              ),
                            ),
                            const SizedBox(width: 10),

                            // Track Title & Artist
                            Expanded(
                              child: Column(
                                mainAxisAlignment: MainAxisAlignment.center,
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    track.title,
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: const TextStyle(
                                      color: AppColors.swarvaBlack,
                                      fontWeight: FontWeight.w700,
                                      fontSize: 13.5,
                                    ),
                                  ),
                                  const SizedBox(height: 2),
                                  Text(
                                    isBuffering ? 'Buffering audio...' : track.artist,
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: TextStyle(
                                      color: isBuffering
                                          ? AppColors.swarvaSkyDeep
                                          : AppColors.textSecondary,
                                      fontSize: 11.5,
                                      fontWeight: isBuffering ? FontWeight.w600 : FontWeight.w500,
                                    ),
                                  ),
                                ],
                              ),
                            ),

                            // Previous Track
                            IconButton(
                              visualDensity: VisualDensity.compact,
                              padding: EdgeInsets.zero,
                              constraints: const BoxConstraints(minWidth: 34, minHeight: 34),
                              tooltip: 'Previous',
                              icon: const Icon(
                                Icons.skip_previous_rounded,
                                color: AppColors.swarvaBlack,
                                size: 24,
                              ),
                              onPressed: () => audioProvider.playPrevious(),
                            ),
                            const SizedBox(width: 2),

                            // Solid Black Circular Play / Pause Button (matches reference)
                            GestureDetector(
                              onTap: () => audioProvider.togglePlayPause(),
                              child: Container(
                                width: 42,
                                height: 42,
                                decoration: const BoxDecoration(
                                  color: AppColors.swarvaBlack,
                                  shape: BoxShape.circle,
                                  boxShadow: [
                                    BoxShadow(
                                      color: Color(0x330B0F17),
                                      blurRadius: 10,
                                      offset: Offset(0, 3),
                                    ),
                                  ],
                                ),
                                child: Center(
                                  child: isBuffering
                                      ? const SizedBox(
                                          width: 19,
                                          height: 19,
                                          child: CircularProgressIndicator(
                                            strokeWidth: 2.2,
                                            valueColor: AlwaysStoppedAnimation<Color>(Colors.white),
                                          ),
                                        )
                                      : Icon(
                                          isPlaying ? Icons.pause_rounded : Icons.play_arrow_rounded,
                                          color: Colors.white,
                                          size: 25,
                                        ),
                                ),
                              ),
                            ),
                            const SizedBox(width: 2),

                            // Next Track
                            IconButton(
                              visualDensity: VisualDensity.compact,
                              padding: EdgeInsets.zero,
                              constraints: const BoxConstraints(minWidth: 34, minHeight: 34),
                              tooltip: 'Next',
                              icon: const Icon(
                                Icons.skip_next_rounded,
                                color: AppColors.swarvaBlack,
                                size: 24,
                              ),
                              onPressed: () => audioProvider.playNext(),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        );
      },
    );
  }
}
