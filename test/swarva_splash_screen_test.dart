import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:music_app/screens/splash_screen.dart';
import 'package:music_app/widgets/swarva_3d_splash_painter.dart';

void main() {
  testWidgets('SwarvaSplashScreen animates 3D morph and completes once', (tester) async {
    int completedCount = 0;

    await tester.pumpWidget(
      MaterialApp(
        home: SwarvaSplashScreen(
          duration: const Duration(milliseconds: 900),
          onCompleted: () => completedCount++,
        ),
      ),
    );

    expect(find.bySemanticsLabel('SWARVA'), findsOneWidget);
    expect(completedCount, 0);

    CustomPaint getSplashPaint() {
      return tester.widget<CustomPaint>(
        find.byWidgetPredicate(
          (w) => w is CustomPaint && w.painter is Swarva3DSplashPainter,
        ),
      );
    }

    final initialPainter = getSplashPaint().painter! as Swarva3DSplashPainter;
    expect(initialPainter.progress, equals(0.0));
    expect(initialPainter.useDarkGlow, isFalse);

    // Mid-morph frame
    await tester.pump(const Duration(milliseconds: 450));
    final midPainter = getSplashPaint().painter! as Swarva3DSplashPainter;
    expect(midPainter.progress, greaterThan(0.3));
    expect(midPainter.progress, lessThan(0.7));
    expect(completedCount, 0);

    // Interactive 3D touch-drag tilt while finger is held down
    final gesture = await tester.startGesture(
      tester.getCenter(find.byType(SwarvaSplashScreen)),
    );
    await gesture.moveBy(const Offset(80, -30));
    await tester.pump(const Duration(milliseconds: 32));
    final tiltedPainter = getSplashPaint().painter! as Swarva3DSplashPainter;
    expect(tiltedPainter.dragYaw, greaterThan(0.0));
    expect(tiltedPainter.dragPitch, lessThan(0.0));
    await gesture.up();

    // Finish choreography
    await tester.pump(const Duration(milliseconds: 600));
    final finalPainter = getSplashPaint().painter! as Swarva3DSplashPainter;
    expect(finalPainter.progress, equals(1.0));
    expect(completedCount, 1);

    // Ambient idle continues without firing onCompleted again
    await tester.pump(const Duration(milliseconds: 500));
    expect(completedCount, 1);
  });

  testWidgets('SwarvaSplashScreen honors reduced motion and completes immediately', (tester) async {
    int completedCount = 0;

    await tester.pumpWidget(
      const MediaQuery(
        data: MediaQueryData(disableAnimations: true),
        child: Directionality(
          textDirection: TextDirection.ltr,
          child: SizedBox.shrink(),
        ),
      ),
    );

    await tester.pumpWidget(
      MediaQuery(
        data: const MediaQueryData(disableAnimations: true),
        child: Directionality(
          textDirection: TextDirection.ltr,
          child: SwarvaSplashScreen(
            onCompleted: () => completedCount++,
          ),
        ),
      ),
    );

    // Post-frame completion fires cleanly once
    await tester.pump();
    expect(completedCount, 1);

    final painter = tester.widget<CustomPaint>(
      find.byWidgetPredicate(
        (w) => w is CustomPaint && w.painter is Swarva3DSplashPainter,
      ),
    ).painter! as Swarva3DSplashPainter;
    expect(painter.progress, equals(1.0));
    expect(painter.idleClock, equals(0.0));
  });

  testWidgets('SwarvaSplashScreen renders cleanly in dark glow mode on mobile size', (tester) async {
    tester.view.physicalSize = const Size(360, 780);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await tester.pumpWidget(
      const Directionality(
        textDirection: TextDirection.ltr,
        child: SwarvaSplashScreen(
          useDarkGlow: true,
        ),
      ),
    );

    await tester.pump(const Duration(milliseconds: 1200));
    expect(tester.takeException(), isNull);

    final painter = tester.widget<CustomPaint>(
      find.byWidgetPredicate(
        (w) => w is CustomPaint && w.painter is Swarva3DSplashPainter,
      ),
    ).painter! as Swarva3DSplashPainter;
    expect(painter.useDarkGlow, isTrue);
  });
}
