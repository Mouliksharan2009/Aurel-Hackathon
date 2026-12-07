import 'package:flutter/material.dart';

import '../../app/theme/aur_colors.dart';
import '../../app/theme/aur_type.dart';
import '../../core/navigation.dart';

/// App-level ambient background: warm brass light, fine paper grain.
class AurBackdrop extends StatelessWidget {
  const AurBackdrop({super.key, required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) {
    final aur = context.aur;
    return DecoratedBox(
      decoration: BoxDecoration(
        color: aur.bg,
        gradient: RadialGradient(
          center: const Alignment(0.55, -0.9),
          radius: 1.15,
          colors: [
            aur.brass.withValues(alpha: aur.isDark ? 0.10 : 0.12),
            aur.bg.withValues(alpha: 0),
          ],
          stops: const [0, 0.7],
        ),
      ),
      child: Stack(
        fit: StackFit.expand,
        children: [
          Positioned(
            left: -180,
            bottom: -220,
            child: _Glow(
              color: aur.brass.withValues(alpha: aur.isDark ? 0.045 : 0.07),
              size: 480,
            ),
          ),
          IgnorePointer(
            child: CustomPaint(
              painter: _GrainPainter(
                color: aur.ink.withValues(alpha: aur.isDark ? 0.022 : 0.025),
              ),
            ),
          ),
          child,
        ],
      ),
    );
  }
}

class _Glow extends StatelessWidget {
  const _Glow({required this.color, required this.size});
  final Color color;
  final double size;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        gradient: RadialGradient(
          colors: [color, color.withValues(alpha: 0)],
        ),
      ),
    );
  }
}

/// Sparse dot texture, kept cheap and static.
class _GrainPainter extends CustomPainter {
  const _GrainPainter({required this.color});
  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()..color = color;
    const spacing = 28.0;
    for (var x = 12.0; x < size.width; x += spacing) {
      for (var y = 12.0; y < size.height; y += spacing) {
        final offset = ((y ~/ spacing) % 2) * (spacing / 2);
        canvas.drawCircle(Offset(x + offset, y), 0.7, paint);
      }
    }
  }

  @override
  bool shouldRepaint(covariant _GrainPainter oldDelegate) => oldDelegate.color != color;
}

class AurelScaffold extends StatelessWidget {
  const AurelScaffold({
    super.key,
    required this.child,
    this.bottomNavigationBar,
    this.resizeToAvoidBottomInset = true,
    this.safeTop = true,
    this.backgroundColor,
  });

  final Widget child;
  final Widget? bottomNavigationBar;
  final bool resizeToAvoidBottomInset;
  final bool safeTop;
  final Color? backgroundColor;

  @override
  Widget build(BuildContext context) {
    final aur = context.aur;
    return Scaffold(
      backgroundColor: backgroundColor ?? aur.bg,
      resizeToAvoidBottomInset: resizeToAvoidBottomInset,
      bottomNavigationBar: bottomNavigationBar,
      body: AurBackdrop(
        child: SafeArea(
          top: safeTop,
          bottom: false,
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 640),
              child: SizedBox(width: double.infinity, height: double.infinity, child: child),
            ),
          ),
        ),
      ),
    );
  }
}

class AurTopBar extends StatelessWidget {
  const AurTopBar({
    super.key,
    this.title,
    this.leading,
    this.actions = const [],
    this.onBack,
    this.showBack = false,
    this.padding = const EdgeInsets.fromLTRB(20, 8, 20, 8),
  });

  final String? title;
  final Widget? leading;
  final List<Widget> actions;
  final VoidCallback? onBack;
  final bool showBack;
  final EdgeInsets padding;

  @override
  Widget build(BuildContext context) {
    final aur = context.aur;
    return Padding(
      padding: padding,
      child: Row(
        children: [
          if (showBack)
            Padding(
              padding: const EdgeInsets.only(right: 12),
              child: GlassIconButton(
                icon: Icons.arrow_back_ios_new_rounded,
                onTap: onBack ?? () => popOrGo(context),
                size: 40,
              ),
            ),
          if (leading != null) ...[
            leading!,
            const SizedBox(width: 10),
          ],
          Expanded(
            child: title == null
                ? const SizedBox.shrink()
                : Text(
                    title!.toUpperCase(),
                    style: AurType.label(context, color: aur.inkMuted),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
          ),
          ...actions,
        ],
      ),
    );
  }
}

class GlassIconButton extends StatelessWidget {
  const GlassIconButton({
    super.key,
    required this.icon,
    this.onTap,
    this.size = 44,
    this.iconSize = 19,
    this.color,
    this.tooltip,
    this.badge,
  });

  final IconData icon;
  final VoidCallback? onTap;
  final double size;
  final double iconSize;
  final Color? color;
  final String? tooltip;
  final Widget? badge;

  @override
  Widget build(BuildContext context) {
    final aur = context.aur;
    final button = Material(
      color: aur.surface.withValues(alpha: 0.72),
      shape: const CircleBorder(),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: Container(
          width: size,
          height: size,
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            border: Border.all(color: aur.hairline.withValues(alpha: 0.9)),
          ),
          child: Stack(
            alignment: Alignment.center,
            children: [
              Icon(icon, size: iconSize, color: color ?? aur.ink),
              if (badge != null)
                Positioned(
                  right: size * 0.2,
                  top: size * 0.2,
                  child: badge!,
                ),
            ],
          ),
        ),
      ),
    );
    if (tooltip == null) return button;
    return Tooltip(message: tooltip!, child: button);
  }
}

class AurPagePadding extends StatelessWidget {
  const AurPagePadding({
    super.key,
    required this.child,
    this.horizontal = 20,
  });

  final Widget child;
  final double horizontal;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: EdgeInsets.symmetric(horizontal: horizontal),
      child: child,
    );
  }
}
