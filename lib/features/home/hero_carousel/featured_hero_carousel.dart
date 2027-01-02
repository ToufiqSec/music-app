import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../../../theme/app_colors.dart';
import '../../../theme/app_motion.dart';
import '../../music/models/music_models.dart';
import 'featured_hero_selector.dart';
import 'hero_carousel_card.dart';

/// Swipeable, auto-advancing Featured Hero Slider for the SWARVA Home screen.
///
/// - Cycles through up to 10 featured tracks with smooth horizontal animation
///   every 2 seconds.
/// - Immediately pauses autoplay if the user manually swipes or taps a dot.
/// - Never auto-plays audio: playback starts strictly when Play or a card is tapped.
/// - All scroll/dot updates stay scoped inside this widget without rebuilding Home.
class FeaturedHeroCarousel extends StatefulWidget {
  final List<YoutubeTrack> items;
  final bool isLoading;
  final bool enableAutoPlay;
  final String? welcomeBannerAsset;
  final void Function(YoutubeTrack track, List<YoutubeTrack> queue) onPlayTrack;

  const FeaturedHeroCarousel({
    super.key,
    required this.items,
    required this.onPlayTrack,
    this.isLoading = false,
    this.enableAutoPlay = true,
    this.welcomeBannerAsset,
  });

  static const double viewportFraction = 0.85;
  static const Duration autoPlayInterval = Duration(seconds: 2);
  static const Duration autoPlayAnimationDuration = Duration(milliseconds: 520);
  static const Curve autoPlayCurve = Curves.easeInOutCubic;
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
  Timer? _autoPlayTimer;
  bool _isAutoPlayPaused = false;

  bool get _hasWelcomeSlide =>
      widget.welcomeBannerAsset != null &&
      widget.welcomeBannerAsset!.isNotEmpty &&
      _displayItems.isNotEmpty;

  int get _slideCount => _displayItems.length + (_hasWelcomeSlide ? 1 : 0);

  @override
  void initState() {
    super.initState();
    _displayItems = FeaturedHeroSelector.selectItems(widget.items);
    _pageController = PageController(
      viewportFraction: FeaturedHeroCarousel.viewportFraction,
      initialPage: 0,
    );
    _currentPageNotifier = ValueNotifier<int>(0);
    _syncAutoPlayTimer();
  }

  @override
  void didUpdateWidget(covariant FeaturedHeroCarousel oldWidget) {
    super.didUpdateWidget(oldWidget);
    final nextItems = FeaturedHeroSelector.selectItems(widget.items);
    final listChanged = !_sameTrackIds(_displayItems, nextItems);
    _displayItems = nextItems;

    if (listChanged && _slideCount > 0) {
      final safePage = _currentPageNotifier.value >= _slideCount ? 0 : _currentPageNotifier.value;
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

    if (!oldWidget.enableAutoPlay && widget.enableAutoPlay) {
      _isAutoPlayPaused = false;
    }
    _syncAutoPlayTimer();
  }

  bool _sameTrackIds(List<YoutubeTrack> a, List<YoutubeTrack> b) {
    if (a.length != b.length) return false;
    for (var i = 0; i < a.length; i++) {
      if (a[i].id != b[i].id) return false;
    }
    return true;
  }

  void _syncAutoPlayTimer() {
    final shouldRun =
        widget.enableAutoPlay && !_isAutoPlayPaused && _slideCount > 1;
    if (!shouldRun) {
      _autoPlayTimer?.cancel();
      _autoPlayTimer = null;
      return;
    }
    _autoPlayTimer ??= Timer.periodic(
      FeaturedHeroCarousel.autoPlayInterval,
      (_) => _advanceSlide(),
    );
  }

  void _advanceSlide() {
    if (!mounted ||
        _isAutoPlayPaused ||
        !_pageController.hasClients ||
        _slideCount <= 1) {
      return;
    }
    final nextPage = (_currentPageNotifier.value + 1) % _slideCount;
    _pageController.animateToPage(
      nextPage,
      duration: FeaturedHeroCarousel.autoPlayAnimationDuration,
      curve: FeaturedHeroCarousel.autoPlayCurve,
    );
  }

  void _pauseAutoPlay() {
    if (_isAutoPlayPaused) return;
    _isAutoPlayPaused = true;
    _autoPlayTimer?.cancel();
    _autoPlayTimer = null;
  }

  @override
  void dispose() {
    _autoPlayTimer?.cancel();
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
        final rawWidth = constraints.maxWidth.isFinite
            ? constraints.maxWidth
            : MediaQuery.of(context).size.width;
        final maxWidth = rawWidth.clamp(0.0, 760.0);
        final cardHeight = FeaturedHeroCarousel.computeCardHeight(maxWidth);

        if (_displayItems.isEmpty) {
          if (widget.isLoading) {
            return Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 760),
                child: _HeroCarouselLoadingSkeleton(
                  key: const ValueKey('hero_carousel_loading'),
                  height: cardHeight,
                  width: maxWidth,
                ),
              ),
            );
          }
          return const SizedBox.shrink(key: ValueKey('hero_carousel_empty'));
        }

        // Single-item case (no welcome slide): render cleanly centered
        if (_slideCount == 1) {
          final track = _displayItems.first;
          return Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 760),
              child: Column(
                key: const ValueKey('hero_carousel_single'),
                mainAxisSize: MainAxisSize.min,
                children: [
                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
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
              ),
            ),
          );
        }

        return Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 760),
            child: Column(
              key: const ValueKey('hero_carousel_multi'),
              mainAxisSize: MainAxisSize.min,
              children: [
                SizedBox(
                  height: cardHeight + 10,
                  child: NotificationListener<ScrollStartNotification>(
                    onNotification: (notification) {
                      // Only pause on genuine user drag, never on programmatic animateToPage.
                      if (notification.dragDetails != null) {
                        _pauseAutoPlay();
                      }
                      return false;
                    },
                    child: PageView.builder(
                      controller: _pageController,
                      physics: const PageScrollPhysics(),
                      itemCount: _slideCount,
                      onPageChanged: (index) {
                        if (_currentPageNotifier.value != index) {
                          _currentPageNotifier.value = index;
                        }
                      },
                      itemBuilder: (context, index) {
                        final isWelcome = _hasWelcomeSlide && index == 0;
                        final track = isWelcome
                            ? _displayItems.first
                            : _displayItems[_hasWelcomeSlide ? index - 1 : index];

                        final Widget cardWidget = isWelcome
                            ? SwarvaWelcomeHeroCard(
                                assetPath: widget.welcomeBannerAsset!,
                                height: cardHeight,
                                onPlay: () => _handlePlay(track),
                              )
                            : HeroCarouselCard(
                                key: ValueKey('hero_card_${track.id}'),
                                trackId: track.id,
                                title: track.title,
                                artist: track.artist,
                                imageUrl: track.thumbnailUrl,
                                height: cardHeight,
                                onPlay: () => _handlePlay(track),
                              );

                        return AnimatedBuilder(
                          animation: _pageController,
                          builder: (context, child) {
                            double page = _currentPageNotifier.value.toDouble();
                            if (_pageController.position.haveDimensions) {
                              page = _pageController.page ?? page;
                            }
                            final distance = (page - index).abs().clamp(0.0, 1.0);
                            final scale = 1.0 - (distance * 0.08);
                            final opacity = 1.0 - (distance * 0.28);

                            return Transform.scale(
                              scale: scale,
                              child: Opacity(
                                opacity: opacity,
                                child: child,
                              ),
                            );
                          },
                          child: Padding(
                            padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 5),
                            child: cardWidget,
                          ),
                        );
                      },
                    ),
                  ),
                ),
                const SizedBox(height: 8),
                _HeroPageIndicator(
                  count: _slideCount,
                  currentPageNotifier: _currentPageNotifier,
                  onDotTap: (index) {
                    _pauseAutoPlay();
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
            ),
          ),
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
                padding: const EdgeInsets.symmetric(horizontal: 3, vertical: 2),
                child: AnimatedContainer(
                  key: ValueKey('hero_dot_$index'),
                  duration: AppMotion.durationBase,
                  curve: AppMotion.curveStandard,
                  width: isActive ? 20 : 6.5,
                  height: 6.5,
                  decoration: BoxDecoration(
                    color: isActive
                        ? AppColors.swarvaSky
                        : const Color(0xFFBBD4EC),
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
    final cardWidth = (widget.width * FeaturedHeroCarousel.viewportFraction)
        .clamp(240.0, widget.width - 32);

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
                    border: Border.all(color: AppColors.cardBorder),
                    gradient: const LinearGradient(
                      colors: [Color(0xFFFFFFFF), Color(0xFFE0F2FE)],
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
        const SizedBox(height: 11),
      ],
    );
  }
}
