import 'dart:ui';

import 'package:flutter/material.dart';

import '../../app/theme/aur_colors.dart';
import '../../app/theme/aur_type.dart';

class AurDestination {
  const AurDestination({
    required this.label,
    required this.icon,
    required this.activeIcon,
  });

  final String label;
  final IconData icon;
  final IconData activeIcon;
}

class AurNavBar extends StatelessWidget {
  const AurNavBar({
    super.key,
    required this.currentIndex,
    required this.onTap,
    this.bottomPadding,
  });

  final int currentIndex;
  final ValueChanged<int> onTap;
  final double? bottomPadding;

  static const destinations = [
    AurDestination(
      label: 'AI',
      icon: Icons.graphic_eq_rounded,
      activeIcon: Icons.graphic_eq_rounded,
    ),
    AurDestination(
      label: 'Memory',
      icon: Icons.bookmark_border_rounded,
      activeIcon: Icons.bookmark_rounded,
    ),
    AurDestination(
      label: 'Sound',
      icon: Icons.tune_rounded,
      activeIcon: Icons.tune_rounded,
    ),
    AurDestination(
      label: 'Device',
      icon: Icons.headphones_outlined,
      activeIcon: Icons.headphones_rounded,
    ),
  ];

  @override
  Widget build(BuildContext context) {
    final aur = context.aur;
    return Padding(
      padding: EdgeInsets.fromLTRB(
        16,
        6,
        16,
        bottomPadding ?? MediaQuery.of(context).padding.bottom + 10,
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(24),
        child: BackdropFilter(
          filter: ImageFilter.blur(sigmaX: 18, sigmaY: 18),
          child: Container(
            height: 68,
            padding: const EdgeInsets.all(7),
            decoration: BoxDecoration(
              color: aur.surface.withValues(alpha: 0.86),
              borderRadius: BorderRadius.circular(24),
              border: Border.all(color: aur.hairline.withValues(alpha: 0.9)),
              boxShadow: [
                BoxShadow(
                  color: Colors.black.withValues(alpha: aur.isDark ? 0.35 : 0.08),
                  blurRadius: 30,
                  offset: const Offset(0, 10),
                ),
              ],
            ),
            child: Row(
              children: List.generate(destinations.length, (i) {
                final item = destinations[i];
                final selected = i == currentIndex;
                return Expanded(
                  child: Semantics(
                    selected: selected,
                    button: true,
                    label: item.label,
                    child: Material(
                      color: Colors.transparent,
                      borderRadius: BorderRadius.circular(17),
                      clipBehavior: Clip.antiAlias,
                      child: InkWell(
                        onTap: () => onTap(i),
                        child: AnimatedContainer(
                          duration: const Duration(milliseconds: 240),
                          curve: Curves.easeOutCubic,
                          decoration: BoxDecoration(
                            color: selected ? aur.surfaceHigh.withValues(alpha: 0.9) : Colors.transparent,
                            borderRadius: BorderRadius.circular(17),
                            border: Border.all(
                              color: selected ? aur.brass.withValues(alpha: 0.16) : Colors.transparent,
                            ),
                          ),
                          child: Column(
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: [
                              Icon(
                                selected ? item.activeIcon : item.icon,
                                size: 21,
                                color: selected ? aur.brass : aur.inkFaint,
                              ),
                              const SizedBox(height: 5),
                              Text(
                                item.label,
                                style: AurType.sansStyle(
                                  context,
                                  size: 9.5,
                                  weight: selected ? FontWeight.w600 : FontWeight.w400,
                                  color: selected ? aur.ink : aur.inkFaint,
                                  letterSpacing: 0.2,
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
