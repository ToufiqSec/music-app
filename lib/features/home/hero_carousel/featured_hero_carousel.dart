import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../../../theme/app_colors.dart';
import '../../../theme/app_motion.dart';
import '../../music/models/music_models.dart';
import 'featured_hero_selector.dart';
import 'hero_carousel_card.dart';

/// Swipeable Featured Hero Carousel for the Home screen.
///
/// Uses a [PageView] with `viewportFraction = 0.85` so neighbouring cards peek
/// in at the edges slightly scaled down and dimmed, while all scroll/dot
/// updates remain strictly scoped inside this widget without rebuilding Home.
class FeaturedHeroCarousel extends StatefulWidget {
  final List<YoutubeTrack> items;
  final bool isLoading;
  final void Function(YoutubeTrack track, List<YoutubeTrack> queue) onPlayTrack;

  const FeaturedHeroCarousel({
    super.key,
    required this.items,
    required this.onPlayTrack,
    this.isLoading = false,
  });

  static const double viewportFraction = 0.85;
  static const double _minCardHeight = 188.0;
  static const double _maxCardHeight = 300.0;
  static const double _heightWidthRatio = 0.58;

  /// Computes a responsive card height (~58% of screen width) with safe bounds.
  static double computeCardHeight(double availableWidth) {
    final safeWidth = availableWidth.isFinite && availableWidth > 0
        ? availableWidth
        : 360.0;
    return (safeWidth * _heightWidthRatio).clamp(_minCardHeight, _maxCardHeight);
  }

  @override
  State<FeaturedHeroCarousel> createState() => _FeaturedHeroCarouselState();
}

class _FeaturedHeroCarouselState extends State<FeaturedHeroCarousel> {
  late final PageController _pageController;
  late final ValueNotifier<int> _currentPageNotifier;
  late List<YoutubeTrack> _displayItems;

  @override
  void initState() {
    super.initState();
    _displayItems = FeaturedHeroSelector.selectItems(widget.items);
    _pageController = PageController(
      viewportFraction: FeaturedHeroCarousel.viewportFraction,
      initialPage: 0,
    );
    _currentPageNotifier = ValueNotifier<int>(0);
  }

  @override
  void didUpdateWidget(covariant FeaturedHeroCarousel oldWidget) {
    super.didUpdateWidget(oldWidget);
    final nextItems = FeaturedHeroSelector.selectItems(widget.items);
    final listChanged = !_sameTrackIds(_displayItems, nextItems);
    _displayItems = nextItems;

    if (listChanged && _displayItems.isNotEmpty) {
      final safePage = _currentPageNotifier.value >= _displayItems.length ? 0 : _currentPageNotifier.value;
      if (_currentPageNotifier.value != safePage) {
        _currentPageNotifier.value = safePage;
      }
      if (_pageController.hasClients && _currentPageNotifier.value == 0) {
        WidgetsBinding.instance.addPostFrameCallback((_) {
          if (mounted && _pageController.hasClients) {
            _pageController.jumpToPage(0);
          }
        });
      }
    }
  }

  bool _sameTrackIds(List<YoutubeTrack> a, List<YoutubeTrack> b) {
    if (a.length != b.length) return false;
    for (var i = 0; i < a.length; i++) {
      if (a[i].id != b[i].id) return false;
    }
    return true;
  }

  @override
  void dispose() {
    _pageController.dispose();
    _currentPageNotifier.dispose();
    super.dispose();
  }

  void _handlePlay(YoutubeTrack track) {
    HapticFeedback.lightImpact();
    widget.onPlayTrack(track, widget.items);
  }

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final maxWidth = constraints.maxWidth.isFinite
            ? constraints.maxWidth
            : MediaQuery.of(context).size.width;
        final cardHeight = FeaturedHeroCarousel.computeCardHeight(maxWidth);

        if (_displayItems.isEmpty) {
          if (widget.isLoading) {
            return _HeroCarouselLoadingSkeleton(
              key: const ValueKey('hero_carousel_loading'),
              height: cardHeight,
              width: maxWidth,
            );
          }
          return const SizedBox.shrink(key: ValueKey('hero_carousel_empty'));
        }

        // Single-item case: keep centered without empty edge peeking or scroll jitter
        if (_displayItems.length == 1) {
          final track = _displayItems.first;
          return Column(
            key: const ValueKey('hero_carousel_single'),
            mainAxisSize: MainAxisSize.min,
            children: [
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 16),
                child: HeroCarouselCard(
                  key: ValueKey('hero_card_${track.id}'),
                  trackId: track.id,
                  title: track.title,
                  artist: track.artist,
                  imageUrl: track.thumbnailUrl,
                  height: cardHeight,
                  onPlay: () => _handlePlay(track),
                ),
              ),
            ],
          );
        }

        return Column(
          key: const ValueKey('hero_carousel_multi'),
          mainAxisSize: MainAxisSize.min,
          children: [
            SizedBox(
              height: cardHeight,
              child: PageView.builder(
                controller: _pageController,
                physics: const PageScrollPhysics(),
                itemCount: _displayItems.length,
                onPageChanged: (index) {
                  if (_currentPageNotifier.value != index) {
                    _currentPageNotifier.value = index;
                  }
                },
                itemBuilder: (context, index) {
                  final track = _displayItems[index];
                  return AnimatedBuilder(
                    animation: _pageController,
                    builder: (context, child) {
                      double page = _currentPageNotifier.value.toDouble();
                      if (_pageController.position.haveDimensions) {
                        page = _pageController.page ?? page;
                      }
                      final distance = (page - index).abs().clamp(0.0, 1.0);
                      final scale = 1.0 - (distance * 0.09);
                      final opacity = 1.0 - (distance * 0.32);

                      return Transform.scale(
                        scale: scale,
                        child: Opacity(
                          opacity: opacity,
                          child: child,
                        ),
                      );
                    },
                    child: Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 6),
                      child: HeroCarouselCard(
                        key: ValueKey('hero_card_${track.id}'),
                        trackId: track.id,
                        title: track.title,
                        artist: track.artist,
                        imageUrl: track.thumbnailUrl,
                        height: cardHeight,
                        onPlay: () => _handlePlay(track),
                      ),
                    ),
                  );
                },
              ),
            ),
            const SizedBox(height: 12),
            _HeroPageIndicator(
              count: _displayItems.length,
              currentPageNotifier: _currentPageNotifier,
              onDotTap: (index) {
                if (_pageController.hasClients) {
                  _pageController.animateToPage(
                    index,
                    duration: AppMotion.durationMedium,
                    curve: AppMotion.curveStandard,
                  );
                }
              },
            ),
          ],
        );
      },
    );
  }
}

class _HeroPageIndicator extends StatelessWidget {
  final int count;
  final ValueNotifier<int> currentPageNotifier;
  final ValueChanged<int> onDotTap;

  const _HeroPageIndicator({
    required this.count,
    required this.currentPageNotifier,
    required this.onDotTap,
  });

  @override
  Widget build(BuildContext context) {
    return ValueListenableBuilder<int>(
      valueListenable: currentPageNotifier,
      builder: (context, activeIndex, _) {
        return Row(
          key: const ValueKey('hero_page_indicator'),
          mainAxisAlignment: MainAxisAlignment.center,
          children: List.generate(count, (index) {
            final isActive = index == activeIndex;
            return GestureDetector(
              onTap: () => onDotTap(index),
              behavior: HitTestBehavior.opaque,
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 2),
                child: AnimatedContainer(
                  key: ValueKey('hero_dot_$index'),
                  duration: AppMotion.durationBase,
                  curve: AppMotion.curveStandard,
                  width: isActive ? 22 : 7,
                  height: 7,
                  decoration: BoxDecoration(
                    color: isActive
                        ? AppColors.primarySoft
                        : Colors.white.withValues(alpha: 0.28),
                    borderRadius: BorderRadius.circular(999),
                  ),
                ),
              ),
            );
          }),
        );
      },
    );
  }
}

/// Same-height shimmer placeholder card preventing layout jumps while loading.
class _HeroCarouselLoadingSkeleton extends StatefulWidget {
  final double height;
  final double width;

  const _HeroCarouselLoadingSkeleton({
    super.key,
    required this.height,
    required this.width,
  });

  @override
  State<_HeroCarouselLoadingSkeleton> createState() =>
      _HeroCarouselLoadingSkeletonState();
}

class _HeroCarouselLoadingSkeletonState
    extends State<_HeroCarouselLoadingSkeleton>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1100),
    )..repeat(reverse: true);
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final cardWidth =
        (widget.width * FeaturedHeroCarousel.viewportFraction).clamp(240.0, widget.width - 32);

    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Center(
          child: AnimatedBuilder(
            animation: _controller,
            builder: (context, _) {
              final shimmerAlpha = 0.55 + (_controller.value * 0.35);
              return Opacity(
                opacity: shimmerAlpha,
                child: Container(
                  width: cardWidth,
                  height: widget.height,
                  decoration: BoxDecoration(
                    color: AppColors.surface1,
                    borderRadius: BorderRadius.circular(22),
                    border: Border.all(
                      color: Colors.white.withValues(alpha: 0.08),
                    ),
                    gradient: const LinearGradient(
                      colors: [AppColors.surface2, AppColors.surface1],
                      begin: Alignment.topLeft,
                      end: Alignment.bottomRight,
                    ),
                  ),
                  padding: const EdgeInsets.fromLTRB(16, 14, 14, 14),
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.end,
                    children: [
                      Expanded(
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Container(
                              width: cardWidth * 0.56,
                              height: 18,
                              decoration: BoxDecoration(
                                color: AppColors.surface3,
                                borderRadius: BorderRadius.circular(6),
                              ),
                            ),
                            const SizedBox(height: 8),
                            Container(
                              width: cardWidth * 0.36,
                              height: 12,
                              decoration: BoxDecoration(
                                color: AppColors.surface3.withValues(alpha: 0.7),
                                borderRadius: BorderRadius.circular(5),
                              ),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(width: 12),
                      Container(
                        width: 46,
                        height: 46,
                        decoration: const BoxDecoration(
                          shape: BoxShape.circle,
                          color: AppColors.surface3,
                        ),
                      ),
                    ],
                  ),
                ),
              );
            },
          ),
        ),
        const SizedBox(height: 12),
        // Reserve identical height to page indicator row so loading -> loaded never jumps
        const SizedBox(height: 11),
      ],
    );
  }
}
