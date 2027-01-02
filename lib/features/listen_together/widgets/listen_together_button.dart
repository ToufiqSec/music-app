import 'dart:ui';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';
import '../../../theme/app_colors.dart';
import '../providers/room_provider.dart';
import '../screens/listen_together_entry_screen.dart';
import '../screens/room_screen.dart';

/// Reusable Header Button for Listen Together (Spec Section 8).
/// Can be positioned anywhere in the app (e.g. Home screen header).
/// Displays a green pulsing active indicator when user is currently in a room.
class ListenTogetherButton extends StatelessWidget {
  final double size;

  const ListenTogetherButton({
    super.key,
    this.size = 19.0,
  });

  @override
  Widget build(BuildContext context) {
    final roomProvider = context.watch<RoomProvider>();
    final isInRoom = roomProvider.isInRoom;
    final tooltipText = isInRoom
        ? 'Current Room (${roomProvider.currentRoom?.code})'
        : 'Listen Together';

    return Semantics(
      button: true,
      label: tooltipText,
      child: Tooltip(
        message: tooltipText,
        child: Material(
          color: Colors.transparent,
          child: InkWell(
            onTap: () {
              HapticFeedback.lightImpact();
              if (isInRoom) {
                Navigator.of(context).push(
                  MaterialPageRoute(builder: (_) => const RoomScreen()),
                );
              } else {
                Navigator.of(context).push(
                  MaterialPageRoute(builder: (_) => const ListenTogetherEntryScreen()),
                );
              }
            },
            borderRadius: BorderRadius.circular(19),
            child: Container(
              width: 38,
              height: 38,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                boxShadow: [
                  const BoxShadow(
                    color: Color(0x240A3660),
                    blurRadius: 12,
                    offset: Offset(0, 4),
                  ),
                  if (isInRoom)
                    const BoxShadow(
                      color: Color(0x400EA5E9),
                      blurRadius: 12,
                    ),
                ],
              ),
              child: ClipOval(
                child: BackdropFilter(
                  filter: ImageFilter.blur(sigmaX: 14, sigmaY: 14),
                  child: Container(
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      gradient: LinearGradient(
                        begin: Alignment.topLeft,
                        end: Alignment.bottomRight,
                        colors: [
                          Colors.white.withValues(alpha: 0.48),
                          Colors.white.withValues(alpha: 0.26),
                        ],
                      ),
                      border: Border.all(
                        color: isInRoom
                            ? AppColors.swarvaSky
                            : Colors.white.withValues(alpha: 0.80),
                        width: 1.2,
                      ),
                    ),
                    child: Stack(
                      alignment: Alignment.center,
                      clipBehavior: Clip.none,
                      children: [
                        Icon(
                          Icons.speaker_group_rounded,
                          color: isInRoom ? AppColors.swarvaSkyDeep : AppColors.swarvaBlack,
                          size: size,
                        ),
                        if (isInRoom)
                          Positioned(
                            right: 5,
                            top: 5,
                            child: Container(
                              width: 8,
                              height: 8,
                              decoration: const BoxDecoration(
                                color: AppColors.success,
                                shape: BoxShape.circle,
                                boxShadow: [
                                  BoxShadow(
                                    color: AppColors.success,
                                    blurRadius: 5,
                                    spreadRadius: 1,
                                  ),
                                ],
                              ),
                            ),
                          ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
