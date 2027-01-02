import '../../music/models/music_models.dart';

/// Pure selection and display helpers for the Home screen Featured Hero Slider.
class FeaturedHeroSelector {
  FeaturedHeroSelector._();

  /// Cycles through up to 10 featured tracks if available.
  static const int defaultMaxItems = 10;

  /// Selects up to [maxItems] unique tracks from [source] for the hero slider.
  ///
  /// Prioritizes tracks with square high-res `saavncdn.com` artwork ahead of
  /// letterboxed video thumbnails while preserving relative order inside each group.
  /// Handles empty and single-item lists cleanly.
  static List<YoutubeTrack> selectItems(
    List<YoutubeTrack> source, {
    int maxItems = defaultMaxItems,
  }) {
    if (source.isEmpty || maxItems <= 0) {
      return const [];
    }

    final seenIds = <String>{};
    final preferred = <YoutubeTrack>[];
    final others = <YoutubeTrack>[];

    for (final track in source) {
      final id = track.id.trim();
      if (id.isEmpty || !seenIds.add(id)) continue;

      if (track.thumbnailUrl.contains('saavncdn.com')) {
        preferred.add(track);
      } else {
        others.add(track);
      }
    }

    final merged = [...preferred, ...others];
    if (merged.length <= maxItems) {
      return List<YoutubeTrack>.unmodifiable(merged);
    }
    return List<YoutubeTrack>.unmodifiable(merged.take(maxItems));
  }

  /// Strips noisy YouTube bracket tags and suffix descriptors from track titles.
  static String cleanTitle(String rawTitle) {
    final cleaned = rawTitle
        .replaceAll(RegExp(r'\[.*?\]|\(.*?\)', caseSensitive: false), '')
        .split(
          RegExp(
            r'\s*[\|•]\s*.*|\s+-\s+(?:Bollywood|Audio|Jukebox|Official|Full Video|Remix|Song).*',
            caseSensitive: false,
          ),
        )
        .first
        .trim();
    return cleaned.isEmpty ? rawTitle.trim() : cleaned;
  }

  /// Returns the uppercase first alphanumeric letter of [title] for the
  /// neutral missing-artwork placeholder, falling back to `'♪'`.
  static String titleInitial(String title) {
    final trimmed = cleanTitle(title);
    for (final rune in trimmed.runes) {
      final char = String.fromCharCode(rune);
      if (RegExp(r'[A-Za-z0-9]').hasMatch(char)) {
        return char.toUpperCase();
      }
    }
    return trimmed.isNotEmpty ? trimmed.substring(0, 1).toUpperCase() : '♪';
  }
}
