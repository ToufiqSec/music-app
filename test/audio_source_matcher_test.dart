import 'package:flutter_test/flutter_test.dart';
import 'package:music_app/core/services/audio_source_provider.dart';
import 'package:music_app/core/services/playback_resolver.dart';
import 'package:music_app/features/music/models/music_models.dart';

void main() {
  group('AudioSourceMatcher (Echo-inspired confidence ranking)', () {
    test('picks exact title, artist, and duration match over remix or wrong artist', () {
      const remix = YoutubeTrack(
        id: '1',
        title: 'Kesariya (Lo-Fi Slowed Reverb Remix)',
        artist: 'DJ Unknown',
        durationSeconds: 310,
        audioStreamUrl: 'https://example.com/remix.m4a',
      );
      const exact = YoutubeTrack(
        id: '2',
        title: 'Kesariya',
        artist: 'Arijit Singh, Pritam',
        durationSeconds: 268,
        audioStreamUrl: 'https://example.com/exact.m4a',
      );

      final picked = AudioSourceMatcher.pickBestMatch(
        targetTitle: 'Kesariya (From "Brahmastra")',
        targetArtist: 'Arijit Singh',
        targetDurationSeconds: 269,
        candidates: const [remix, exact],
      );

      expect(picked?.id, equals('2'));
    });

    test('rejects unrelated tracks below confidence threshold', () {
      const unrelated = YoutubeTrack(
        id: '9',
        title: 'Completely Different Song',
        artist: 'Other Singer',
        durationSeconds: 180,
        audioStreamUrl: 'https://example.com/other.m4a',
      );

      final picked = AudioSourceMatcher.pickBestMatch(
        targetTitle: 'Blinding Lights',
        targetArtist: 'The Weeknd',
        targetDurationSeconds: 200,
        candidates: const [unrelated],
      );

      expect(picked, isNull);
    });
  });

  group('PlaybackResolver.isValidAudioContentType', () {
    test('accepts audio and binary streams and rejects HTML/JSON error pages', () {
      expect(PlaybackResolver.isValidAudioContentType('audio/mpeg'), isTrue);
      expect(PlaybackResolver.isValidAudioContentType('audio/mp4'), isTrue);
      expect(PlaybackResolver.isValidAudioContentType('application/octet-stream'), isTrue);
      expect(PlaybackResolver.isValidAudioContentType(null), isTrue);

      expect(PlaybackResolver.isValidAudioContentType('text/html; charset=utf-8'), isFalse);
      expect(PlaybackResolver.isValidAudioContentType('application/json'), isFalse);
      expect(PlaybackResolver.isValidAudioContentType('text/plain'), isFalse);
    });
  });
}
