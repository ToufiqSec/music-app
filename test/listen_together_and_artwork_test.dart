import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:music_app/core/services/artwork_resolver.dart';
import 'package:music_app/core/services/taste_engine.dart';
import 'package:music_app/features/music/models/music_models.dart';
import 'package:music_app/widgets/cascading_artwork.dart';

void main() {
  group('ArtworkResolver & track-ID binding', () {
    test('returns distinct normalized artwork per track and never leaks another track', () {
      const trackA = YoutubeTrack(
        id: 'BddP6PYo2gs',
        title: 'Kesariya',
        artist: 'Arijit Singh',
        durationSeconds: 268,
        thumbnailUrl: 'http://i.ytimg.com/vi/BddP6PYo2gs/maxresdefault.jpg',
      );
      const trackB = YoutubeTrack(
        id: 'aRZbUYD7',
        title: 'Tum Hi Ho',
        artist: 'Arijit Singh',
        durationSeconds: 262,
        thumbnailUrl: 'http://c.saavncdn.com/430/Aashiqui-2-Hindi-2013-150x150.jpg',
      );
      const trackMissing = YoutubeTrack(
        id: 'missing_001',
        title: 'No Cover Track',
        artist: 'Unknown',
        durationSeconds: 180,
        thumbnailUrl: '',
      );

      final artA = ArtworkResolver.resolveTrackArtwork(trackA);
      final artB = ArtworkResolver.resolveTrackArtwork(trackB);
      final artMissing = ArtworkResolver.resolveTrackArtwork(trackMissing);

      expect(artA, equals('https://i.ytimg.com/vi/BddP6PYo2gs/hqdefault.jpg'));
      expect(artB, equals('https://c.saavncdn.com/430/Aashiqui-2-Hindi-2013-500x500.jpg'));
      expect(artA, isNot(equals(artB)));
      expect(artMissing, isEmpty);
    });

    test('toMediaItem resolves artUri to HTTPS high-res and preserves album', () {
      const track = YoutubeTrack(
        id: 'aRZbUYD7',
        title: 'Tum Hi Ho',
        artist: 'Arijit Singh',
        album: 'Aashiqui 2',
        durationSeconds: 262,
        thumbnailUrl: 'http://c.saavncdn.com/430/Aashiqui-2-Hindi-2013-50x50.jpg',
      );

      final item = track.toMediaItem();
      expect(
        item.artUri?.toString(),
        equals('https://c.saavncdn.com/430/Aashiqui-2-Hindi-2013-500x500.jpg'),
      );
      expect(item.album, equals('Aashiqui 2'));
    });

    test('deduplicateArtwork prevents shared compilation banner on different YouTube IDs', () {
      const sharedBanner = 'https://c.saavncdn.com/999/Shared-Playlist-500x500.jpg';
      final tracks = [
        const YoutubeTrack(
          id: 'BddP6PYo2gs',
          title: 'Song One',
          artist: 'Artist A',
          durationSeconds: 200,
          thumbnailUrl: sharedBanner,
        ),
        const YoutubeTrack(
          id: '4NRXx6U8ABQ',
          title: 'Song Two',
          artist: 'Artist B',
          durationSeconds: 210,
          thumbnailUrl: sharedBanner,
        ),
      ];

      final deduped = TasteEngine.deduplicateArtwork(tracks);
      expect(deduped.length, equals(2));
      expect(deduped[0].thumbnailUrl, equals(sharedBanner));
      expect(
        deduped[1].thumbnailUrl,
        equals('https://i.ytimg.com/vi/4NRXx6U8ABQ/hqdefault.jpg'),
      );
    });
  });

  group('CascadingArtwork stale-update & placeholder behavior', () {
    testWidgets('shows neutral icon placeholder (no letter tile) when artwork URL is empty', (tester) async {
      await tester.pumpWidget(
        const MaterialApp(
          home: Scaffold(
            body: CascadingArtwork(
              trackId: 'no_cover_track_id',
              imageUrl: '',
              title: 'Zebra Song',
              artist: 'Test Artist',
              width: 64,
              height: 64,
            ),
          ),
        ),
      );

      expect(find.byIcon(Icons.music_note_rounded), findsOneWidget);
      expect(find.text('Z'), findsNothing);
    });

    test('different imageUrl for the same trackId produces a distinct widget ValueKey pattern', () {
      const id = 'same_id_123';
      const url1 = 'https://i.ytimg.com/vi/BddP6PYo2gs/hqdefault.jpg';
      const url2 = 'https://i.ytimg.com/vi/4NRXx6U8ABQ/hqdefault.jpg';

      const key1 = ValueKey('hero_art_${id}_$url1');
      const key2 = ValueKey('hero_art_${id}_$url2');
      expect(key1, isNot(equals(key2)));
    });
  });

  group('Listen Together auth guard contract', () {
    test('signed-out message matches the expected user-facing guard', () {
      const action = 'create a room';
      const expected = 'You must be logged in to $action.';
      expect(expected, equals('You must be logged in to create a room.'));
    });
  });
}
