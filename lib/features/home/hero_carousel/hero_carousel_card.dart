import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';
import '../../../core/services/artwork_resolver.dart';
import '../../../theme/app_colors.dart';
import '../../../theme/app_shadows.dart';
import '../../../theme/app_text_styles.dart';
import 'featured_hero_selector.dart';

/// A single full-bleed rounded card inside the Featured Hero Carousel.
class HeroCarouselCard extends StatelessWidget {
  final String trackId;
  final String title;
  final String artist;
  final String imageUrl;
  final double height;
  final VoidCallback onPlay;

  const HeroCarouselCard({
    super.key,
    required this.trackId,
    required this.title,
    required this.artist,
    required this.imageUrl,
    required this.height,
    required this.onPlay,
  });

  static const BorderRadius _cardRadius = BorderRadius.all(Radius.circular(22));

  @override
  Widget build(BuildContext context) {
    final displayTitle = FeaturedHeroSelector.cleanTitle(title);
    final displayArtist = artist.trim().isNotEmpty ? artist.trim() : 'Unknown Artist';
    final resolvedUrl = ArtworkResolver.resolveArtwork(imageUrl);

    return Semantics(
      button: true,
      label: 'Play $displayTitle by $displayArtist',
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          onTap: onPlay,
          borderRadius: _cardRadius,
          child: Container(
            height: height,
            decoration: BoxDecoration(
              color: AppColors.surface1,
              borderRadius: _cardRadius,
              border: Border.all(
                color: Colors.white.withValues(alpha: 0.14),
                width: 1,
              ),
              boxShadow: const [
                AppShadows.shadowSoft,
                BoxShadow(
                  color: Color(0x66000000),
                  blurRadius: 18,
                  offset: Offset(0, 8),
                ),
              ],
            ),
            child: ClipRRect(
              borderRadius: _cardRadius,
              child: Stack(
                fit: StackFit.expand,
                children: [
                  _HeroCoverImage(
                    key: ValueKey('hero_cover_${trackId}_$resolvedUrl'),
                    trackId: trackId,
                    imageUrl: resolvedUrl,
                    title: displayTitle,
                  ),

                  // Bottom dark scrim gradient so title/artist stay legible over any cover
                  const DecoratedBox(
                    decoration: BoxDecoration(
                      gradient: LinearGradient(
                        begin: Alignment.topCenter,
                        end: Alignment.bottomCenter,
                        colors: [
                          Color(0x14000000),
                          Color(0x590B0A12),
                          Color(0xEB0B0A12),
                        ],
                        stops: [0.0, 0.48, 1.0],
                      ),
                    ),
                  ),

                  // Subtle top specular highlight
                  Positioned(
                    top: 0,
                    left: 0,
                    right: 0,
                    height: 1,
                    child: DecoratedBox(
                      decoration: BoxDecoration(
                        gradient: LinearGradient(
                          colors: [
                            Colors.white.withValues(alpha: 0.0),
                            Colors.white.withValues(alpha: 0.38),
                            Colors.white.withValues(alpha: 0.0),
                          ],
                        ),
                      ),
                    ),
                  ),

                  // Song metadata + round Play button
                  Padding(
                    padding: const EdgeInsets.fromLTRB(16, 14, 14, 14),
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.end,
                      children: [
                        Expanded(
                          child: Column(
                            mainAxisSize: MainAxisSize.min,
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                displayTitle,
                                maxLines: 2,
                                overflow: TextOverflow.ellipsis,
                                style: AppTextStyles.h2.copyWith(
                                  fontSize: 19,
                                  fontWeight: FontWeight.w800,
                                  height: 1.18,
                                  color: Colors.white,
                                  letterSpacing: -0.25,
                                ),
                              ),
                              const SizedBox(height: 4),
                              Text(
                                displayArtist,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: AppTextStyles.subtitle.copyWith(
                                  color: AppColors.textSecondary,
                                  fontSize: 12.5,
                                  fontWeight: FontWeight.w500,
                                ),
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(width: 12),
                        _HeroPlayButton(onPressed: onPlay),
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
  }
}

class _HeroPlayButton extends StatelessWidget {
  final VoidCallback onPressed;

  const _HeroPlayButton({required this.onPressed});

  @override
  Widget build(BuildContext context) {
    return Material(
      color: Colors.transparent,
      shape: const CircleBorder(),
      child: InkWell(
        key: const ValueKey('hero_card_play_button'),
        onTap: onPressed,
        customBorder: const CircleBorder(),
        child: Ink(
          width: 46,
          height: 46,
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            gradient: const LinearGradient(
              colors: [
                AppColors.pinkAccent,
                AppColors.primary,
              ],
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
            ),
            boxShadow: [
              BoxShadow(
                color: AppColors.primary.withValues(alpha: 0.45),
                blurRadius: 14,
                offset: const Offset(0, 4),
              ),
            ],
          ),
          child: const Center(
            child: Icon(
              Icons.play_arrow_rounded,
              color: Colors.white,
              size: 28,
            ),
          ),
        ),
      ),
    );
  }
}

/// Strict trackId-keyed artwork loader with YouTube/JioSaavn quality fallback chain
/// and a neutral first-letter placeholder when artwork is missing or fails to load.
class _HeroCoverImage extends StatefulWidget {
  final String trackId;
  final String imageUrl;
  final String title;

  const _HeroCoverImage({
    super.key,
    required this.trackId,
    required this.imageUrl,
    required this.title,
  });

  @override
  State<_HeroCoverImage> createState() => _HeroCoverImageState();
}

class _HeroCoverImageState extends State<_HeroCoverImage> {
  String _boundKey = '';
  int _fallbackIndex = 0;
  late List<String> _candidates;

  @override
  void initState() {
    super.initState();
    _boundKey = '${widget.trackId}_${widget.imageUrl}';
    _candidates = _buildCandidates(widget.trackId, widget.imageUrl);
  }

  @override
  void didUpdateWidget(covariant _HeroCoverImage oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.trackId != widget.trackId ||
        oldWidget.imageUrl != widget.imageUrl ||
        oldWidget.title != widget.title) {
      _boundKey = '${widget.trackId}_${widget.imageUrl}';
      _fallbackIndex = 0;
      _candidates = _buildCandidates(widget.trackId, widget.imageUrl);
    }
  }

  List<String> _buildCandidates(String trackId, String originalUrl) {
    final original = originalUrl.trim();
    final list = <String>[];

    if (original.isNotEmpty) {
      final ytMatch = RegExp(
        r'(?:i\.ytimg\.com/vi/|youtube\.com/vi/)([a-zA-Z0-9_-]{11})',
      ).firstMatch(original);

      if (ytMatch != null) {
        final videoId = ytMatch.group(1)!;
        for (final tier in [
          'https://i.ytimg.com/vi/$videoId/hqdefault.jpg',
          'https://i.ytimg.com/vi/$videoId/mqdefault.jpg',
          'https://i.ytimg.com/vi/$videoId/default.jpg',
        ]) {
          if (!list.contains(tier)) list.add(tier);
        }
      } else {
        list.add(original);
        if (original.contains('saavncdn.com') && original.contains('500x500')) {
          final smaller = original.replaceAll('500x500', '150x150');
          if (!list.contains(smaller)) list.add(smaller);
        }
      }
    } else if (RegExp(r'^[a-zA-Z0-9_-]{11}$').hasMatch(trackId)) {
      list.add('https://i.ytimg.com/vi/$trackId/hqdefault.jpg');
      list.add('https://i.ytimg.com/vi/$trackId/mqdefault.jpg');
      list.add('https://i.ytimg.com/vi/$trackId/default.jpg');
    }

    return list;
  }

  Widget _buildInitialPlaceholder() {
    final initial = FeaturedHeroSelector.titleInitial(widget.title);
    return Container(
      key: ValueKey('hero_placeholder_${widget.trackId}'),
      decoration: const BoxDecoration(
        color: AppColors.surface2,
        gradient: LinearGradient(
          colors: [AppColors.surface3, AppColors.surface1],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
      ),
      alignment: Alignment.center,
      child: Text(
        initial,
        style: AppTextStyles.displayTitle.copyWith(
          fontSize: 56,
          fontWeight: FontWeight.w700,
          color: AppColors.primarySoft.withValues(alpha: 0.7),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    if (_candidates.isEmpty || _fallbackIndex >= _candidates.length) {
      return _buildInitialPlaceholder();
    }

    final currentUrl = _candidates[_fallbackIndex];
    final activeBoundKey = _boundKey;
    final urlHash = currentUrl.hashCode.toUnsigned(32).toRadixString(16);
    final cacheKey = 'hero_track:${widget.trackId}_${urlHash}_$_fallbackIndex';

    return CachedNetworkImage(
      key: ValueKey('hero_cni_${widget.trackId}_${urlHash}_$_fallbackIndex'),
      imageUrl: currentUrl,
      cacheKey: cacheKey,
      fit: BoxFit.cover,
      memCacheWidth: 800,
      memCacheHeight: 500,
      maxWidthDiskCache: 800,
      maxHeightDiskCache: 500,
      placeholder: (_, __) => _buildInitialPlaceholder(),
      imageBuilder: (context, imageProvider) {
        if (_boundKey != activeBoundKey) {
          return _buildInitialPlaceholder();
        }
        return Image(
          image: imageProvider,
          fit: BoxFit.cover,
        );
      },
      errorWidget: (context, url, error) {
        WidgetsBinding.instance.addPostFrameCallback((_) {
          if (mounted &&
              _boundKey == activeBoundKey &&
              _fallbackIndex < _candidates.length) {
            setState(() => _fallbackIndex++);
          }
        });
        return _buildInitialPlaceholder();
      },
    );
  }
}
