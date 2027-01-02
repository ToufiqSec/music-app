import 'dart:async';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';
import 'package:audio_service/audio_service.dart';
import 'package:firebase_core/firebase_core.dart';
import 'services/audio_handler.dart';
import 'providers/audio_provider.dart';
import 'providers/auth_provider.dart';
import 'features/listen_together/providers/room_provider.dart';
import 'core/network/app_http_client.dart';
import 'core/services/supabase_service.dart';
import 'core/services/hive_cache_service.dart';
import 'core/services/notification_service.dart';
import 'core/services/mood_recommendation_engine.dart';
import 'core/utils/app_logger.dart';
import 'screens/home_screen.dart';
import 'screens/splash_screen.dart';
import 'theme/app_theme.dart';
import 'theme/app_colors.dart';

void main() {
  runZonedGuarded(() {
    // 1. Ensure Flutter binding is initialized first
    WidgetsFlutterBinding.ensureInitialized();
    AppLogger.info('Startup', 'WidgetsFlutterBinding initialized.');

    // Truly Edge-to-Edge display (transparent system bars, no black strips)
    SystemChrome.setEnabledSystemUIMode(SystemUiMode.edgeToEdge);
    SystemChrome.setSystemUIOverlayStyle(
      const SystemUiOverlayStyle(
        statusBarColor: Colors.transparent,
        statusBarIconBrightness: Brightness.dark,
        statusBarBrightness: Brightness.light,
        systemNavigationBarColor: Colors.transparent,
        systemNavigationBarDividerColor: Colors.transparent,
        systemNavigationBarIconBrightness: Brightness.dark,
      ),
    );

    // 2. Global release mode error boundaries to prevent blank/black screens & silent crashes
    FlutterError.onError = (FlutterErrorDetails details) {
      FlutterError.presentError(details);
      AppLogger.error(
        'FlutterError',
        details.exceptionAsString(),
        stackTrace: details.stack,
      );
    };

    PlatformDispatcher.instance.onError = (Object error, StackTrace stack) {
      AppLogger.error(
        'PlatformDispatcher',
        'Uncaught platform/async error',
        error: error,
        stackTrace: stack,
      );
      return true;
    };

    ErrorWidget.builder = (FlutterErrorDetails details) {
      return Material(
        color: AppColors.bgBase,
        child: Center(
          child: Padding(
            padding: const EdgeInsets.all(24.0),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                const Icon(Icons.error_outline_rounded, color: AppColors.error, size: 48),
                const SizedBox(height: 16),
                const Text(
                  'Initialization Issue',
                  style: TextStyle(color: AppColors.textPrimary, fontSize: 18, fontWeight: FontWeight.bold),
                ),
                const SizedBox(height: 8),
                Text(
                  details.exceptionAsString(),
                  textAlign: TextAlign.center,
                  style: const TextStyle(color: AppColors.textSecondary, fontSize: 12),
                  maxLines: 4,
                  overflow: TextOverflow.ellipsis,
                ),
              ],
            ),
          ),
        ),
      );
    };

    // 3. Immediately invoke runApp with a lightweight bootstrap widget to guarantee first-frame rendering
    AppLogger.info('Startup', 'runApp() dispatched immediately.');
    runApp(const MusicAppBootstrap());
  }, (Object error, StackTrace stack) {
    AppLogger.error(
      'ZoneGuard',
      'Uncaught zone error',
      error: error,
      stackTrace: stack,
    );
  });
}

/// Lightweight App Bootstrap that guarantees immediate first-frame rendering
/// and manages background audio service initialization without freezing the UI.
class MusicAppBootstrap extends StatefulWidget {
  const MusicAppBootstrap({super.key});

  @override
  State<MusicAppBootstrap> createState() => _MusicAppBootstrapState();
}

class _MusicAppBootstrapState extends State<MusicAppBootstrap> {
  AudioProvider? _audioProvider;
  AuthProvider? _authProvider;
  RoomProvider? _roomProvider;
  VoidCallback? _authSettingsListener;
  bool _splashAnimDone = false;
  bool _splashRemoved = false;

  void _handleSplashCompleted() {
    if (!mounted || _splashAnimDone) return;
    setState(() {
      _splashAnimDone = true;
    });
  }

  @override
  void initState() {
    super.initState();
    AppLogger.info('Startup', 'MusicAppBootstrap initState()');
    _initServices();
  }

  @override
  void dispose() {
    if (_authSettingsListener != null && _authProvider != null) {
      _authProvider!.removeListener(_authSettingsListener!);
    }
    _roomProvider?.dispose();
    _authProvider?.dispose();
    _audioProvider?.dispose();
    AppHttpClient.instance.dispose();
    super.dispose();
  }

  Future<void> _initServices() async {
    // 0. Initialize Firebase Core for Native Auth & Messaging
    try {
      debugPrint('[Startup] Initializing Firebase Core...');
      await Firebase.initializeApp();
      debugPrint('[Startup] Firebase Core initialized.');
    } catch (e, stack) {
      debugPrint('[Startup] Firebase Core initialization: $e\n$stack');
    }

    // 1. Initialize Supabase for backend Cloud sync
    try {
      debugPrint('[Startup] Initializing Supabase...');
      await SupabaseService.initialize();
      debugPrint('[Startup] Supabase initialized.');
    } catch (e, stack) {
      debugPrint('[Startup] Supabase initialization failed: $e\n$stack');
    }

    // 2. Initialize Firebase Cloud Messaging & Notifications
    try {
      debugPrint('[Startup] Initializing NotificationService...');
      await NotificationService.instance.initialize();
      debugPrint('[Startup] NotificationService initialized.');
    } catch (e, stack) {
      debugPrint('[Startup] NotificationService initialization failed: $e\n$stack');
    }

    // 3. Initialize AI Services, Hive cache & persistent settings
    try {
      await HiveCacheService.init();
    } catch (_) {}
    try {
      await MoodRecommendationEngine.initApiKey();
    } catch (_) {}

    // 4. Clean image cache if needed on boot (preserve HomeSectionCacheStore for 10-minute validity)
    try {
      PaintingBinding.instance.imageCache.clear();
      PaintingBinding.instance.imageCache.clearLiveImages();
    } catch (_) {}

    // 5. Initialize native AudioService
    MyAudioHandler handler;
    try {
      debugPrint('[Startup] Initializing native AudioService...');
      handler = await AudioService.init(
        builder: () => MyAudioHandler(),
        config: const AudioServiceConfig(
          androidNotificationChannelId: 'com.musicapp.channel.audio',
          androidNotificationChannelName: 'Swarva Playback',
          androidNotificationOngoing: true,
          androidStopForegroundOnPause: true,
          androidNotificationIcon: 'drawable/ic_launcher_monochrome',
          notificationColor: AppColors.primary,
        ),
      );
      debugPrint('[Startup] AudioService successfully initialized.');
    } catch (e, stack) {
      debugPrint('[Startup] AudioService.init failed, falling back to local player: $e\n$stack');
      // Graceful fallback to standalone handler so playback is never completely blocked
      handler = MyAudioHandler();
    }

    if (mounted) {
      final audio = AudioProvider(handler);
      final room = RoomProvider();
      final auth = AuthProvider();
      room.attachAudioProvider(audio);

      // Track listener reference so it is cleanly removed on dispose
      void syncSettings() {
        final settings = auth.settings;
        audio.setAutoplay(settings.autoplayEnabled);
        audio.setCrossfadeSeconds(settings.crossfadeSeconds.toDouble());
      }

      _authSettingsListener = syncSettings;
      auth.addListener(syncSettings);

      setState(() {
        _audioProvider = audio;
        _authProvider = auth;
        _roomProvider = room;
      });
      AppLogger.info('Startup', 'Providers mounted, rendering HomeScreen.');
    } else {
      await handler.dispose();
    }
  }

  @override
  Widget build(BuildContext context) {
    final servicesReady =
        _audioProvider != null && _authProvider != null && _roomProvider != null;
    final shouldFadeOut = servicesReady && _splashAnimDone;

    // Frame 1 paints SwarvaSplashScreen immediately; once services are ready,
    // MusicApp pre-mounts quietly underneath so the 3D splash cross-fades out
    // cleanly right after its morph choreography completes.
    return Stack(
      textDirection: TextDirection.ltr,
      alignment: Alignment.topLeft,
      children: [
        if (servicesReady)
          MultiProvider(
            key: const ValueKey('swarva-providers'),
            providers: [
              ChangeNotifierProvider.value(value: _audioProvider!),
              ChangeNotifierProvider.value(value: _authProvider!),
              ChangeNotifierProvider.value(value: _roomProvider!),
            ],
            child: const MusicApp(),
          )
        else
          const ColoredBox(
            key: ValueKey('swarva-canvas-placeholder'),
            color: Colors.white,
            child: SizedBox.expand(),
          ),
        if (!_splashRemoved)
          Positioned.fill(
            key: const ValueKey('swarva-splash-overlay'),
            child: IgnorePointer(
              ignoring: shouldFadeOut,
              child: AnimatedOpacity(
                opacity: shouldFadeOut ? 0.0 : 1.0,
                duration: const Duration(milliseconds: 420),
                curve: Curves.easeOutCubic,
                onEnd: () {
                  if (shouldFadeOut && mounted) {
                    setState(() {
                      _splashRemoved = true;
                    });
                  }
                },
                child: MediaQuery.fromView(
                  view: View.of(context),
                  child: Directionality(
                    textDirection: TextDirection.ltr,
                    child: SwarvaSplashScreen(
                      onCompleted: _handleSplashCompleted,
                    ),
                  ),
                ),
              ),
            ),
          ),
      ],
    );
  }
}

class MusicApp extends StatelessWidget {
  const MusicApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'SWARVA',
      navigatorKey: NotificationService.navigatorKey,
      debugShowCheckedModeBanner: false,
      theme: AppTheme.lightTheme,
      home: const HomeScreen(),
    );
  }
}
