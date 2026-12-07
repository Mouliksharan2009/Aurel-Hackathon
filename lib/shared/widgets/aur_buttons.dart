import 'package:flutter/material.dart';

import '../../app/theme/aur_colors.dart';
import '../../app/theme/aur_type.dart';

enum AurButtonStyle { primary, accent, secondary, ghost, danger }

class AurButton extends StatelessWidget {
  const AurButton({
    super.key,
    required this.label,
    required this.onTap,
    this.icon,
    this.trailingIcon,
    this.style = AurButtonStyle.primary,
    this.loading = false,
    this.enabled = true,
    this.expand = false,
    this.small = false,
  });

  final String label;
  final VoidCallback? onTap;
  final IconData? icon;
  final IconData? trailingIcon;
  final AurButtonStyle style;
  final bool loading;
  final bool enabled;
  final bool expand;
  final bool small;

  @override
  Widget build(BuildContext context) {
    final aur = context.aur;
    final isEnabled = enabled && !loading && onTap != null;

    late final Color background;
    late final Color foreground;
    Border? border;

    switch (style) {
      case AurButtonStyle.primary:
        background = aur.ink;
        foreground = aur.bg;
      case AurButtonStyle.accent:
        background = const Color(0xFFD9B873);
        foreground = const Color(0xFF171208);
      case AurButtonStyle.secondary:
        background = Colors.transparent;
        foreground = aur.ink;
        border = Border.all(color: aur.hairline);
      case AurButtonStyle.ghost:
        background = Colors.transparent;
        foreground = aur.ink;
      case AurButtonStyle.danger:
        background = aur.dangerSoft;
        foreground = aur.danger;
        border = Border.all(color: aur.danger.withValues(alpha: 0.25));
    }

    final content = loading
        ? SizedBox(
            width: 18,
            height: 18,
            child: CircularProgressIndicator(
              strokeWidth: 1.8,
              color: foreground,
            ),
          )
        : Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              if (icon != null) ...[
                Icon(icon, size: 18, color: foreground),
                const SizedBox(width: 9),
              ],
              Flexible(
                child: Text(
                  label,
                  style: AurType.sansStyle(
                    context,
                    size: small ? 12 : 14,
                    weight: FontWeight.w600,
                    color: foreground,
                    letterSpacing: 0.1,
                  ),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
              ),
              if (trailingIcon != null) ...[
                const SizedBox(width: 9),
                Icon(trailingIcon, size: 17, color: foreground),
              ],
            ],
          );

    final button = Opacity(
      opacity: isEnabled ? 1 : 0.4,
      child: Material(
        color: background,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(small ? 12 : 16),
          side: border?.top ?? BorderSide.none,
        ),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: isEnabled ? onTap : null,
          child: Container(
            height: small ? 40 : 54,
            padding: EdgeInsets.symmetric(horizontal: small ? 16 : 22),
            alignment: Alignment.center,
            child: content,
          ),
        ),
      ),
    );

    return expand ? SizedBox(width: double.infinity, child: button) : button;
  }
}

/// Compact label + icon action, used above sheets and inside cards.
class AurTextAction extends StatelessWidget {
  const AurTextAction({
    super.key,
    required this.label,
    required this.onTap,
    this.icon,
    this.color,
  });

  final String label;
  final VoidCallback onTap;
  final IconData? icon;
  final Color? color;

  @override
  Widget build(BuildContext context) {
    final aur = context.aur;
    final tint = color ?? aur.brassText;
    return Material(
      color: Colors.transparent,
      child: InkWell(
        borderRadius: BorderRadius.circular(8),
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 6, horizontal: 2),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              if (icon != null) ...[
                Icon(icon, size: 15, color: tint),
                const SizedBox(width: 5),
              ],
              Text(
                label,
                style: AurType.sansStyle(
                  context,
                  size: 12.5,
                  weight: FontWeight.w500,
                  color: tint,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class AurIconAction extends StatelessWidget {
  const AurIconAction({
    super.key,
    required this.icon,
    required this.onTap,
    this.tooltip,
    this.color,
    this.size = 38,
    this.background,
  });

  final IconData icon;
  final VoidCallback? onTap;
  final String? tooltip;
  final Color? color;
  final double size;
  final Color? background;

  @override
  Widget build(BuildContext context) {
    final aur = context.aur;
    final button = Material(
      color: background ?? aur.surfaceHigh.withValues(alpha: 0.55),
      borderRadius: BorderRadius.circular(12),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: SizedBox(
          width: size,
          height: size,
          child: Icon(icon, size: size * 0.44, color: color ?? aur.inkMuted),
        ),
      ),
    );
    return tooltip == null ? button : Tooltip(message: tooltip!, child: button);
  }
}

class AurPillButton extends StatelessWidget {
  const AurPillButton({
    super.key,
    required this.label,
    required this.onTap,
    this.isActive = false,
    this.icon,
  });

  final String label;
  final VoidCallback onTap;
  final bool isActive;
  final IconData? icon;

  @override
  Widget build(BuildContext context) {
    final aur = context.aur;
    return Material(
      color: isActive ? aur.ink : Colors.transparent,
      shape: StadiumBorder(
        side: BorderSide(color: isActive ? Colors.transparent : aur.hairline),
      ),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 9),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              if (icon != null) ...[
                Icon(icon, size: 14, color: isActive ? aur.bg : aur.inkMuted),
                const SizedBox(width: 6),
              ],
              Text(
                label,
                style: AurType.sansStyle(
                  context,
                  size: 12.5,
                  weight: FontWeight.w500,
                  color: isActive ? aur.bg : aur.inkMuted,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
