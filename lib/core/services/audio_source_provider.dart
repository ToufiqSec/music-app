import '../../features/music/models/music_models.dart';

/// Standardized playback quality/format telemetry inspired by Echo Music's
/// `:playback` pipeline.
class AudioStreamTelemetry {
  final String sourceName;
  final String qualityLabel;
  final bool isLosslessOrHiRes;

  const AudioStreamTelemetry({
    required this.sourceName,
    required this.qualityLabel,
    this.isLosslessOrHiRes = false,
  });
}

/// Modular audio source contract (Echo Music `:innertube` / extension pattern).
abstract class AudioSourceProvider {
  String get providerId;
  String get displayName;
  Future<List<YoutubeTrack>> search(String query);
}

/// Confidence-scored track matcher that prevents fallback providers from
/// playing or caching the wrong song, remix, or unrelated artist (PLY-02).
class AudioSourceMatcher {
  static const double defaultMinConfidence = 0.45;

  static final RegExp _noisePattern = RegExp(
    r'\([^)]*\)|\[[^\]]*\]|official\s+(audio|video|lyric\s+video|music\s+video)|full\s+song|hd|4k|remastered',
    caseSensitive: false,
  );

  /// Normalizes a title or artist string into lowercase alphanumeric tokens.
  static Set<String> tokenize(String raw) {
    final cleaned = raw
        .replaceAll(_noisePattern, ' ')
        .toLowerCase()
        .replaceAll(RegExp(r'[^a-z0-9\s]'), ' ')
        .trim();
    if (cleaned.isEmpty) return const {};
    return cleaned.split(RegExp(r'\s+')).where((t) => t.length > 1).toSet();
  }

  static double _jaccard(Set<String> a, Set<String> b) {
    if (a.isEmpty || b.isEmpty) return 0.0;
    final intersection = a.intersection(b).length;
    final union = a.union(b).length;
    return union == 0 ? 0.0 : intersection / union;
  }

  /// Scores how closely [candidate] matches [targetTitle], [targetArtist],
  /// and optional [targetDurationSeconds] on a 0.0..1.0 scale.
  static double scoreMatch({
    required String targetTitle,
    required String targetArtist,
    int targetDurationSeconds = 0,
    required YoutubeTrack candidate,
  }) {
    final targetTitleTokens = tokenize(targetTitle);
    final candTitleTokens = tokenize(candidate.title);
    final titleScore = _jaccard(targetTitleTokens, candTitleTokens);

    final targetArtistTokens = tokenize(targetArtist);
    final candArtistTokens = tokenize(candidate.artist);
    final artistScore = (targetArtistTokens.isEmpty || candArtistTokens.isEmpty)
        ? 0.5
        : _jaccard(targetArtistTokens, candArtistTokens);

    // Penalize remix/lofi/cover mismatches when the target didn't ask for them
    final targetLower = targetTitle.toLowerCase();
    final candLower = candidate.title.toLowerCase();
    double penalty = 0.0;
    for (final tag in const ['remix', 'lofi', 'lo-fi', 'slowed', 'reverb', 'cover', 'karaoke']) {
      if (candLower.contains(tag) && !targetLower.contains(tag)) {
        penalty += 0.25;
      }
    }

    double durationScore = 0.5;
    if (targetDurationSeconds > 0 && candidate.durationSeconds > 0) {
      final diff = (targetDurationSeconds - candidate.durationSeconds).abs();
      if (diff <= 5) {
        durationScore = 1.0;
      } else if (diff <= 15) {
        durationScore = 0.75;
      } else if (diff <= 30) {
        durationScore = 0.4;
      } else {
        durationScore = 0.0;
      }
    }

    final raw = (titleScore * 0.60) + (artistScore * 0.25) + (durationScore * 0.15) - penalty;
    return raw.clamp(0.0, 1.0);
  }

  /// Picks the highest-scoring candidate with a valid stream URL that meets
  /// [minConfidence], or returns null if none match confidently.
  static YoutubeTrack? pickBestMatch({
    required String targetTitle,
    required String targetArtist,
    int targetDurationSeconds = 0,
    required List<YoutubeTrack> candidates,
    double minConfidence = defaultMinConfidence,
  }) {
    YoutubeTrack? best;
    double bestScore = -1.0;

    for (final c in candidates) {
      if (c.audioStreamUrl == null || c.audioStreamUrl!.isEmpty) continue;
      final score = scoreMatch(
        targetTitle: targetTitle,
        targetArtist: targetArtist,
        targetDurationSeconds: targetDurationSeconds,
        candidate: c,
      );
      if (score >= minConfidence && score > bestScore) {
        bestScore = score;
        best = c;
      }
    }
    return best;
  }
}
