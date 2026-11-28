import '../../features/music/models/music_models.dart';
import 'youtube_music_service.dart';

/// Fuzzy Tracklist Importer inspired by Echo-Music's TrackMatcher.
/// Converts pasted text lines ("Title - Artist" or plain song names) into
/// matched playable tracks for Swarva playlists.
class PlaylistImportService {
  /// Parses raw multi-line tracklist text into normalized search queries.
  static List<String> parseTracklistLines(String rawText) {
    return rawText
        .split('\n')
        .map((line) => line.trim())
        .where((line) => line.isNotEmpty)
        .map((line) {
          // Strip leading numbering like "1. " or "02) "
          return line.replaceFirst(RegExp(r'^\d+[.)]\s*'), '').trim();
        })
        .where((line) => line.isNotEmpty)
        .take(25)
        .toList();
  }

  /// Scores how closely a candidate track matches the requested query line.
  static double scoreMatch(String queryLine, YoutubeTrack candidate) {
    final qWords = queryLine
        .toLowerCase()
        .replaceAll(RegExp(r'[^a-z0-9\s]'), ' ')
        .split(RegExp(r'\s+'))
        .where((w) => w.length > 1)
        .toSet();
    if (qWords.isEmpty) return 0.0;

    final target = '${candidate.title} ${candidate.artist}'
        .toLowerCase()
        .replaceAll(RegExp(r'[^a-z0-9\s]'), ' ');
    final tWords = target.split(RegExp(r'\s+')).where((w) => w.length > 1).toSet();
    if (tWords.isEmpty) return 0.0;

    final hits = qWords.intersection(tWords).length;
    return hits / qWords.length;
  }

  /// Matches each tracklist line against live sources concurrently (batches of 5).
  static Future<List<YoutubeTrack>> importTracklist({
    required YoutubeMusicService musicService,
    required String rawText,
  }) async {
    final lines = parseTracklistLines(rawText);
    if (lines.isEmpty) return [];

    final matched = <YoutubeTrack>[];
    final seenIds = <String>{};

    for (int i = 0; i < lines.length; i += 5) {
      final chunk = lines.sublist(i, (i + 5).clamp(0, lines.length));
      final results = await Future.wait(
        chunk.map((line) async {
          try {
            final candidates = await musicService.searchTracks(line);
            if (candidates.isEmpty) return null;
            candidates.sort((a, b) => scoreMatch(line, b).compareTo(scoreMatch(line, a)));
            return candidates.first;
          } catch (_) {
            return null;
          }
        }),
      );
      for (final track in results) {
        if (track != null && !seenIds.contains(track.id)) {
          seenIds.add(track.id);
          matched.add(track);
        }
      }
    }

    return matched;
  }
}
