import 'dart:async';

import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';

import '../../app/theme/aur_colors.dart';
import '../../app/theme/aur_type.dart';
import '../../core/app_controller.dart';
import '../../shared/widgets/aur_background.dart';
import '../../shared/widgets/aur_common.dart';
import '../../shared/widgets/aur_waveform.dart';

class SplashScreen extends StatefulWidget {
  const SplashScreen({super.key});

  @override
  State<SplashScreen> createState() => _SplashScreenState();
}

class _SplashScreenState extends State<SplashScreen> with SingleTickerProviderStateMixin {
  late final AnimationController _controller;
  late final Animation<double> _fade;
  Timer? _timer;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1100),
    )..forward();
    _fade = CurvedAnimation(parent: _controller, curve: Curves.easeOutCubic);
    _timer = Timer(const Duration(milliseconds: 2200), _navigate);
  }

  void _navigate() {
    if (!mounted) return;
    final app = context.read<AppController>();
    context.go(app.onboardingComplete ? '/ai' : '/welcome');
  }

  @override
  void dispose() {
    _timer?.cancel();
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final aur = context.aur;
    return AurelScaffold(
      child: FadeTransition(
        opacity: _fade,
        child: Column(
          children: [
            const Spacer(flex: 4),
            Center(
              child: Column(
                children: [
                  const AurelLogo(size: 27),
                  const SizedBox(height: 40),
                  SizedBox(
                    width: 210,
                    child: AurWaveform(
                      height: 48,
                      barCount: 23,
                      barWidth: 2.4,
                      gap: 4.5,
                      color: aur.brass,
                      secondaryColor: aur.brassSoft,
                      minHeightFactor: 0.1,
                      maxHeightFactor: 0.65,
                    ),
                  ),
                  const SizedBox(height: 34),
                  Text(
                    'Hear differently.',
                    style: AurType.display(
                      context,
                      size: 40,
                      height: 1,
                      color: aur.ink,
                    ),
                  ),
                  const SizedBox(height: 6),
                  Text(
                    'Remember what matters.',
                    style: AurType.display(
                      context,
                      size: 40,
                      height: 1,
                      color: aur.inkMuted,
                      style: FontStyle.italic,
                    ),
                  ),
                ],
              ),
            ),
            const Spacer(flex: 5),
            Text(
              'AUDIO-FIRST  ·  PRIVATE BY DESIGN',
              style: AurType.label(context, size: 8.5, letterSpacing: 2.2, color: aur.inkFaint),
            ),
            const SizedBox(height: 26),
          ],
        ),
      ),
    );
  }
}
