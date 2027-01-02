import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:music_app/features/home/hero_carousel/featured_hero_carousel.dart';
import 'package:music_app/features/home/hero_carousel/featured_hero_selector.dart';
import 'package:music_app/features/home/hero_carousel/hero_carousel_card.dart';
import 'package:music_app/features/music/models/music_models.dart';
import 'package:music_app/widgets/swarva_brand_logo.dart';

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

    test('defaultMaxItems cycles up to 10 songs when available', () {
      expect(FeaturedHeroSelector.defaultMaxItems, equals(10));
      final twelve = List.generate(12, (i) => makeTrack('id_$i', 'Song $i'));
      final selected = FeaturedHeroSelector.selectItems(twelve);
      expect(selected.length, equals(10));
      expect(selected.first.id, equals('id_0'));
      expect(selected.last.id, equals('id_9'));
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

  group('SWARVA branding & slider behavior', () {
    testWidgets('SwarvaBrandLogo renders exact SWARVA spelling', (tester) async {
      await tester.pumpWidget(
        const MaterialApp(
          home: Scaffold(body: SwarvaBrandLogo()),
        ),
      );
      expect(find.text('SWARVA'), findsOneWidget);
      expect(find.textContaining('Muarva'), findsNothing);
    });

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
              enableAutoPlay: false,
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
              enableAutoPlay: false,
              onPlayTrack: (_, __) {},
            ),
          ),
        ),
      );

      expect(find.byKey(const ValueKey('hero_carousel_empty')), findsOneWidget);
      expect(tester.getSize(find.byKey(const ValueKey('hero_carousel_empty'))).height, equals(0));
    });

    testWidgets('renders single item cleanly and invokes playback callback on tap only', (tester) async {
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
      expect(find.text('T'), findsOneWidget);
      expect(playedTrack, isNull);

      await tester.tap(find.byKey(const ValueKey('hero_card_play_button')));
      await tester.pump();
      expect(playedTrack?.id, equals('only1'));
      expect(playedQueue?.length, equals(1));
    });

    testWidgets('auto-advances every 2 seconds, pauses on user swipe, and never auto-plays audio', (tester) async {
      tester.view.physicalSize = const Size(360, 800);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.reset);

      int playCalls = 0;
      final items = [
        makeTrack('t1', 'First Track', artist: 'Artist One'),
        makeTrack('t2', 'Second Track', artist: 'Artist Two'),
        makeTrack('t3', 'Third Track', artist: 'Artist Three'),
      ];

      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: FeaturedHeroCarousel(
              items: items,
              enableAutoPlay: true,
              onPlayTrack: (_, __) => playCalls++,
            ),
          ),
        ),
      );

      // t = 0.0s: starts at slide 0, zero audio playback
      expect(tester.getSize(find.byKey(const ValueKey('hero_dot_0'))).width, greaterThan(15));
      expect(playCalls, equals(0));

      // t = 2.0s -> tick 1 fires; finish 520ms slide + 200ms dot animation by t = 2.85s
      await tester.pump(const Duration(seconds: 2));
      await tester.pump(const Duration(milliseconds: 600));
      await tester.pump(const Duration(milliseconds: 250));
      expect(tester.getSize(find.byKey(const ValueKey('hero_dot_1'))).width, greaterThan(15));
      expect(playCalls, equals(0));

      // t = 4.35s -> tick 2 fired at 4.0s; finish animations by t = 5.15s
      await tester.pump(const Duration(milliseconds: 1500));
      await tester.pump(const Duration(milliseconds: 600));
      await tester.pump(const Duration(milliseconds: 200));
      expect(tester.getSize(find.byKey(const ValueKey('hero_dot_2'))).width, greaterThan(15));
      expect(playCalls, equals(0));

      // On 360px phone, page width is 306px, so dragging 280px cleanly snaps back to slide 1
      // and cancels autoplay permanently.
      await tester.drag(find.byType(PageView), const Offset(280, 0));
      await tester.pumpAndSettle();
      expect(tester.getSize(find.byKey(const ValueKey('hero_dot_1'))).width, greaterThan(15));

      // Wait 6 seconds (3 intervals) -> must STAY on slide 1 (autoplay paused)
      await tester.pump(const Duration(seconds: 6));
      await tester.pumpAndSettle();
      expect(tester.getSize(find.byKey(const ValueKey('hero_dot_1'))).width, greaterThan(15));
      expect(playCalls, equals(0));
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
              enableAutoPlay: false,
              onPlayTrack: (t, _) => playedTrack = t,
            ),
          ),
        ),
      );

      expect(tester.takeException(), isNull);
      expect(find.byKey(const ValueKey('hero_carousel_multi')), findsOneWidget);
      expect(find.byKey(const ValueKey('hero_page_indicator')), findsOneWidget);

      final pageView = tester.widget<PageView>(find.byType(PageView));
      expect(pageView.controller?.viewportFraction, closeTo(0.85, 0.001));

      expect(tester.getSize(find.byKey(const ValueKey('hero_dot_0'))).width, greaterThan(15));
      expect(tester.getSize(find.byKey(const ValueKey('hero_dot_1'))).width, lessThan(10));

      await tester.drag(find.byType(PageView), const Offset(-280, 0));
      await tester.pumpAndSettle();

      expect(tester.takeException(), isNull);
      expect(tester.getSize(find.byKey(const ValueKey('hero_dot_1'))).width, greaterThan(15));
      expect(tester.getSize(find.byKey(const ValueKey('hero_dot_0'))).width, lessThan(10));

      await tester.tap(find.byKey(const ValueKey('hero_card_t2')));
      await tester.pump();
      expect(playedTrack?.id, equals('t2'));
    });

    testWidgets('HeroCarouselCard missing artwork renders first letter placeholder and unclipped FEATURED badge', (tester) async {
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: Center(
              child: SizedBox(
                width: 306,
                child: HeroCarouselCard(
                  trackId: 'custom_local_id',
                  title: 'Kesariya',
                  artist: 'Arijit Singh',
                  imageUrl: '',
                  height: 208,
                  onPlay: () {},
                ),
              ),
            ),
          ),
        ),
      );

      expect(find.byKey(const ValueKey('hero_placeholder_custom_local_id')), findsOneWidget);
      expect(find.text('K'), findsOneWidget);

      final badgeFinder = find.byKey(const ValueKey('hero_featured_badge'));
      expect(badgeFinder, findsOneWidget);
      expect(find.text('FEATURED'), findsOneWidget);

      final cardRect = tester.getRect(find.byType(HeroCarouselCard));
      final badgeRect = tester.getRect(badgeFinder);
      expect(badgeRect.left, greaterThanOrEqualTo(cardRect.left + 10));
      expect(badgeRect.top, greaterThanOrEqualTo(cardRect.top + 10));
      expect(badgeRect.right, lessThan(cardRect.right));
    });

    testWidgets('SwarvaBrandLogo and FeaturedHeroCarousel adapt cleanly across phone, tablet, and desktop', (tester) async {
      addTearDown(tester.view.reset);
      final items = [
        makeTrack('t1', 'First Track', artist: 'Artist One'),
        makeTrack('t2', 'Second Track', artist: 'Artist Two'),
      ];

      for (final size in const [Size(320, 640), Size(768, 1024), Size(1280, 800)]) {
        tester.view.physicalSize = size;
        tester.view.devicePixelRatio = 1.0;

        await tester.pumpWidget(
          MaterialApp(
            home: Scaffold(
              body: Column(
                children: [
                  const Row(
                    children: [
                      Flexible(
                        child: FittedBox(
                          fit: BoxFit.scaleDown,
                          alignment: Alignment.centerLeft,
                          child: SwarvaBrandLogo(),
                        ),
                      ),
                    ],
                  ),
                  FeaturedHeroCarousel(
                    items: items,
                    enableAutoPlay: false,
                    onPlayTrack: (_, __) {},
                  ),
                ],
              ),
            ),
          ),
        );

        expect(tester.takeException(), isNull);
        expect(find.text('SWARVA'), findsOneWidget);
        expect(find.byKey(const ValueKey('hero_featured_badge')), findsWidgets);
      }
    });
  });
}
