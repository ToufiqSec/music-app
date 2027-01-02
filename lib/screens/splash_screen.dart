import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../theme/app_colors.dart';
import '../widgets/swarva_brand_logo.dart';

/// SWARVA Official Launch Splash Screen (White, Sky-Blue & Black theme).
class SwarvaSplashScreen extends StatefulWidget {
  const SwarvaSplashScreen({super.key});

  @override
  State<SwarvaSplashScreen> createState() => _SwarvaSplashScreenState();
}

class _SwarvaSplashScreenState extends State<SwarvaSplashScreen>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller;
  late final Animation<double> _iconScale;
  late final Animation<double> _iconOpacity;
  late final Animation<double> _textOpacity;
  late final Animation<double> _textSlide;

  @override
  void initState() {
    super.initState();

    _controller = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 900),
    );

    _iconScale = Tween<double>(begin: 0.90, end: 1.0).animate(
      CurvedAnimation(
        parent: _controller,
        curve: const Interval(0.0, 0.60, curve: Curves.easeOutCubic),
      ),
    );

    _iconOpacity = Tween<double>(begin: 0.0, end: 1.0).animate(
      CurvedAnimation(
        parent: _controller,
        curve: const Interval(0.0, 0.50, curve: Curves.easeOut),
      ),
    );

    _textOpacity = Tween<double>(begin: 0.0, end: 1.0).animate(
      CurvedAnimation(
        parent: _controller,
        curve: const Interval(0.35, 0.85, curve: Curves.easeOut),
      ),
    );

    _textSlide = Tween<double>(begin: 8.0, end: 0.0).animate(
      CurvedAnimation(
        parent: _controller,
        curve: const Interval(0.35, 0.85, curve: Curves.easeOutCubic),
      ),
    );

    _controller.forward();
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final reduceMotion = MediaQuery.of(context).disableAnimations;

    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: const SystemUiOverlayStyle(
        statusBarColor: Colors.transparent,
        statusBarIconBrightness: Brightness.dark,
        statusBarBrightness: Brightness.light,
        systemNavigationBarColor: Colors.transparent,
        systemNavigationBarIconBrightness: Brightness.dark,
      ),
      child: Scaffold(
        backgroundColor: Colors.white,
        body: Stack(
          fit: StackFit.expand,
          children: [
            const Positioned.fill(
              child: DecoratedBox(
                decoration: BoxDecoration(
                  gradient: RadialGradient(
                    center: Alignment(0.0, -0.08),
                    radius: 0.9,
                    colors: [
                      Color(0xFFE0F2FE), // Soft sky-blue halo
                      Color(0xFFF7FBFF),
                      Color(0xFFFFFFFF),
                    ],
                    stops: [0.0, 0.55, 1.0],
                  ),
                ),
              ),
            ),
            Center(
              child: reduceMotion
                  ? _buildStaticContent()
                  : AnimatedBuilder(
                      animation: _controller,
                      builder: (context, child) => _buildAnimatedContent(),
                    ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildIconBadge() {
    return Container(
      width: 132,
      height: 132,
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(34),
        border: Border.all(color: const Color(0xFFD6E6F5), width: 1.5),
        boxShadow: const [
          BoxShadow(
            color: Color(0x2B0EA5E9),
            blurRadius: 34,
            offset: Offset(0, 14),
          ),
        ],
      ),
      padding: const EdgeInsets.all(14),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(22),
        child: Image.asset(
          'assets/icon/splash_icon.png',
          fit: BoxFit.contain,
          filterQuality: FilterQuality.high,
          errorBuilder: (_, __, ___) => const Center(
            child: SwarvaBrandLogo(
              markHeight: 38,
              showWordmark: false,
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildAnimatedContent() {
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Opacity(
          opacity: _iconOpacity.value,
          child: Transform.scale(
            scale: _iconScale.value,
            child: _buildIconBadge(),
          ),
        ),
        const SizedBox(height: 22),
        Opacity(
          opacity: _textOpacity.value,
          child: Transform.translate(
            offset: Offset(0, _textSlide.value),
            child: const Text(
              'SWARVA',
              style: TextStyle(
                color: AppColors.swarvaBlack,
                fontSize: 28,
                fontWeight: FontWeight.w800,
                letterSpacing: 5.0,
              ),
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildStaticContent() {
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        _buildIconBadge(),
        const SizedBox(height: 22),
        const Text(
          'SWARVA',
          style: TextStyle(
            color: AppColors.swarvaBlack,
            fontSize: 28,
            fontWeight: FontWeight.w800,
            letterSpacing: 5.0,
          ),
        ),
      ],
    );
  }
}
