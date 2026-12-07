import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';

import '../../app/theme/aur_colors.dart';
import '../../app/theme/aur_type.dart';
import '../../core/app_controller.dart';
import '../../core/sound_presets.dart';
import '../../shared/widgets/aur_background.dart';
import '../../shared/widgets/aur_buttons.dart';
import '../../shared/widgets/aur_common.dart';
import '../../shared/widgets/aur_response_curve.dart';

class SoundScreen extends StatelessWidget {
  const SoundScreen({super.key});

  void _select(BuildContext context, String name) {
    final app = context.read<AppController>();
    if (name == 'Custom') {
      context.push('/sound/equalizer');
      return;
    }
    app.updateSettings(
      app.settings.copyWith(soundProfile: name, eqBands: SoundPresets.values[name]),
    );
    showAurToast(context, '$name profile applied to AUREL', icon: Icons.graphic_eq_rounded);
  }

  @override
  Widget build(BuildContext context) {
    final app = context.watch<AppController>();
    final aur = context.aur;
    final selected = app.settings.soundProfile;
    final values = SoundPresets.forName(selected, app.settings.eqBands);

    return ListView(
      padding: const EdgeInsets.fromLTRB(20, 10, 20, 120),
      physics: const BouncingScrollPhysics(),
      children: [
        Row(
          children: [
            Text('SOUND', style: AurType.label(context, letterSpacing: 2)),
            const Spacer(),
            GlassIconButton(
              icon: Icons.equalizer_rounded,
              tooltip: 'Open equalizer',
              onTap: () => context.push('/sound/equalizer'),
            ),
          ],
        ),
        const SizedBox(height: 24),
        Text(
          'Listen\nyour way.',
          style: AurType.display(context, size: 45, height: 0.95),
        ),
        const SizedBox(height: 12),
        Text(
          'A small set of sound profiles for AUREL\'s voice and notes. These are previews; they do not claim to tune the earbuds themselves.',
          style: AurType.sansStyle(context, size: 12.5, color: aur.inkMuted, height: 1.55),
        ),
        const SizedBox(height: 24),
        AurSectionLabel(
          label: 'Sound profile',
          trailing: Text(
            'APP-LEVEL  ·  AUREL PLAYBACK',
            style: AurType.label(context, size: 7, letterSpacing: 1, color: aur.inkFaint),
          ),
        ),
        GridView.count(
          crossAxisCount: 2,
          shrinkWrap: true,
          physics: const NeverScrollableScrollPhysics(),
          mainAxisSpacing: 10,
          crossAxisSpacing: 10,
          childAspectRatio: 1.55,
          children: SoundPresets.values.keys.map((name) {
            final isSelected = selected == name;
            final curve = SoundPresets.forName(name, app.settings.eqBands);
            return _ProfileCard(
              name: name,
              description: SoundPresets.descriptions[name]!,
              values: curve,
              selected: isSelected,
              onTap: () => _select(context, name),
            );
          }).toList(),
        ),
        const SizedBox(height: 18),
        AurCard(
          padding: const EdgeInsets.fromLTRB(16, 14, 12, 14),
          child: Row(
            children: [
              Container(
                width: 37,
                height: 37,
                decoration: BoxDecoration(
                  color: aur.brass.withValues(alpha: 0.09),
                  borderRadius: BorderRadius.circular(11),
                  border: Border.all(color: aur.brass.withValues(alpha: 0.15)),
                ),
                child: Icon(Icons.graphic_eq_rounded, size: 18, color: aur.brass),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      '${selected == 'Custom' ? 'Custom' : selected} profile',
                      style: AurType.sansStyle(context, size: 13, weight: FontWeight.w600),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      'Applies to audio AUREL plays. System and device EQ are separate.',
                      style: AurType.sansStyle(context, size: 10, color: aur.inkMuted, height: 1.4),
                    ),
                  ],
                ),
              ),
              AurTextAction(
                label: 'Edit',
                icon: Icons.tune_rounded,
                onTap: () => context.push('/sound/equalizer'),
              ),
            ],
          ),
        ),
        const SizedBox(height: 28),
        AurSectionLabel(label: 'AUREL voice'),
        AurCard(
          padding: EdgeInsets.zero,
          child: Column(
            children: [
              AurSettingRow(
                icon: Icons.record_voice_over_outlined,
                title: 'Spoken voice',
                subtitle: app.settings.voiceId == 'aurel'
                    ? 'Aurel · warm, unhurried'
                    : app.settings.voiceId == 'sage'
                        ? 'Sage · calm and precise'
                        : 'Nova · bright and clear',
                onTap: () => context.push('/settings/personalization'),
              ),
              AurSettingRow(
                icon: Icons.speed_rounded,
                title: 'Response style',
                subtitle: '${app.settings.responseStyle.label} · ${app.settings.responseStyle.description}',
                onTap: () => context.push('/settings/personalization'),
                showDivider: false,
              ),
            ],
          ),
        ),
        const SizedBox(height: 28),
        AurSectionLabel(label: 'Audio behaviour'),
        AurCard(
          padding: EdgeInsets.zero,
          child: Column(
            children: [
              AurSettingRow(
                icon: Icons.volume_down_outlined,
                title: 'Duck other audio',
                subtitle: 'Lower music briefly when AUREL speaks.',
                trailing: Switch(
                  value: app.settings.duckOtherAudio,
                  onChanged: (value) {
                    app.updateSettings(app.settings.copyWith(duckOtherAudio: value));
                  },
                ),
              ),
              AurSettingRow(
                icon: Icons.surround_sound_outlined,
                title: 'Voice processing',
                subtitle: 'Speech-optimised playback. Applies to AUREL only.',
                trailing: AurChip(label: 'DEFAULT', compact: true, color: aur.inkMuted),
                showDivider: false,
              ),
            ],
          ),
        ),
        const SizedBox(height: 28),
        AurSectionLabel(label: 'Device sound'),
        AurCard(
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Icon(
                    app.hasDevice ? Icons.headphones_rounded : Icons.speaker_outlined,
                    size: 18,
                    color: app.hasDevice ? aur.brass : aur.inkMuted,
                  ),
                  const SizedBox(width: 9),
                  Expanded(
                    child: Text(
                      app.hasDevice ? app.device.name.split('·').first.trim() : 'Phone speaker',
                      style: AurType.sansStyle(context, size: 13, weight: FontWeight.w600),
                    ),
                  ),
                  AurChip(
                    label: app.hasDevice ? 'CONNECTED' : 'FALLBACK',
                    compact: true,
                    leadingDot: true,
                    color: app.hasDevice ? aur.success : aur.inkMuted,
                  ),
                ],
              ),
              const SizedBox(height: 10),
              Text(
                'Your earbuds may have their own sound profile, ANC or gesture settings. AUREL can only expose those when the manufacturer provides an SDK or documented controls.',
                style: AurType.sansStyle(context, size: 10.5, color: aur.inkMuted, height: 1.5),
              ),
              const SizedBox(height: 12),
              AurTextAction(
                label: 'View device details',
                icon: Icons.arrow_forward_rounded,
                onTap: () => context.go('/device'),
              ),
            ],
          ),
        ),
        const SizedBox(height: 26),
        Center(
          child: Text(
            'EQ DOES NOT MODIFY OTHER APPS’ AUDIO',
            style: AurType.label(context, size: 6.9, letterSpacing: 1.1, color: aur.inkFaint),
          ),
        ),
        const SizedBox(height: 4),
        const SizedBox(height: 2),
        Center(
          child: Text(
            'Profile preview: ${values.map((v) => v > 0 ? '+${v.toStringAsFixed(1)}' : v.toStringAsFixed(1)).join(' / ')} dB',
            style: AurType.sansStyle(context, size: 9, color: aur.inkFaint),
          ),
        ),
      ],
    );
  }
}

class _ProfileCard extends StatelessWidget {
  const _ProfileCard({
    required this.name,
    required this.description,
    required this.values,
    required this.selected,
    required this.onTap,
  });

  final String name;
  final String description;
  final List<double> values;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final aur = context.aur;
    return AurCard(
      onTap: onTap,
      padding: const EdgeInsets.fromLTRB(14, 12, 14, 10),
      radius: 18,
      color: selected ? aur.brass.withValues(alpha: 0.07) : null,
      borderColor: selected ? aur.brass.withValues(alpha: 0.34) : null,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Text(
                name,
                style: AurType.serifText(
                  context,
                  size: 19,
                  color: selected ? aur.brassText : aur.ink,
                ),
              ),
              const Spacer(),
              if (selected)
                Container(
                  width: 15,
                  height: 15,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: aur.brass,
                  ),
                  child: const Icon(Icons.check_rounded, size: 10, color: Color(0xFF171208)),
                )
              else if (name == 'Custom')
                Icon(Icons.edit_outlined, size: 13, color: aur.inkFaint),
            ],
          ),
          const Spacer(),
          AurResponseCurve(
            values: values,
            height: 30,
            showGrid: false,
            filled: false,
            color: selected ? aur.brass : aur.inkMuted,
          ),
          const SizedBox(height: 2),
          Text(
            description,
            style: AurType.sansStyle(context, size: 8.5, color: aur.inkFaint),
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
          ),
        ],
      ),
    );
  }
}
