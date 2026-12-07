import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../app/theme/aur_colors.dart';
import '../../app/theme/aur_type.dart';
import 'aur_waveform.dart';

enum OrbState { idle, connecting, listening, thinking, speaking, interrupted, muted }

class AurOrb extends StatefulWidget {
  const AurOrb({
    super.key,
    required this.state,
    this.size = 232,
    this.onTap,
    this.label,
  });

  final OrbState state;
  final double size;
  final VoidCallback? onTap;
  final String? label;

  @override
  State<AurOrb> createState() => _AurOrbState();
}

class _AurOrbState extends State<AurOrb> with SingleTickerProviderStateMixin {
  late final AnimationController _controller;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      vsync: this,
      duration: const Duration(seconds: 7),
    )..repeat();
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  bool get _isLive => widget.state == OrbState.listening || widget.state == OrbState.speaking;

  String get _label {
    if (widget.label != null) return widget.label!;
    return switch (widget.state) {
      OrbState.idle => 'Tap to talk',
      OrbState.connecting => 'Connecting',
      OrbState.listening => 'Listening',
      OrbState.thinking => 'Thinking',
      OrbState.speaking => 'Speaking',
      OrbState.interrupted => 'Interrupted',
      OrbState.muted => 'Muted',
    };
  }

  @override
  Widget build(BuildContext context) {
    final aur = context.aur;
    final size = widget.size;
    return Semantics(
      button: widget.onTap != null,
      label: 'AUREL voice assistant, ${_label.toLowerCase()}',
      child: GestureDetector(
        onTap: widget.onTap,
        child: SizedBox(
          width: size,
          height: size,
          child: AnimatedBuilder(
            animation: _controller,
            builder: (context, child) {
              return CustomPaint(
                painter: _OrbPainter(
                  progress: _controller.value,
                  color: aur.brass,
                  state: widget.state,
                  isDark: aur.isDark,
                ),
                child: Center(child: _buildCenter(context, aur, size)),
              );
            },
          ),
        ),
      ),
    );
  }

  Widget _buildCenter(BuildContext context, AurPalette aur, double size) {
    final discSize = size * 0.66;
    final isSpeaking = widget.state == OrbState.speaking;
    final isListening = widget.state == OrbState.listening;
    final isThinking = widget.state == OrbState.thinking;
    final isConnecting = widget.state == OrbState.connecting;
    final isMuted = widget.state == OrbState.muted;

    return Container(
      width: discSize,
      height: discSize,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        gradient: RadialGradient(
          center: const Alignment(-0.2, -0.45),
          radius: 0.95,
          colors: [
            aur.surfaceHigh.withValues(alpha: 0.98),
            aur.surface,
            aur.bg,
          ],
          stops: const [0, 0.62, 1],
        ),
        border: Border.all(
          color: aur.brass.withValues(alpha: isSpeaking || isListening ? 0.5 : 0.2),
        ),
        boxShadow: [
          BoxShadow(
            color: aur.brass.withValues(alpha: isSpeaking ? 0.20 : 0.09),
            blurRadius: size * 0.22,
            spreadRadius: 2,
          ),
        ],
      ),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          if (isThinking)
            _ThinkingDots(progress: _controller.value, color: aur.brass)
          else if (isConnecting)
            SizedBox(
              width: 24,
              height: 24,
              child: CircularProgressIndicator(
                strokeWidth: 1.5,
                color: aur.brass.withValues(alpha: 0.8),
              ),
            )
          else if (isSpeaking || isListening)
            SizedBox(
              width: discSize * 0.55,
              child: AurWaveform(
                height: discSize * 0.34,
                barCount: 13,
                barWidth: 3,
                gap: 4,
                color: aur.brass,
                secondaryColor: aur.brassSoft,
                animate: _isLive,
                maxHeightFactor: isSpeaking ? 0.98 : 0.7,
                energy: isSpeaking ? 1.05 : 0.8,
              ),
            )
          else if (isMuted)
            Icon(Icons.mic_off_rounded, size: 28, color: aur.danger)
          else
            Icon(
              Icons.mic_none_rounded,
              size: 30,
              color: aur.isDark ? aur.brassSoft : aur.brass,
            ),
          const SizedBox(height: 12),
          Text(
            _label.toUpperCase(),
            style: AurType.label(
              context,
              size: 8.5,
              letterSpacing: 2.4,
              color: isMuted ? aur.danger : aur.inkMuted,
            ),
          ),
        ],
      ),
    );
  }
}

class _ThinkingDots extends StatelessWidget {
  const _ThinkingDots({required this.progress, required this.color});
  final double progress;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: List.generate(3, (i) {
        final phase = (progress * 3 - i * 0.18) % 1;
        final opacity = 0.25 + (math.sin(phase * math.pi) * 0.75);
        return Container(
          width: 6,
          height: 6,
          margin: const EdgeInsets.symmetric(horizontal: 4),
          decoration: BoxDecoration(
            color: color.withValues(alpha: opacity.clamp(0.2, 1)),
            shape: BoxShape.circle,
          ),
        );
      }),
    );
  }
}

class _OrbPainter extends CustomPainter {
  const _OrbPainter({
    required this.progress,
    required this.color,
    required this.state,
    required this.isDark,
  });

  final double progress;
  final Color color;
  final OrbState state;
  final bool isDark;

  bool get _active => state == OrbState.listening || state == OrbState.speaking;

  @override
  void paint(Canvas canvas, Size size) {
    final center = size.center(Offset.zero);
    final base = size.width * 0.345;

    // Ambient bloom.
    final glowPaint = Paint()
      ..shader = RadialGradient(
        colors: [
          color.withValues(alpha: _active ? 0.18 : 0.10),
          color.withValues(alpha: 0),
        ],
      ).createShader(Rect.fromCircle(center: center, radius: size.width * 0.5))
      ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 8);
    canvas.drawCircle(center, size.width * 0.5, glowPaint);

    // Two breathing rings.
    for (var ring = 0; ring < 3; ring++) {
      final offset = (progress + ring * 0.33) % 1;
      final radius = base + offset * size.width * 0.28;
      final opacity = (1 - offset) * (_active ? 0.22 : 0.12);
      final paint = Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1
        ..color = color.withValues(alpha: opacity);
      canvas.drawCircle(center, radius, paint);
    }

    // Slow dashed orbit.
    final orbitPaint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 0.8
      ..color = color.withValues(alpha: isDark ? 0.30 : 0.36);
    const segments = 52;
    final orbitRadius = base + size.width * 0.105;
    final start = progress * math.pi * 2;
    for (var i = 0; i < segments; i++) {
      if (i % 3 == 0) continue;
      final sweep = (math.pi * 2 / segments) * 0.58;
      final angle = start + (math.pi * 2 / segments) * i;
      canvas.drawArc(
        Rect.fromCircle(center: center, radius: orbitRadius),
        angle,
        sweep,
        false,
        orbitPaint,
      );
    }

    // Fine cardinal tick.
    final tickPaint = Paint()
      ..strokeWidth = 1.2
      ..strokeCap = StrokeCap.round
      ..color = color.withValues(alpha: 0.5);
    final tickRadius = base + size.width * 0.155;
    for (var i = 0; i < 4; i++) {
      final angle = start * 0.12 + (math.pi / 2) * i;
      final startPoint = Offset(
        center.dx + math.cos(angle) * tickRadius,
        center.dy + math.sin(angle) * tickRadius,
      );
      final endPoint = Offset(
        center.dx + math.cos(angle) * (tickRadius + (i == 0 ? 7 : 3)),
        center.dy + math.sin(angle) * (tickRadius + (i == 0 ? 7 : 3)),
      );
      canvas.drawLine(startPoint, endPoint, tickPaint);
    }
  }

  @override
  bool shouldRepaint(covariant _OrbPainter oldDelegate) {
    return oldDelegate.progress != progress ||
        oldDelegate.state != state ||
        oldDelegate.color != color;
  }
}
