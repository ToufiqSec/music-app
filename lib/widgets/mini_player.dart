import 'dart:ui';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../features/music/models/music_models.dart';
import '../providers/audio_provider.dart';
import '../screens/now_playing_screen.dart';
import '../theme/app_colors.dart';
import '../theme/app_motion.dart';
import 'cascading_artwork.dart';

/// Semi-translucent liquid frosted-glass Mini-Player matching the SWARVA sky-blue UI.
/// Features rich frosted blur, bright specular edge highlights, sky-blue top progress
/// glow, crisp black prev/next icons, and a solid black circular Play/Pause button.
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
            child: Container(
              height: 68,
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(22),
                boxShadow: const [
                  BoxShadow(
                    color: Color(0x300A3660),
                    blurRadius: 24,
                    offset: Offset(0, 10),
                  ),
                  BoxShadow(
                    color: Color(0x260EA5E9),
                    blurRadius: 16,
                    spreadRadius: -2,
                  ),
                ],
              ),
              child: ClipRRect(
                borderRadius: BorderRadius.circular(22),
                child: BackdropFilter(
                  filter: ImageFilter.blur(sigmaX: 24, sigmaY: 24),
                  child: Container(
                    decoration: BoxDecoration(
                      borderRadius: BorderRadius.circular(22),
                      gradient: LinearGradient(
                        begin: Alignment.topLeft,
                        end: Alignment.bottomRight,
                        colors: [
                          Colors.white.withValues(alpha: 0.44),
                          Colors.white.withValues(alpha: 0.24),
                        ],
                      ),
                      border: Border.all(
                        color: Colors.white.withValues(alpha: 0.80),
                        width: 1.25,
                      ),
                    ),
                    child: Stack(
                      children: [
                        // Soft top specular glass sheen
                        Positioned(
                          top: 0,
                          left: 18,
                          right: 18,
                          height: 1.2,
                          child: IgnorePointer(
                            child: DecoratedBox(
                              decoration: BoxDecoration(
                                gradient: LinearGradient(
                                  colors: [
                                    Colors.white.withValues(alpha: 0.0),
                                    Colors.white.withValues(alpha: 0.88),
                                    Colors.white.withValues(alpha: 0.0),
                                  ],
                                ),
                              ),
                            ),
                          ),
                        ),

                        // Glowing Sky-Blue Progress Bar Along Top Edge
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
                              backgroundColor: Colors.white.withValues(alpha: 0.30),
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
                              Hero(
                                tag: 'album_art_${track.id}',
                                child: Container(
                                  width: 48,
                                  height: 48,
                                  decoration: BoxDecoration(
                                    borderRadius: BorderRadius.circular(12),
                                    border: Border.all(
                                      color: Colors.white.withValues(alpha: 0.65),
                                      width: 0.9,
                                    ),
                                    boxShadow: const [
                                      BoxShadow(
                                        color: Color(0x2E0B0F17),
                                        blurRadius: 10,
                                        offset: Offset(0, 3),
                                      ),
                                    ],
                                  ),
                                  child: ClipRRect(
                                    borderRadius: BorderRadius.circular(11),
                                    child: CascadingArtwork(
                                      key: ValueKey('mini_art_${track.id}_${track.thumbnailUrl}'),
                                      trackId: track.id,
                                      imageUrl: track.thumbnailUrl,
                                      title: track.title,
                                      artist: track.artist,
                                      width: 48,
                                      height: 48,
                                      borderRadius: BorderRadius.circular(11),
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
                                            : const Color(0xFF334155),
                                        fontSize: 11.5,
                                        fontWeight: isBuffering ? FontWeight.w600 : FontWeight.w500,
                                      ),
                                    ),
                                  ],
                                ),
                              ),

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

                              // Solid Black Circular Play / Pause Button with deep elevation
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
                                        color: Color(0x450B0F17),
                                        blurRadius: 12,
                                        offset: Offset(0, 4),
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
          ),
        );
      },
    );
  }
}
