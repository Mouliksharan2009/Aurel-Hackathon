import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../app/theme/aur_colors.dart';

/// The core AUREL audio mark: a row of living, rounded bars.
class AurWaveform extends StatefulWidget {
  const AurWaveform({
    super.key,
    this.height = 72,
    this.barCount = 31,
    this.barWidth = 3,
    this.gap = 4,
    this.color,
    this.secondaryColor,
    this.animate = true,
    this.speed = 1,
    this.minHeightFactor = 0.14,
    this.maxHeightFactor = 0.95,
    this.energy = 1,
  });

  final double height;
  final int barCount;
  final double barWidth;
  final double gap;
  final Color? color;
  final Color? secondaryColor;
  final bool animate;
  final double speed;
  final double minHeightFactor;
  final double maxHeightFactor;
  final double energy;

  @override
  State<AurWaveform> createState() => _AurWaveformState();
}

class _AurWaveformState extends State<AurWaveform> with SingleTickerProviderStateMixin {
  late final AnimationController _controller;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 2800),
    );
    if (widget.animate) _controller.repeat();
  }

  @override
  void didUpdateWidget(covariant AurWaveform oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.animate && !_controller.isAnimating) {
      _controller.repeat();
    } else if (!widget.animate && _controller.isAnimating) {
      _controller.stop();
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final aur = context.aur;
    final primary = widget.color ?? aur.brass;
    final secondary = widget.secondaryColor ?? aur.brassSoft;
    return RepaintBoundary(
      child: SizedBox(
        height: widget.height,
        child: AnimatedBuilder(
          animation: _controller,
          builder: (context, child) {
            return CustomPaint(
              painter: _WaveformPainter(
                progress: _controller.value,
                barCount: widget.barCount,
                barWidth: widget.barWidth,
                gap: widget.gap,
                primary: primary,
                secondary: secondary,
                minFactor: widget.minHeightFactor,
                maxFactor: widget.maxHeightFactor,
                energy: widget.energy,
              ),
              size: Size.infinite,
            );
          },
        ),
      ),
    );
  }
}

class _WaveformPainter extends CustomPainter {
  _WaveformPainter({
    required this.progress,
    required this.barCount,
    required this.barWidth,
    required this.gap,
    required this.primary,
    required this.secondary,
    required this.minFactor,
    required this.maxFactor,
    required this.energy,
  });

  final double progress;
  final int barCount;
  final double barWidth;
  final double gap;
  final Color primary;
  final Color secondary;
  final double minFactor;
  final double maxFactor;
  final double energy;

  @override
  void paint(Canvas canvas, Size size) {
    final totalWidth = barCount * barWidth + (barCount - 1) * gap;
    final startX = (size.width - totalWidth) / 2;
    final radius = Radius.circular(barWidth / 2);
    final shader = LinearGradient(
      begin: Alignment.centerLeft,
      end: Alignment.centerRight,
      colors: [
        primary.withValues(alpha: 0.32),
        secondary,
        primary,
        primary.withValues(alpha: 0.32),
      ],
      stops: const [0, 0.35, 0.68, 1],
    ).createShader(Rect.fromLTWH(startX, 0, totalWidth, size.height));

    final paint = Paint()..shader = shader;
    final t = progress * math.pi * 2;
    for (var i = 0; i < barCount; i++) {
      final normalized = barCount == 1 ? 0.0 : i / (barCount - 1);
      final envelope = math.sin(normalized * math.pi).clamp(0.18, 1.0);
      final wave1 = math.sin(t * 1.15 + i * 0.62) * 0.5 + 0.5;
      final wave2 = math.sin(-t * 0.8 + i * 1.27) * 0.5 + 0.5;
      final wave3 = math.sin(t * 2.1 - i * 0.41) * 0.5 + 0.5;
      final mixed = (wave1 * 0.46 + wave2 * 0.32 + wave3 * 0.22).clamp(0.0, 1.0);
      final factor = (minFactor + (maxFactor - minFactor) * mixed * (0.55 + envelope * 0.65) * energy)
          .clamp(minFactor, maxFactor);
      final barHeight = size.height * factor;
      final x = startX + i * (barWidth + gap);
      final y = (size.height - barHeight) / 2;
      canvas.drawRRect(
        RRect.fromRectAndRadius(Rect.fromLTWH(x, y, barWidth, barHeight), radius),
        paint,
      );
    }
  }

  @override
  bool shouldRepaint(covariant _WaveformPainter oldDelegate) {
    return oldDelegate.progress != progress ||
        oldDelegate.primary != primary ||
        oldDelegate.secondary != secondary ||
        oldDelegate.energy != energy;
  }
}

/// A tiny inline level meter for status pills.
class MiniWaveform extends StatelessWidget {
  const MiniWaveform({
    super.key,
    this.color,
    this.width = 22,
    this.height = 14,
    this.barCount = 5,
  });

  final Color? color;
  final double width;
  final double height;
  final int barCount;

  @override
  Widget build(BuildContext context) {
    final tint = color ?? context.aur.brass;
    return SizedBox(
      width: width,
      height: height,
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        crossAxisAlignment: CrossAxisAlignment.center,
        children: List.generate(barCount, (i) {
          final heights = [0.45, 0.9, 0.6, 1.0, 0.5];
          return Container(
            width: width / (barCount * 1.8),
            height: height * heights[i % heights.length],
            decoration: BoxDecoration(
              color: tint,
              borderRadius: BorderRadius.circular(2),
            ),
          );
        }),
      ),
    );
  }
}
