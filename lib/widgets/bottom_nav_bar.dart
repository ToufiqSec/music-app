import 'dart:ui';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../theme/app_colors.dart';

/// Semi-translucent frosted glass Bottom Navigation Bar matching the SWARVA
/// sky-blue liquid glass UI with >=48dp touch targets and soft neon active glow.
class TwilightBottomNavBar extends StatelessWidget {
  final int currentIndex;
  final ValueChanged<int> onTap;
  final List<IconData> icons;
  final List<String> labels;

  const TwilightBottomNavBar({
    super.key,
    required this.currentIndex,
    required this.onTap,
    required this.icons,
    this.labels = const ['Home', 'Search', 'Moods', 'Library', 'Albums'],
  });

  @override
  Widget build(BuildContext context) {
    final bottomSafe = MediaQuery.of(context).padding.bottom;
    const barHeight = 68.0;

    return Padding(
      padding: EdgeInsets.only(
        left: 14,
        right: 14,
        bottom: bottomSafe > 0 ? bottomSafe : 10,
        top: 4,
      ),
      child: Container(
        height: barHeight,
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(30),
          boxShadow: const [
            BoxShadow(
              color: Color(0x300A3660),
              blurRadius: 26,
              offset: Offset(0, 10),
            ),
            BoxShadow(
              color: Color(0x200EA5E9),
              blurRadius: 18,
              offset: Offset(0, 2),
            ),
          ],
        ),
        child: ClipRRect(
          borderRadius: BorderRadius.circular(30),
          child: BackdropFilter(
            filter: ImageFilter.blur(sigmaX: 24, sigmaY: 24),
            child: Container(
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(30),
                gradient: LinearGradient(
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                  colors: [
                    Colors.white.withValues(alpha: 0.44),
                    Colors.white.withValues(alpha: 0.24),
                  ],
                ),
                border: Border.all(
                  color: Colors.white.withValues(alpha: 0.80),
                  width: 1.25,
                ),
              ),
              child: Stack(
                children: [
                  // Soft top specular rim sheen
                  Positioned(
                    top: 0,
                    left: 24,
                    right: 24,
                    height: 1.2,
                    child: IgnorePointer(
                      child: DecoratedBox(
                        decoration: BoxDecoration(
                          gradient: LinearGradient(
                            colors: [
                              Colors.white.withValues(alpha: 0.0),
                              Colors.white.withValues(alpha: 0.85),
                              Colors.white.withValues(alpha: 0.0),
                            ],
                          ),
                        ),
                      ),
                    ),
                  ),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                    children: List.generate(icons.length, (index) {
                      final isActive = index == currentIndex;
                      final label = index < labels.length ? labels[index] : 'Tab ${index + 1}';

                      return Expanded(
                        child: Semantics(
                          button: true,
                          selected: isActive,
                          label: '$label tab',
                          child: GestureDetector(
                            behavior: HitTestBehavior.opaque,
                            onTap: () {
                              if (!isActive) {
                                HapticFeedback.lightImpact();
                                onTap(index);
                              }
                            },
                            child: Container(
                              constraints: const BoxConstraints(minHeight: 48, minWidth: 48),
                              alignment: Alignment.center,
                              child: AnimatedContainer(
                                duration: const Duration(milliseconds: 220),
                                curve: Curves.easeOutCubic,
                                padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 6),
                                decoration: BoxDecoration(
                                  color: isActive
                                      ? Colors.white.withValues(alpha: 0.42)
                                      : Colors.transparent,
                                  borderRadius: BorderRadius.circular(18),
                                  border: isActive
                                      ? Border.all(
                                          color: Colors.white.withValues(alpha: 0.72),
                                          width: 0.9,
                                        )
                                      : null,
                                  boxShadow: isActive
                                      ? const [
                                          BoxShadow(
                                            color: Color(0x280EA5E9),
                                            blurRadius: 12,
                                            offset: Offset(0, 2),
                                          ),
                                        ]
                                      : null,
                                ),
                                child: Column(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    Icon(
                                      icons[index],
                                      size: 23,
                                      color: isActive ? AppColors.swarvaSky : AppColors.swarvaBlack,
                                    ),
                                    const SizedBox(height: 2),
                                    Text(
                                      label,
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: TextStyle(
                                        fontSize: 10.5,
                                        fontWeight: isActive ? FontWeight.w700 : FontWeight.w600,
                                        color: isActive ? AppColors.swarvaSkyDeep : const Color(0xFF1E293B),
                                        height: 1.0,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ),
                          ),
                        ),
                      );
                    }),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
