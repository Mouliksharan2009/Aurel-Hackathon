import 'package:flutter/material.dart';

import '../../app/theme/aur_colors.dart';
import '../../app/theme/aur_type.dart';
import 'aur_buttons.dart';
import 'aur_waveform.dart';

class AurCard extends StatelessWidget {
  const AurCard({
    super.key,
    required this.child,
    this.padding = const EdgeInsets.all(18),
    this.onTap,
    this.color,
    this.borderColor,
    this.radius = 20,
    this.clipBehavior = Clip.antiAlias,
  });

  final Widget child;
  final EdgeInsets padding;
  final VoidCallback? onTap;
  final Color? color;
  final Color? borderColor;
  final double radius;
  final Clip clipBehavior;

  @override
  Widget build(BuildContext context) {
    final aur = context.aur;
    final decorated = Container(
      decoration: BoxDecoration(
        color: color ?? aur.surface.withValues(alpha: 0.82),
        borderRadius: BorderRadius.circular(radius),
        border: Border.all(color: borderColor ?? aur.hairline.withValues(alpha: 0.85)),
      ),
      clipBehavior: clipBehavior,
      child: onTap == null
          ? Padding(padding: padding, child: child)
          : Material(
              color: Colors.transparent,
              child: InkWell(
                onTap: onTap,
                child: Padding(padding: padding, child: child),
              ),
            ),
    );
    return decorated;
  }
}

class AurSectionLabel extends StatelessWidget {
  const AurSectionLabel({super.key, required this.label, this.trailing});

  final String label;
  final Widget? trailing;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 11),
      child: Row(
        children: [
          Expanded(
            child: Text(
              label.toUpperCase(),
              style: AurType.label(context),
            ),
          ),
          ?trailing,
        ],
      ),
    );
  }
}

class AurPageHeader extends StatelessWidget {
  const AurPageHeader({
    super.key,
    this.eyebrow,
    required this.title,
    this.subtitle,
    this.trailing,
    this.padding = const EdgeInsets.fromLTRB(20, 20, 20, 0),
  });

  final String? eyebrow;
  final String title;
  final String? subtitle;
  final Widget? trailing;
  final EdgeInsets padding;

  @override
  Widget build(BuildContext context) {
    final aur = context.aur;
    return Padding(
      padding: padding,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (eyebrow != null) ...[
            Text(eyebrow!.toUpperCase(), style: AurType.label(context)),
            const SizedBox(height: 12),
          ],
          Row(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              Expanded(
                child: Text(
                  title,
                  style: AurType.display(context, size: 44, height: 0.95),
                ),
              ),
              if (trailing != null) ...[
                const SizedBox(width: 12),
                trailing!,
              ],
            ],
          ),
          if (subtitle != null) ...[
            const SizedBox(height: 10),
            Text(
              subtitle!,
              style: AurType.sansStyle(context, size: 13.5, color: aur.inkMuted, height: 1.5),
            ),
          ],
        ],
      ),
    );
  }
}

class AurChip extends StatelessWidget {
  const AurChip({
    super.key,
    required this.label,
    this.icon,
    this.color,
    this.leadingDot = false,
    this.pulse = false,
    this.compact = false,
    this.onTap,
  });

  final String label;
  final IconData? icon;
  final Color? color;
  final bool leadingDot;
  final bool pulse;
  final bool compact;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final aur = context.aur;
    final tint = color ?? aur.brass;
    final content = Container(
      padding: EdgeInsets.symmetric(
        horizontal: compact ? 9 : 11,
        vertical: compact ? 5 : 7,
      ),
      decoration: BoxDecoration(
        color: tint.withValues(alpha: aur.isDark ? 0.10 : 0.10),
        borderRadius: BorderRadius.circular(999),
        border: Border.all(color: tint.withValues(alpha: 0.22)),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (leadingDot) ...[
            _PulseDot(color: tint, pulse: pulse, size: compact ? 5 : 6),
            const SizedBox(width: 6),
          ],
          if (icon != null) ...[
            Icon(icon, size: compact ? 11 : 13, color: tint),
            const SizedBox(width: 5),
          ],
          Text(
            label,
            style: AurType.sansStyle(
              context,
              size: compact ? 10.5 : 11.5,
              weight: FontWeight.w500,
              color: tint,
            ),
          ),
        ],
      ),
    );
    if (onTap == null) return content;
    return GestureDetector(onTap: onTap, child: content);
  }
}

class _PulseDot extends StatefulWidget {
  const _PulseDot({required this.color, required this.pulse, required this.size});
  final Color color;
  final bool pulse;
  final double size;

  @override
  State<_PulseDot> createState() => _PulseDotState();
}

class _PulseDotState extends State<_PulseDot> with SingleTickerProviderStateMixin {
  late final AnimationController _c;

  @override
  void initState() {
    super.initState();
    _c = AnimationController(vsync: this, duration: const Duration(milliseconds: 1800));
    if (widget.pulse) _c.repeat();
  }

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: _c,
      builder: (context, child) {
        final scale = widget.pulse ? 0.8 + (_c.value * 0.35) : 1.0;
        return Container(
          width: widget.size,
          height: widget.size,
          decoration: BoxDecoration(
            color: widget.color.withValues(alpha: widget.pulse ? (1 - _c.value * 0.4) : 1),
            shape: BoxShape.circle,
            boxShadow: widget.pulse
                ? [
                    BoxShadow(
                      color: widget.color.withValues(alpha: 0.35),
                      blurRadius: 6 * scale,
                      spreadRadius: 2 * scale,
                    ),
                  ]
                : null,
          ),
        );
      },
    );
  }
}

class AurSegmentedControl<T> extends StatelessWidget {
  const AurSegmentedControl({
    super.key,
    required this.values,
    required this.selected,
    required this.labelBuilder,
    required this.onChanged,
    this.padding = const EdgeInsets.all(4),
  });

  final List<T> values;
  final T selected;
  final String Function(T) labelBuilder;
  final ValueChanged<T> onChanged;
  final EdgeInsets padding;

  @override
  Widget build(BuildContext context) {
    final aur = context.aur;
    return Container(
      padding: padding,
      decoration: BoxDecoration(
        color: aur.surface.withValues(alpha: 0.7),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: aur.hairline.withValues(alpha: 0.8)),
      ),
      child: Row(
        children: values.map((value) {
          final isSelected = value == selected;
          return Expanded(
            child: GestureDetector(
              onTap: () => onChanged(value),
              child: AnimatedContainer(
                duration: const Duration(milliseconds: 220),
                curve: Curves.easeOutCubic,
                padding: const EdgeInsets.symmetric(vertical: 9),
                decoration: BoxDecoration(
                  color: isSelected ? aur.ink : Colors.transparent,
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Text(
                  labelBuilder(value),
                  textAlign: TextAlign.center,
                  style: AurType.sansStyle(
                    context,
                    size: 12.5,
                    weight: isSelected ? FontWeight.w600 : FontWeight.w400,
                    color: isSelected ? aur.bg : aur.inkMuted,
                  ),
                ),
              ),
            ),
          );
        }).toList(),
      ),
    );
  }
}

class AurSearchField extends StatelessWidget {
  const AurSearchField({
    super.key,
    required this.hint,
    required this.onChanged,
    this.controller,
    this.padding = const EdgeInsets.symmetric(horizontal: 20),
  });

  final String hint;
  final ValueChanged<String> onChanged;
  final TextEditingController? controller;
  final EdgeInsets padding;

  @override
  Widget build(BuildContext context) {
    final aur = context.aur;
    return Padding(
      padding: padding,
      child: TextField(
        controller: controller,
        onChanged: onChanged,
        style: AurType.sansStyle(context, size: 13.5),
        decoration: InputDecoration(
          hintText: hint,
          prefixIcon: Icon(Icons.search_rounded, size: 19, color: aur.inkFaint),
          filled: true,
          fillColor: aur.surface.withValues(alpha: 0.78),
          isDense: true,
          contentPadding: const EdgeInsets.symmetric(vertical: 13),
          border: OutlineInputBorder(
            borderRadius: BorderRadius.circular(14),
            borderSide: BorderSide(color: aur.hairline),
          ),
          enabledBorder: OutlineInputBorder(
            borderRadius: BorderRadius.circular(14),
            borderSide: BorderSide(color: aur.hairline.withValues(alpha: 0.9)),
          ),
          focusedBorder: OutlineInputBorder(
            borderRadius: BorderRadius.circular(14),
            borderSide: BorderSide(color: aur.brass.withValues(alpha: 0.55)),
          ),
        ),
      ),
    );
  }
}

class AurSettingRow extends StatelessWidget {
  const AurSettingRow({
    super.key,
    required this.icon,
    required this.title,
    this.subtitle,
    this.trailing,
    this.onTap,
    this.showDivider = true,
    this.danger = false,
  });

  final IconData icon;
  final String title;
  final String? subtitle;
  final Widget? trailing;
  final VoidCallback? onTap;
  final bool showDivider;
  final bool danger;

  @override
  Widget build(BuildContext context) {
    final aur = context.aur;
    final tint = danger ? aur.danger : aur.inkMuted;
    return Column(
      children: [
        Material(
          color: Colors.transparent,
          child: InkWell(
            onTap: onTap,
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
              child: Row(
                children: [
                  Container(
                    width: 36,
                    height: 36,
                    decoration: BoxDecoration(
                      color: (danger ? aur.danger : aur.ink).withValues(alpha: 0.06),
                      borderRadius: BorderRadius.circular(11),
                      border: Border.all(color: aur.hairline.withValues(alpha: 0.7)),
                    ),
                    child: Icon(icon, size: 18, color: tint),
                  ),
                  const SizedBox(width: 13),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          title,
                          style: AurType.sansStyle(
                            context,
                            size: 14,
                            weight: FontWeight.w500,
                            color: danger ? aur.danger : aur.ink,
                          ),
                        ),
                        if (subtitle != null) ...[
                          const SizedBox(height: 3),
                          Text(
                            subtitle!,
                            style: AurType.sansStyle(
                              context,
                              size: 11.5,
                              color: aur.inkMuted,
                              height: 1.35,
                            ),
                          ),
                        ],
                      ],
                    ),
                  ),
                  if (trailing != null) ...[
                    const SizedBox(width: 10),
                    trailing!,
                  ] else if (onTap != null)
                    Icon(Icons.chevron_right_rounded, size: 20, color: aur.inkFaint),
                ],
              ),
            ),
          ),
        ),
        if (showDivider)
          Padding(
            padding: const EdgeInsets.only(left: 65),
            child: Divider(color: aur.hairline.withValues(alpha: 0.62), height: 1),
          ),
      ],
    );
  }
}

class AurEmptyState extends StatelessWidget {
  const AurEmptyState({
    super.key,
    required this.icon,
    required this.title,
    required this.message,
    this.actionLabel,
    this.onAction,
  });

  final IconData icon;
  final String title;
  final String message;
  final String? actionLabel;
  final VoidCallback? onAction;

  @override
  Widget build(BuildContext context) {
    final aur = context.aur;
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 32, vertical: 44),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            width: 64,
            height: 64,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: aur.surface,
              border: Border.all(color: aur.hairline),
            ),
            child: Icon(icon, size: 24, color: aur.brass),
          ),
          const SizedBox(height: 20),
          Text(
            title,
            textAlign: TextAlign.center,
            style: AurType.display(context, size: 27, height: 1.05),
          ),
          const SizedBox(height: 9),
          Text(
            message,
            textAlign: TextAlign.center,
            style: AurType.sansStyle(
              context,
              size: 12.5,
              color: aur.inkMuted,
              height: 1.55,
            ),
          ),
          if (actionLabel != null && onAction != null) ...[
            const SizedBox(height: 20),
            AurButton(
              label: actionLabel!,
              onTap: onAction,
              style: AurButtonStyle.secondary,
              small: true,
            ),
          ],
        ],
      ),
    );
  }
}

class AurInfoNote extends StatelessWidget {
  const AurInfoNote({
    super.key,
    required this.text,
    this.icon = Icons.info_outline_rounded,
    this.color,
  });

  final String text;
  final IconData icon;
  final Color? color;

  @override
  Widget build(BuildContext context) {
    final aur = context.aur;
    final tint = color ?? aur.inkMuted;
    return Container(
      padding: const EdgeInsets.all(13),
      decoration: BoxDecoration(
        color: tint.withValues(alpha: 0.05),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: tint.withValues(alpha: 0.12)),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(icon, size: 15, color: tint),
          const SizedBox(width: 9),
          Expanded(
            child: Text(
              text,
              style: AurType.sansStyle(
                context,
                size: 11.5,
                color: aur.inkMuted,
                height: 1.5,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class AurelLogo extends StatelessWidget {
  const AurelLogo({super.key, this.size = 18, this.color, this.showMark = true});
  final double size;
  final Color? color;
  final bool showMark;

  @override
  Widget build(BuildContext context) {
    final tint = color ?? context.aur.ink;
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        if (showMark) ...[
          _AurelMark(size: size * 1.45, color: tint),
          SizedBox(width: size * 0.55),
        ],
        Text(
          'AUREL',
          style: TextStyle(
            fontFamily: AurType.sans,
            fontSize: size,
            fontWeight: FontWeight.w600,
            letterSpacing: size * 0.22,
            color: tint,
          ),
        ),
      ],
    );
  }
}

class _AurelMark extends StatelessWidget {
  const _AurelMark({required this.size, required this.color});
  final double size;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: size,
      height: size,
      child: CustomPaint(painter: _MarkPainter(color: color)),
    );
  }
}

class _MarkPainter extends CustomPainter {
  const _MarkPainter({required this.color});
  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final center = size.center(Offset.zero);
    final paint = Paint()
      ..color = color.withValues(alpha: 0.35)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1;
    canvas.drawCircle(center, size.width / 2 - 0.5, paint);
    final barPaint = Paint()
      ..color = color
      ..strokeWidth = size.width * 0.09
      ..strokeCap = StrokeCap.round;
    const heights = [0.28, 0.5, 0.72, 0.45, 0.26];
    final spacing = size.width * 0.14;
    for (var i = 0; i < heights.length; i++) {
      final x = center.dx + (i - 2) * spacing;
      final h = size.height * heights[i] * 0.55;
      canvas.drawLine(Offset(x, center.dy - h / 2), Offset(x, center.dy + h / 2), barPaint);
    }
  }

  @override
  bool shouldRepaint(covariant _MarkPainter oldDelegate) => oldDelegate.color != color;
}

class AurBrandHeader extends StatelessWidget {
  const AurBrandHeader({
    super.key,
    this.trailing,
    this.padding = const EdgeInsets.fromLTRB(20, 12, 20, 4),
    this.showLogo = true,
  });

  final Widget? trailing;
  final EdgeInsets padding;
  final bool showLogo;

  @override
  Widget build(BuildContext context) {
    final aur = context.aur;
    return Padding(
      padding: padding,
      child: Row(
        children: [
          if (showLogo) const AurelLogo(size: 16),
          const Spacer(),
          ?trailing,
          const SizedBox(width: 8),
          Container(
            width: 36,
            height: 36,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              gradient: LinearGradient(
                colors: [aur.brassSoft.withValues(alpha: 0.9), aur.brassDeep],
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
              ),
              border: Border.all(color: aur.brass.withValues(alpha: 0.35)),
            ),
            child: Center(
              child: Text(
                'V',
                style: AurType.serifText(context, size: 17, color: const Color(0xFF171208)),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class AurDivider extends StatelessWidget {
  const AurDivider({super.key, this.padding = const EdgeInsets.symmetric(vertical: 16)});
  final EdgeInsets padding;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: padding,
      child: Divider(color: context.aur.hairline.withValues(alpha: 0.7), height: 1),
    );
  }
}

class MiniBarChart extends StatelessWidget {
  const MiniBarChart({super.key, required this.values, this.color});
  final List<double> values;
  final Color? color;

  @override
  Widget build(BuildContext context) {
    final tint = color ?? context.aur.brass;
    return Row(
      crossAxisAlignment: CrossAxisAlignment.end,
      children: values.map((v) {
        return Expanded(
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 1.5),
            child: Container(
              height: 3 + 28 * v.clamp(0.08, 1),
              decoration: BoxDecoration(
                color: tint.withValues(alpha: 0.35 + v * 0.65),
                borderRadius: BorderRadius.circular(2),
              ),
            ),
          ),
        );
      }).toList(),
    );
  }
}

class AurScaffoldHint extends StatelessWidget {
  const AurScaffoldHint({super.key, required this.text, this.icon = Icons.graphic_eq_rounded});
  final String text;
  final IconData icon;

  @override
  Widget build(BuildContext context) {
    final aur = context.aur;
    return Row(
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        Icon(icon, size: 13, color: aur.inkFaint),
        const SizedBox(width: 7),
        Text(text, style: AurType.label(context, color: aur.inkFaint, size: 9)),
      ],
    );
  }
}

Future<T?> showAurSheet<T>({
  required BuildContext context,
  required Widget child,
  bool isScrollControlled = true,
}) {
  return showModalBottomSheet<T>(
    context: context,
    isScrollControlled: isScrollControlled,
    useSafeArea: true,
    backgroundColor: Colors.transparent,
    barrierColor: Colors.black.withValues(alpha: context.aur.isDark ? 0.62 : 0.28),
    builder: (context) {
      return Padding(
        padding: EdgeInsets.only(bottom: MediaQuery.of(context).viewInsets.bottom),
        child: Container(
          decoration: BoxDecoration(
            color: context.aur.bgSoft,
            borderRadius: const BorderRadius.vertical(top: Radius.circular(28)),
            border: Border(
              top: BorderSide(color: context.aur.hairline.withValues(alpha: 0.8)),
            ),
          ),
          child: SafeArea(
            top: false,
            child: SingleChildScrollView(
              padding: const EdgeInsets.fromLTRB(22, 10, 22, 22),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Container(
                    width: 38,
                    height: 3.5,
                    decoration: BoxDecoration(
                      color: context.aur.inkFaint.withValues(alpha: 0.5),
                      borderRadius: BorderRadius.circular(2),
                    ),
                  ),
                  const SizedBox(height: 22),
                  child,
                ],
              ),
            ),
          ),
        ),
      );
    },
  );
}

Future<bool> showAurConfirm({
  required BuildContext context,
  required String title,
  required String message,
  String confirmLabel = 'Confirm',
  bool danger = false,
}) async {
  final result = await showDialog<bool>(
    context: context,
    builder: (context) {
      final aur = context.aur;
      return AlertDialog(
        backgroundColor: aur.bgSoft,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(24),
          side: BorderSide(color: aur.hairline),
        ),
        title: Text(title, style: AurType.display(context, size: 28, height: 1.05)),
        content: Text(
          message,
          style: AurType.sansStyle(context, size: 13, color: aur.inkMuted, height: 1.55),
        ),
        actionsPadding: const EdgeInsets.fromLTRB(20, 4, 20, 18),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(false),
            child: Text(
              'Cancel',
              style: AurType.sansStyle(context, size: 13, color: aur.inkMuted),
            ),
          ),
          TextButton(
            onPressed: () => Navigator.of(context).pop(true),
            style: TextButton.styleFrom(
              backgroundColor: danger ? aur.dangerSoft : aur.ink,
              foregroundColor: danger ? aur.danger : aur.bg,
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
              padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 10),
            ),
            child: Text(
              confirmLabel,
              style: AurType.sansStyle(
                context,
                size: 13,
                weight: FontWeight.w600,
                color: danger ? aur.danger : aur.bg,
              ),
            ),
          ),
        ],
      );
    },
  );
  return result ?? false;
}

void showAurToast(BuildContext context, String message, {IconData? icon}) {
  final aur = context.aur;
  ScaffoldMessenger.of(context)
    ..hideCurrentSnackBar()
    ..showSnackBar(
      SnackBar(
        content: Row(
          children: [
            if (icon != null) ...[
              Icon(icon, size: 16, color: aur.brass),
              const SizedBox(width: 9),
            ],
            Expanded(child: Text(message)),
          ],
        ),
        duration: const Duration(seconds: 3),
      ),
    );
}

class AurSkeletonLine extends StatelessWidget {
  const AurSkeletonLine({super.key, required this.widthFactor, this.height = 10});
  final double widthFactor;
  final double height;

  @override
  Widget build(BuildContext context) {
    return FractionallySizedBox(
      alignment: Alignment.centerLeft,
      widthFactor: widthFactor,
      child: Container(
        height: height,
        decoration: BoxDecoration(
          color: context.aur.surfaceHigh,
          borderRadius: BorderRadius.circular(4),
        ),
      ),
    );
  }
}

class AurVoiceMarkSmall extends StatelessWidget {
  const AurVoiceMarkSmall({super.key, this.color, this.size = 14});
  final Color? color;
  final double size;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: size * 1.5,
      height: size,
      child: AurWaveform(
        height: size,
        barCount: 5,
        barWidth: 1.6,
        gap: 2,
        animate: true,
        color: color ?? context.aur.brass,
        minHeightFactor: 0.25,
        maxHeightFactor: 0.9,
      ),
    );
  }
}
