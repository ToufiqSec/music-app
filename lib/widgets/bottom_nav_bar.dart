import 'dart:ui';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../theme/app_colors.dart';

/// Floating frosted-white rounded Bottom Navigation Bar for SWARVA.
/// Matches the white, sky-blue, and black reference UI with >=48dp touch targets.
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
      child: ClipRRect(
        borderRadius: BorderRadius.circular(30),
        child: BackdropFilter(
          filter: ImageFilter.blur(sigmaX: 20, sigmaY: 20),
          child: Container(
            height: barHeight,
            decoration: BoxDecoration(
              color: Colors.white.withValues(alpha: 0.94),
              borderRadius: BorderRadius.circular(30),
              border: Border.all(
                color: AppColors.cardBorder,
                width: 1.1,
              ),
              boxShadow: const [
                BoxShadow(
                  color: Color(0x1F0B3B66),
                  blurRadius: 24,
                  offset: Offset(0, 8),
                ),
                BoxShadow(
                  color: Color(0x140EA5E9),
                  blurRadius: 16,
                  offset: Offset(0, 2),
                ),
              ],
            ),
            child: Row(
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
                                ? AppColors.swarvaSkyPale.withValues(alpha: 0.72)
                                : Colors.transparent,
                            borderRadius: BorderRadius.circular(18),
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
                                  fontWeight: isActive ? FontWeight.w700 : FontWeight.w500,
                                  color: isActive ? AppColors.swarvaSkyDeep : AppColors.textSecondary,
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
          ),
        ),
      ),
    );
  }
}
