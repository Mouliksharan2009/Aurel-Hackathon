import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../../app/theme/aur_colors.dart';
import '../../shared/widgets/aur_background.dart';
import '../../shared/widgets/aur_nav_bar.dart';

class AppShell extends StatelessWidget {
  const AppShell({super.key, required this.navigationShell});

  final StatefulNavigationShell navigationShell;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      extendBody: true,
      backgroundColor: context.aur.bg,
      body: AurBackdrop(
        child: SafeArea(
          bottom: false,
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 640),
              child: SizedBox.expand(child: navigationShell),
            ),
          ),
        ),
      ),
      bottomNavigationBar: AurNavBar(
        currentIndex: navigationShell.currentIndex,
        onTap: (index) => navigationShell.goBranch(
          index,
          initialLocation: index == navigationShell.currentIndex,
        ),
      ),
    );
  }
}
