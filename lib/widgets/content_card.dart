import 'package:flutter/material.dart';
import '../theme/app_colors.dart';
import '../theme/app_spacing.dart';
import 'cascading_artwork.dart';
import 'pressable_card.dart';

/// Premium rounded cover card matching the SWARVA reference UI:
/// full-bleed art, dark bottom gradient, crisp white title/subtitle, and solid white play button.
class ContentCard extends StatefulWidget {
  final String? trackId;
  final String title;
  final String subtitle;
  final String? imageUrl;
  final double? width;
  final double? height;
  final VoidCallback onTap;

  const ContentCard({
    super.key,
    this.trackId,
    required this.title,
    required this.subtitle,
    this.imageUrl,
    this.width,
    this.height,
    required this.onTap,
  });

  @override
  State<ContentCard> createState() => _ContentCardState();
}

class _ContentCardState extends State<ContentCard> {
  bool _isPressed = false;

  String _cleanTitle(String raw) {
    final cleaned = raw
        .replaceAll(RegExp(r'\[.*?\]|\(.*?\)', caseSensitive: false), '')
        .split(RegExp(r'\s*[\|\-•]\s*(?:Bollywood|Audio|Jukebox|Official|Full Video|Remix|Song).*', caseSensitive: false))
        .first
        .trim();
    return cleaned.isEmpty ? raw : cleaned;
  }

  @override
  Widget build(BuildContext context) {
    final displayTitle = _cleanTitle(widget.title);
    final screenWidth = MediaQuery.sizeOf(context).width;
    final cardWidth = widget.width ?? AppSpacing.adaptiveCardWidth(screenWidth);
    final cardHeight = widget.height ?? AppSpacing.adaptiveCardHeight(cardWidth);

    return PressableCard(
      onTap: widget.onTap,
      onPressedChanged: (pressed) {
        if (_isPressed != pressed) {
          setState(() => _isPressed = pressed);
        }
      },
      child: Container(
        width: cardWidth,
          height: cardHeight,
          decoration: BoxDecoration(
            color: AppColors.surface1,
            borderRadius: BorderRadius.circular(18),
            border: Border.all(
              color: _isPressed
                  ? AppColors.swarvaSky
                  : Colors.white.withValues(alpha: 0.72),
              width: 1.25,
            ),
            boxShadow: const [
              BoxShadow(
                color: Color(0x2E0A3660),
                blurRadius: 18,
                offset: Offset(0, 8),
              ),
              BoxShadow(
                color: Color(0x1A0EA5E9),
                blurRadius: 10,
                offset: Offset(0, 2),
              ),
            ],
          ),
          child: ClipRRect(
            borderRadius: BorderRadius.circular(17),
            child: Stack(
              fit: StackFit.expand,
              children: [
                // Full-bleed Artwork Cover
                CascadingArtwork(
                  key: ValueKey('art_${widget.trackId ?? widget.title}_${widget.imageUrl ?? ''}'),
                  trackId: widget.trackId,
                  imageUrl: widget.imageUrl,
                  title: widget.title,
                  artist: widget.subtitle,
                  width: cardWidth,
                  height: cardHeight,
                  borderRadius: BorderRadius.zero,
                  fit: BoxFit.cover,
                ),

                // Smooth Dark Bottom Gradient for high-contrast text over any artwork
                const DecoratedBox(
                  decoration: BoxDecoration(
                    gradient: LinearGradient(
                      begin: Alignment.topCenter,
                      end: Alignment.bottomCenter,
                      colors: [
                        Color(0x00000000),
                        Color(0x590B0F17),
                        Color(0xEB0B0F17),
                      ],
                      stops: [0.30, 0.58, 1.0],
                    ),
                  ),
                ),

                // Title, Subtitle & White Circular Play Button
                Positioned(
                  bottom: 10,
                  left: 10,
                  right: 10,
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.end,
                    children: [
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Text(
                              displayTitle,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(
                                color: Colors.white,
                                fontSize: 13,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                            const SizedBox(height: 1),
                            Text(
                              widget.subtitle,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(
                                color: Color(0xFFD5E1EE),
                                fontSize: 10.5,
                                fontWeight: FontWeight.w500,
                              ),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(width: 6),
                      Container(
                        width: 30,
                        height: 30,
                        decoration: const BoxDecoration(
                          color: Colors.white,
                          shape: BoxShape.circle,
                          boxShadow: [
                            BoxShadow(
                              color: Color(0x40000000),
                              blurRadius: 8,
                              offset: Offset(0, 2),
                            ),
                          ],
                        ),
                        child: const Center(
                          child: Padding(
                            padding: EdgeInsets.only(left: 1.5),
                            child: Icon(
                              Icons.play_arrow_rounded,
                              color: AppColors.swarvaBlack,
                              size: 19,
                            ),
                          ),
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
  }
}
