import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:music_app/features/home/hero_carousel/featured_hero_carousel.dart';
import 'package:music_app/features/home/hero_carousel/featured_hero_selector.dart';
import 'package:music_app/features/home/hero_carousel/hero_carousel_card.dart';
import 'package:music_app/features/music/models/music_models.dart';

void main() {
  YoutubeTrack makeTrack(
    String id,
    String title, {
    String artist = 'Artist Name',
    String thumbnailUrl = '',
  }) {
    return YoutubeTrack(
      id: id,
      title: title,
      artist: artist,
      durationSeconds: 210,
      thumbnailUrl: thumbnailUrl,
    );
  }

  group('FeaturedHeroSelector', () {
    test('returns empty list for empty source or non-positive maxItems', () {
      expect(FeaturedHeroSelector.selectItems(const []), isEmpty);
      expect(
        FeaturedHeroSelector.selectItems([makeTrack('a', 'Song A')], maxItems: 0),
        isEmpty,
      );
    });

    test('deduplicates by ID, prefers saavncdn covers, and caps at maxItems', () {
      final tracks = [
        makeTrack('1', 'One', thumbnailUrl: 'https://i.ytimg.com/vi/1/hqdefault.jpg'),
        makeTrack('2', 'Two', thumbnailUrl: 'https://c.saavncdn.com/2/500x500.jpg'),
        makeTrack('2', 'Two Duplicate', thumbnailUrl: 'https://c.saavncdn.com/2/500x500.jpg'),
        makeTrack('', 'Blank ID'),
        makeTrack('3', 'Three', thumbnailUrl: 'https://i.ytimg.com/vi/3/hqdefault.jpg'),
        makeTrack('4', 'Four', thumbnailUrl: 'https://c.saavncdn.com/4/500x500.jpg'),
      ];

      final selected = FeaturedHeroSelector.selectItems(tracks, maxItems: 3);
      expect(selected.map((t) => t.id).toList(), equals(['2', '4', '1']));
    });

    test('cleanTitle and titleInitial handle noisy titles and blanks safely', () {
      expect(
        FeaturedHeroSelector.cleanTitle('Apna Bana Le (Official Video) | Bhediya'),
        equals('Apna Bana Le'),
      );
      expect(FeaturedHeroSelector.titleInitial('tum hi ho'), equals('T'));
      expect(FeaturedHeroSelector.titleInitial('   '), equals('♪'));
    });
  });

  group('FeaturedHeroCarousel widget', () {
    test('computeCardHeight returns roughly 55-60% of 360px phone width', () {
      final height = FeaturedHeroCarousel.computeCardHeight(360);
      expect(height, inInclusiveRange(360 * 0.55, 360 * 0.60));
    });

    testWidgets('shows loading skeleton with reserved height when loading and empty', (tester) async {
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: FeaturedHeroCarousel(
              items: const [],
              isLoading: true,
              onPlayTrack: (_, __) {},
            ),
          ),
        ),
      );

      expect(find.byKey(const ValueKey('hero_carousel_loading')), findsOneWidget);
      expect(find.byKey(const ValueKey('hero_carousel_empty')), findsNothing);
      final size = tester.getSize(find.byKey(const ValueKey('hero_carousel_loading')));
      expect(size.height, greaterThan(180));
    });

    testWidgets('hides cleanly with zero height when empty and not loading', (tester) async {
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: FeaturedHeroCarousel(
              items: const [],
              isLoading: false,
              onPlayTrack: (_, __) {},
            ),
          ),
        ),
      );

      expect(find.byKey(const ValueKey('hero_carousel_empty')), findsOneWidget);
      expect(tester.getSize(find.byKey(const ValueKey('hero_carousel_empty'))).height, equals(0));
    });

    testWidgets('renders single item cleanly and invokes playback callback on tap', (tester) async {
      YoutubeTrack? playedTrack;
      List<YoutubeTrack>? playedQueue;
      final track = makeTrack('only1', 'Tum Hi Ho', artist: 'Arijit Singh');

      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: FeaturedHeroCarousel(
              items: [track],
              onPlayTrack: (t, q) {
                playedTrack = t;
                playedQueue = q;
              },
            ),
          ),
        ),
      );

      expect(find.byKey(const ValueKey('hero_carousel_single')), findsOneWidget);
      expect(find.byKey(const ValueKey('hero_page_indicator')), findsNothing);
      expect(find.text('Tum Hi Ho'), findsOneWidget);
      // Missing artwork shows neutral placeholder with first letter of title
      expect(find.text('T'), findsOneWidget);

      await tester.tap(find.byKey(const ValueKey('hero_card_play_button')));
      await tester.pump();
      expect(playedTrack?.id, equals('only1'));
      expect(playedQueue?.length, equals(1));
    });

    testWidgets('supports snapping swipe, active dot update, and no overflow on 360px phone', (tester) async {
      tester.view.physicalSize = const Size(360, 800);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.reset);

      YoutubeTrack? playedTrack;
      final items = [
        makeTrack('t1', 'First Song Title That Could Wrap Safely', artist: 'Artist One'),
        makeTrack('t2', 'Second Featured Track', artist: 'Artist Two'),
        makeTrack('t3', 'Third Featured Track', artist: 'Artist Three'),
      ];

      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: FeaturedHeroCarousel(
              items: items,
              onPlayTrack: (t, _) => playedTrack = t,
            ),
          ),
        ),
      );

      expect(tester.takeException(), isNull);
      expect(find.byKey(const ValueKey('hero_carousel_multi')), findsOneWidget);
      expect(find.byKey(const ValueKey('hero_page_indicator')), findsOneWidget);

      // Verify PageView viewportFraction is ~0.85
      final pageView = tester.widget<PageView>(find.byType(PageView));
      expect(pageView.controller?.viewportFraction, closeTo(0.85, 0.001));

      // Active dot 0 starts wider than inactive dot 1
      expect(tester.getSize(find.byKey(const ValueKey('hero_dot_0'))).width, greaterThan(15));
      expect(tester.getSize(find.byKey(const ValueKey('hero_dot_1'))).width, lessThan(10));

      // Swipe horizontally to snap to page 1
      await tester.drag(find.byType(PageView), const Offset(-280, 0));
      await tester.pumpAndSettle();

      expect(tester.takeException(), isNull);
      expect(tester.getSize(find.byKey(const ValueKey('hero_dot_1'))).width, greaterThan(15));
      expect(tester.getSize(find.byKey(const ValueKey('hero_dot_0'))).width, lessThan(10));

      // Tapping the snapped card invokes playback for track t2
      await tester.tap(find.byKey(const ValueKey('hero_card_t2')));
      await tester.pump();
      expect(playedTrack?.id, equals('t2'));
    });

    testWidgets('HeroCarouselCard missing artwork renders first letter placeholder cleanly', (tester) async {
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: HeroCarouselCard(
              trackId: 'custom_local_id',
              title: 'Kesariya',
              artist: 'Arijit Singh',
              imageUrl: '',
              height: 208,
              onPlay: () {},
            ),
          ),
        ),
      );

      expect(find.byKey(const ValueKey('hero_placeholder_custom_local_id')), findsOneWidget);
      expect(find.text('K'), findsOneWidget);
    });
  });
}
