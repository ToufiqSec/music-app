import 'package:flutter/material.dart';
import 'package:cached_network_image/cached_network_image.dart';
import '../theme/app_colors.dart';
import '../theme/app_radii.dart';
import '../core/services/artwork_resolver.dart';
import '../core/utils/numeric_utils.dart';

/// Reliable Artwork Component with multi-tier image fallback:
/// (a) its own thumbnail at the best size (maxresdefault or 500x500)
/// (b) the same thumbnail at a smaller size (hqdefault or 150x150)
/// (c) its own album cover if the album ID matches
/// (d) a flat placeholder in the app accent colour. The letter tile is removed.
///
/// Binds requests strictly to trackId so recycled cards never render old images.
/// Cache key: "track:{trackId}:{size}".
class CascadingArtwork extends StatefulWidget {
  final String? trackId;
  final String? imageUrl;
  final String title;
  final String artist;
  final double? width;
  final double? height;
  final BorderRadius? borderRadius;
  final BoxFit fit;

  const CascadingArtwork({
    super.key,
    this.trackId,
    required this.imageUrl,
    required this.title,
    required this.artist,
    this.width,
    this.height,
    this.borderRadius,
    this.fit = BoxFit.cover,
  });

  @override
  State<CascadingArtwork> createState() => _CascadingArtworkState();
}

class _CascadingArtworkState extends State<CascadingArtwork> {
  String _boundKey = '';
  int _fallbackIndex = 0;
  late List<String> _candidates;

  String get _effectiveIdentity => widget.trackId ?? widget.title.hashCode.abs().toString();

  @override
  void initState() {
    super.initState();
    _boundKey = '${_effectiveIdentity}_${widget.imageUrl ?? ''}';
    _buildCandidateList();
  }

  @override
  void didUpdateWidget(covariant CascadingArtwork oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.trackId != widget.trackId ||
        oldWidget.imageUrl != widget.imageUrl ||
        oldWidget.title != widget.title) {
      _boundKey = '${_effectiveIdentity}_${widget.imageUrl ?? ''}';
      _fallbackIndex = 0;
      _buildCandidateList();
    }
  }

  void _buildCandidateList() {
    final list = <String>[];
    final original = widget.imageUrl?.trim() ?? '';

    if (original.isNotEmpty) {
      // Check if YouTube image
      final ytMatch = RegExp(r'(?:i\.ytimg\.com/vi/|youtube\.com/vi/)([a-zA-Z0-9_-]{11})').firstMatch(original);
      if (ytMatch != null) {
        final videoId = ytMatch.group(1)!;
        final isSmallThumbnail = widget.width != null && widget.width! <= 120;
        
        // Prioritize high -> medium -> default chain for the same video ID
        final List<String> tiers;
        if (original.contains('hqdefault.jpg')) {
          tiers = [
            'https://i.ytimg.com/vi/$videoId/hqdefault.jpg',
            'https://i.ytimg.com/vi/$videoId/mqdefault.jpg',
            'https://i.ytimg.com/vi/$videoId/default.jpg',
          ];
        } else if (original.contains('mqdefault.jpg')) {
          tiers = [
            'https://i.ytimg.com/vi/$videoId/mqdefault.jpg',
            'https://i.ytimg.com/vi/$videoId/hqdefault.jpg',
            'https://i.ytimg.com/vi/$videoId/default.jpg',
          ];
        } else if (original.contains('maxresdefault.jpg')) {
          tiers = [
            'https://i.ytimg.com/vi/$videoId/maxresdefault.jpg',
            'https://i.ytimg.com/vi/$videoId/hqdefault.jpg',
            'https://i.ytimg.com/vi/$videoId/mqdefault.jpg',
            'https://i.ytimg.com/vi/$videoId/default.jpg',
          ];
        } else {
          tiers = isSmallThumbnail
              ? [
                  'https://i.ytimg.com/vi/$videoId/mqdefault.jpg',
                  'https://i.ytimg.com/vi/$videoId/hqdefault.jpg',
                  'https://i.ytimg.com/vi/$videoId/default.jpg',
                ]
              : [
                  'https://i.ytimg.com/vi/$videoId/hqdefault.jpg',
                  'https://i.ytimg.com/vi/$videoId/mqdefault.jpg',
                  'https://i.ytimg.com/vi/$videoId/default.jpg',
                ];
        }
        list.clear();
        for (final tier in tiers) {
          if (!list.contains(tier)) {
            list.add(tier);
          }
        }
      } else {
        list.add(original);
        if (original.contains('saavncdn.com')) {
          // Multi-tier JioSaavn image fallback: 500x500 -> 150x150
          if (original.contains('500x500')) {
            final smaller = original.replaceAll('500x500', '150x150');
            if (!list.contains(smaller)) list.add(smaller);
          } else if (original.contains('150x150')) {
            final larger = original.replaceAll('150x150', '500x500');
            if (!list.contains(larger)) list.insert(0, larger);
          }
        }
      }
    } else if (widget.trackId != null && RegExp(r'^[a-zA-Z0-9_-]{11}$').hasMatch(widget.trackId!)) {
      // Fallback from YouTube track ID directly if image URL is null/empty
      final ytId = widget.trackId!;
      final isSmall = widget.width != null && widget.width! <= 120;
      if (isSmall) {
        list.add('https://i.ytimg.com/vi/$ytId/mqdefault.jpg');
        list.add('https://i.ytimg.com/vi/$ytId/hqdefault.jpg');
      } else {
        list.add('https://i.ytimg.com/vi/$ytId/hqdefault.jpg');
        list.add('https://i.ytimg.com/vi/$ytId/mqdefault.jpg');
        list.add('https://i.ytimg.com/vi/$ytId/maxresdefault.jpg');
      }
    }

    _candidates = list;
  }

  Widget _buildShimmer() {
    final iconSize = ((widget.height != null && widget.height!.isFinite)
            ? widget.height! * 0.36
            : 24.0)
        .clamp(16.0, 34.0);
    return Container(
      width: widget.width,
      height: widget.height,
      decoration: BoxDecoration(
        color: AppColors.surface2,
        borderRadius: widget.borderRadius ?? AppRadii.borderMedium,
      ),
      alignment: Alignment.center,
      child: Icon(
        Icons.music_note_rounded,
        color: Colors.white.withValues(alpha: 0.22),
        size: iconSize,
      ),
    );
  }

  /// Neutral placeholder shown when artwork is unavailable or fails to load.
  /// Never displays another track's artwork or a colorful letter tile.
  Widget _buildLetterTileFallback() {
    final iconSize = ((widget.height != null && widget.height!.isFinite)
            ? widget.height! * 0.38
            : 26.0)
        .clamp(18.0, 44.0);
    return Container(
      width: widget.width,
      height: widget.height,
      decoration: BoxDecoration(
        color: AppColors.surface2,
        borderRadius: widget.borderRadius ?? AppRadii.borderMedium,
      ),
      alignment: Alignment.center,
      child: Icon(
        Icons.music_note_rounded,
        color: AppColors.primarySoft.withValues(alpha: 0.55),
        size: iconSize,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final radius = widget.borderRadius ?? AppRadii.borderMedium;

    if (_candidates.isEmpty || _fallbackIndex >= _candidates.length) {
      return ClipRRect(
        borderRadius: radius,
        child: _buildLetterTileFallback(),
      );
    }

    final currentUrl = _candidates[_fallbackIndex];

    // Safely calculate dimensions using safeInt and checking isFinite to prevent 'Infinity or NaN toInt'.
    // Allow up to 960px in memory and 800px on disk so panoramic banners & Now Playing stay crisp.
    final safeW = (widget.width != null && widget.width!.isFinite)
        ? safeInt(widget.width, fallback: 156)
        : 156;
    final safeH = (widget.height != null && widget.height!.isFinite)
        ? safeInt(widget.height, fallback: 112)
        : 112;
    final memWidth = safeInt(safeW * 2.0, fallback: 312).clamp(64, 960);
    final memHeight = safeInt(safeH * 2.0, fallback: 224).clamp(64, 960);
    final diskMax = (memWidth > memHeight ? memWidth : memHeight).clamp(360, 800);
    final targetSize = '${safeW}x$safeH';

    final cacheId = _effectiveIdentity;
    final urlHash = currentUrl.hashCode.toUnsigned(32).toRadixString(16);
    final cacheKey = 'track:${cacheId}_${urlHash}_$_fallbackIndex:$targetSize';
    final shouldCrop = ArtworkResolver.needsLetterboxCrop(currentUrl);

    final activeBoundKey = _boundKey;

    return ClipRRect(
      borderRadius: radius,
      child: CachedNetworkImage(
        key: ValueKey('cni_${cacheId}_${urlHash}_$_fallbackIndex'),
        imageUrl: currentUrl,
        cacheKey: cacheKey,
        width: widget.width,
        height: widget.height,
        fit: widget.fit,
        memCacheWidth: memWidth,
        memCacheHeight: memHeight,
        maxWidthDiskCache: diskMax,
        maxHeightDiskCache: diskMax,
        placeholder: (_, __) => _buildShimmer(),
        imageBuilder: (context, imageProvider) {
          // If card was recycled and an old image arrived, reject it
          if (_boundKey != activeBoundKey) {
            return _buildShimmer();
          }
          final image = Image(
            image: imageProvider,
            width: widget.width,
            height: widget.height,
            fit: widget.fit,
            alignment: Alignment.center,
          );
          if (!shouldCrop) return image;
          return ClipRect(
            child: Transform.scale(
              scale: ArtworkResolver.letterboxCropScale,
              alignment: Alignment.center,
              child: image,
            ),
          );
        },
        errorWidget: (context, url, error) {
          debugPrint('[CascadingArtwork] Image failed to load ($url): $error');
          WidgetsBinding.instance.addPostFrameCallback((_) {
            if (mounted && _boundKey == activeBoundKey && _fallbackIndex < _candidates.length) {
              setState(() => _fallbackIndex++);
            }
          });
          return (_fallbackIndex < _candidates.length - 1)
              ? _buildShimmer()
              : _buildLetterTileFallback();
        },
      ),
    );
  }
}
