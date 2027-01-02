import 'dart:ui';
import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';
import '../../../core/services/artwork_resolver.dart';
import '../../../theme/app_colors.dart';
import '../../../theme/app_text_styles.dart';
import 'featured_hero_selector.dart';

/// A single full-bleed rounded card inside the SWARVA Featured Hero Slider.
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
                color: AppColors.cardBorder,
                width: 1.1,
              ),
              boxShadow: const [
                BoxShadow(
                  color: Color(0x240B3B66),
                  blurRadius: 20,
                  offset: Offset(0, 8),
                ),
                BoxShadow(
                  color: Color(0x140EA5E9),
                  blurRadius: 12,
                  offset: Offset(0, 2),
                ),
              ],
            ),
            child: ClipRRect(
              borderRadius: const BorderRadius.all(Radius.circular(21)),
              child: Stack(
                fit: StackFit.expand,
                children: [
                  _HeroCoverImage(
                    key: ValueKey('hero_cover_${trackId}_$resolvedUrl'),
                    trackId: trackId,
                    imageUrl: resolvedUrl,
                    title: displayTitle,
                  ),

                  // Refined bottom scrim gradient so title & artist stay crisp over busy covers
                  const DecoratedBox(
                    decoration: BoxDecoration(
                      gradient: LinearGradient(
                        begin: Alignment.topCenter,
                        end: Alignment.bottomCenter,
                        colors: [
                          Color(0x180B0F17),
                          Color(0x0A0B0F17),
                          Color(0x8A0B0F17),
                          Color(0xF00B0F17),
                        ],
                        stops: [0.0, 0.34, 0.66, 1.0],
                      ),
                    ),
                  ),

                  // Refined translucent glass FEATURED pill inset safely inside upper-left corner
                  Positioned(
                    top: 12,
                    left: 12,
                    child: ClipRRect(
                      key: const ValueKey('hero_featured_badge'),
                      borderRadius: BorderRadius.circular(999),
                      child: BackdropFilter(
                        filter: ImageFilter.blur(sigmaX: 10, sigmaY: 10),
                        child: Container(
                          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                          decoration: BoxDecoration(
                            color: const Color(0x990B0F17),
                            borderRadius: BorderRadius.circular(999),
                            border: Border.all(
                              color: Colors.white.withValues(alpha: 0.24),
                              width: 0.9,
                            ),
                            boxShadow: const [
                              BoxShadow(
                                color: Color(0x33000000),
                                blurRadius: 8,
                                offset: Offset(0, 2),
                              ),
                            ],
                          ),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            crossAxisAlignment: CrossAxisAlignment.center,
                            children: [
                              Container(
                                width: 6,
                                height: 6,
                                decoration: const BoxDecoration(
                                  color: AppColors.swarvaSkyLight,
                                  shape: BoxShape.circle,
                                ),
                              ),
                              const SizedBox(width: 6),
                              const Text(
                                'FEATURED',
                                style: TextStyle(
                                  color: Colors.white,
                                  fontSize: 9.5,
                                  fontWeight: FontWeight.w700,
                                  letterSpacing: 0.9,
                                  height: 1.0,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                  ),

                  // Song metadata + sleek black Play Now button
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
                                  height: 1.16,
                                  color: Colors.white,
                                  letterSpacing: -0.2,
                                ),
                              ),
                              const SizedBox(height: 3),
                              Text(
                                displayArtist,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: AppTextStyles.subtitle.copyWith(
                                  color: const Color(0xFFD5E4F2),
                                  fontSize: 12,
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

/// Welcome banner slide matching the SWARVA white, sky-blue & black reference mockup.
/// Strictly for the dedicated welcome slide (never used as missing-track artwork).
class SwarvaWelcomeHeroCard extends StatelessWidget {
  final String assetPath;
  final double height;
  final VoidCallback onPlay;

  const SwarvaWelcomeHeroCard({
    super.key,
    required this.assetPath,
    required this.height,
    required this.onPlay,
  });

  static const BorderRadius _cardRadius = BorderRadius.all(Radius.circular(22));

  @override
  Widget build(BuildContext context) {
    return Material(
      color: Colors.transparent,
      child: InkWell(
        key: const ValueKey('hero_welcome_card'),
        onTap: onPlay,
        borderRadius: _cardRadius,
        child: Container(
          height: height,
          decoration: BoxDecoration(
            color: const Color(0xFFF0F7FE),
            borderRadius: _cardRadius,
            border: Border.all(
              color: AppColors.cardBorder,
              width: 1.2,
            ),
            boxShadow: const [
              BoxShadow(
                color: Color(0x240EA5E9),
                blurRadius: 20,
                offset: Offset(0, 8),
              ),
            ],
          ),
          child: ClipRRect(
            borderRadius: const BorderRadius.all(Radius.circular(21)),
            child: Stack(
              fit: StackFit.expand,
              children: [
                Image.asset(
                  assetPath,
                  fit: BoxFit.cover,
                  alignment: Alignment.centerRight,
                  errorBuilder: (_, __, ___) => const DecoratedBox(
                    decoration: BoxDecoration(
                      gradient: LinearGradient(
                        colors: [Color(0xFFFFFFFF), Color(0xFFD6EEFF)],
                        begin: Alignment.topLeft,
                        end: Alignment.bottomRight,
                      ),
                    ),
                  ),
                ),
                // Soft left ice-white fade so black headline stays razor sharp
                const DecoratedBox(
                  decoration: BoxDecoration(
                    gradient: LinearGradient(
                      begin: Alignment.centerLeft,
                      end: Alignment.centerRight,
                      colors: [
                        Color(0xF5FFFFFF),
                        Color(0xCCFFFFFF),
                        Color(0x14FFFFFF),
                      ],
                      stops: [0.0, 0.44, 0.78],
                    ),
                  ),
                ),
                Padding(
                  padding: const EdgeInsets.fromLTRB(18, 16, 16, 16),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      const Text(
                        'WELCOME TO SWARVA',
                        style: TextStyle(
                          color: AppColors.swarvaSkyDeep,
                          fontSize: 10.5,
                          fontWeight: FontWeight.w800,
                          letterSpacing: 1.4,
                        ),
                      ),
                      const SizedBox(height: 6),
                      RichText(
                        maxLines: 2,
                        text: TextSpan(
                          style: AppTextStyles.h2.copyWith(
                            fontSize: 21,
                            fontWeight: FontWeight.w800,
                            height: 1.15,
                            color: AppColors.swarvaBlack,
                          ),
                          children: const [
                            TextSpan(text: 'Feel the '),
                            TextSpan(
                              text: 'Music',
                              style: TextStyle(color: AppColors.swarvaSky),
                            ),
                            TextSpan(text: '\nLike Never Before'),
                          ],
                        ),
                      ),
                      const SizedBox(height: 14),
                      _HeroPlayButton(
                        onPressed: onPlay,
                        label: 'Play Now',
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
}

class _HeroPlayButton extends StatelessWidget {
  final VoidCallback onPressed;
  final String? label;

  const _HeroPlayButton({
    required this.onPressed,
    this.label,
  });

  @override
  Widget build(BuildContext context) {
    final isPill = label != null && label!.isNotEmpty;

    return Material(
      color: Colors.transparent,
      borderRadius: BorderRadius.circular(999),
      child: InkWell(
        key: const ValueKey('hero_card_play_button'),
        onTap: onPressed,
        borderRadius: BorderRadius.circular(999),
        child: Ink(
          padding: isPill
              ? const EdgeInsets.symmetric(horizontal: 18, vertical: 10)
              : null,
          width: isPill ? null : 46,
          height: isPill ? null : 46,
          decoration: BoxDecoration(
            color: isPill ? AppColors.swarvaBlack : Colors.white,
            borderRadius: BorderRadius.circular(999),
            boxShadow: const [
              BoxShadow(
                color: Color(0x3D0B0F17),
                blurRadius: 12,
                offset: Offset(0, 4),
              ),
            ],
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Padding(
                padding: EdgeInsets.only(left: isPill ? 0 : 2.0),
                child: Icon(
                  Icons.play_arrow_rounded,
                  color: isPill ? Colors.white : AppColors.swarvaBlack,
                  size: isPill ? 18 : 28,
                ),
              ),
              if (isPill) ...[
                const SizedBox(width: 4),
                Text(
                  label!,
                  style: const TextStyle(
                    color: Colors.white,
                    fontSize: 13,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ],
            ],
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
          colors: [Color(0xFFE0F2FE), Color(0xFFBAE6FD)],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
      ),
      alignment: Alignment.center,
      child: Text(
        initial,
        style: AppTextStyles.displayTitle.copyWith(
          fontSize: 56,
          fontWeight: FontWeight.w800,
          color: AppColors.swarvaBlack.withValues(alpha: 0.45),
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
