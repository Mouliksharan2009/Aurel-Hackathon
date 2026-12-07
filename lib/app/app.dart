import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';

import '../core/app_controller.dart';
import 'router.dart';
import 'theme/aur_colors.dart';
import 'theme/aur_theme.dart';

class AurelApp extends StatefulWidget {
  const AurelApp({super.key});

  @override
  State<AurelApp> createState() => _AurelAppState();
}

class _AurelAppState extends State<AurelApp> {
  late final router = createAurelRouter();

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      final app = context.read<AppController>();
      unawaited(app.initializeDevice());
      unawaited(app.initializeAccount());
    });
  }

  @override
  Widget build(BuildContext context) {
    final darkMode = context.select<AppController, bool>((app) => app.settings.darkMode);
    return MaterialApp.router(
      title: 'AUREL',
      debugShowCheckedModeBanner: false,
      routerConfig: router,
      theme: buildAurTheme(Brightness.light),
      darkTheme: buildAurTheme(Brightness.dark),
      themeMode: darkMode ? ThemeMode.dark : ThemeMode.light,
      builder: (context, child) {
        final media = MediaQuery.of(context);
        final palette = darkMode ? AurPalette.dark : AurPalette.light;
        final overlayStyle = (darkMode ? SystemUiOverlayStyle.light : SystemUiOverlayStyle.dark)
            .copyWith(
          statusBarColor: Colors.transparent,
          systemNavigationBarColor: palette.bg,
          systemNavigationBarIconBrightness: darkMode ? Brightness.light : Brightness.dark,
        );
        return AnnotatedRegion<SystemUiOverlayStyle>(
          value: overlayStyle,
          child: MediaQuery(
            data: media.copyWith(
              textScaler: media.textScaler.clamp(minScaleFactor: 0.9, maxScaleFactor: 1.18),
            ),
            child: child ?? const SizedBox.shrink(),
          ),
        );
      },
    );
  }
}
