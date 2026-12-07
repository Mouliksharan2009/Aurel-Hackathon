import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';

import '../../app/theme/aur_colors.dart';
import '../../app/theme/aur_type.dart';
import '../../core/app_controller.dart';
import '../../core/aurel_languages.dart';
import '../../core/models.dart';
import '../../shared/widgets/aur_background.dart';
import '../../shared/widgets/aur_buttons.dart';
import '../../shared/widgets/aur_common.dart';

class PersonalizationScreen extends StatelessWidget {
  const PersonalizationScreen({super.key});

  static const _voices = [
    ('aurel', 'Aurel', 'Warm, unhurried', 'The default. A little closer to a person than an assistant.'),
    ('sage', 'Sage', 'Calm, precise', 'Fewer flourishes. Clear edges. Good for focused work.'),
    ('nova', 'Nova', 'Bright, clear', 'A lighter voice for quick questions and notes.'),
  ];

  static const _languages = AurelLanguages.supported;

  Future<void> _pickLanguage(BuildContext context, AppController app) async {
    await showAurSheet<void>(
      context: context,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text('Language', style: AurType.display(context, size: 30)),
          const SizedBox(height: 8),
          Text(
            'The language AUREL speaks and understands in a live conversation. '
            'These are the languages Sarvam supports for voice. Auto-detect lives in Translator.',
            style: AurType.sansStyle(context, size: 11.5, color: context.aur.inkMuted, height: 1.5),
          ),
          const SizedBox(height: 16),
          ..._languages.map((language) {
            final selected = AurelLanguages.code(app.settings.language) == language.code;
            return Padding(
              padding: const EdgeInsets.only(bottom: 7),
              child: AurCard(
                onTap: () {
                  app.updateSettings(app.settings.copyWith(language: language.code));
                  Navigator.of(context).pop();
                },
                padding: const EdgeInsets.symmetric(horizontal: 15, vertical: 13),
                color: selected ? context.aur.brass.withValues(alpha: 0.08) : null,
                borderColor: selected ? context.aur.brass.withValues(alpha: 0.3) : null,
                child: Row(
                  children: [
                    Text(
                      language.name,
                      style: AurType.sansStyle(
                        context,
                        size: 13,
                        weight: selected ? FontWeight.w600 : FontWeight.w400,
                        color: selected ? context.aur.brassText : context.aur.ink,
                      ),
                    ),
                    const Spacer(),
                    Text(
                      language.code,
                      style: AurType.monoStyle(context, size: 8, color: context.aur.inkFaint),
                    ),
                    if (selected) ...[
                      const SizedBox(width: 8),
                      Icon(Icons.check_rounded, size: 16, color: context.aur.brass),
                    ],
                  ],
                ),
              ),
            );
          }),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final app = context.watch<AppController>();
    final aur = context.aur;
    final settings = app.settings;

    return AurelScaffold(
      child: Column(
        children: [
          const AurTopBar(
            showBack: true,
            title: 'Personalization',
            padding: EdgeInsets.fromLTRB(20, 6, 20, 6),
          ),
          Expanded(
            child: ListView(
              padding: const EdgeInsets.fromLTRB(20, 18, 20, 30),
              physics: const BouncingScrollPhysics(),
              children: [
                Text('OPTIONAL, NOT INFERRED', style: AurType.label(context, letterSpacing: 1.8)),
                const SizedBox(height: 12),
                Text(
                  'Tune the\ncompany.',
                  style: AurType.display(context, size: 43, height: 0.95),
                ),
                const SizedBox(height: 13),
                Text(
                  'Only what you choose here shapes AUREL. No hidden personality profile, no silent inference from your conversations.',
                  style: AurType.sansStyle(context, size: 11.5, color: aur.inkMuted, height: 1.55),
                ),
                const SizedBox(height: 24),
                AurSectionLabel(
                  label: 'Voice',
                  trailing: Text('PREVIEW IS SIMULATED', style: AurType.label(context, size: 6.7, color: aur.inkFaint)),
                ),
                ..._voices.map((voice) {
                  final selected = settings.voiceId == voice.$1;
                  return Padding(
                    padding: const EdgeInsets.only(bottom: 9),
                    child: AurCard(
                      onTap: () {
                        app.updateSettings(settings.copyWith(voiceId: voice.$1));
                      },
                      padding: const EdgeInsets.fromLTRB(15, 13, 15, 13),
                      color: selected ? aur.brass.withValues(alpha: 0.055) : null,
                      borderColor: selected ? aur.brass.withValues(alpha: 0.28) : null,
                      child: Row(
                        children: [
                          Container(
                            width: 38,
                            height: 38,
                            decoration: BoxDecoration(
                              shape: BoxShape.circle,
                              color: selected
                                  ? aur.brass.withValues(alpha: 0.14)
                                  : aur.surfaceHigh.withValues(alpha: 0.6),
                              border: Border.all(
                                color: selected ? aur.brass.withValues(alpha: 0.3) : aur.hairline,
                              ),
                            ),
                            child: Icon(
                              Icons.record_voice_over_outlined,
                              size: 17,
                              color: selected ? aur.brass : aur.inkMuted,
                            ),
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Row(
                                  children: [
                                    Text(
                                      voice.$2,
                                      style: AurType.serifText(context, size: 20),
                                    ),
                                    const SizedBox(width: 7),
                                    Text(
                                      voice.$3.toUpperCase(),
                                      style: AurType.label(
                                        context,
                                        size: 6.5,
                                        letterSpacing: 0.9,
                                        color: selected ? aur.brass : aur.inkFaint,
                                      ),
                                    ),
                                  ],
                                ),
                                const SizedBox(height: 3),
                                Text(
                                  voice.$4,
                                  style: AurType.sansStyle(context, size: 9.5, color: aur.inkMuted, height: 1.4),
                                ),
                              ],
                            ),
                          ),
                          GestureDetector(
                            onTap: () => showAurToast(
                              context,
                              'Demo voice preview — audio is simulated',
                              icon: Icons.graphic_eq_rounded,
                            ),
                            child: Container(
                              width: 30,
                              height: 30,
                              decoration: BoxDecoration(
                                shape: BoxShape.circle,
                                border: Border.all(color: aur.hairline),
                              ),
                              child: Icon(Icons.play_arrow_rounded, size: 16, color: aur.inkMuted),
                            ),
                          ),
                        ],
                      ),
                    ),
                  );
                }),
                const SizedBox(height: 20),
                AurSectionLabel(label: 'Language'),
                AurCard(
                  padding: EdgeInsets.zero,
                  child: AurSettingRow(
                    icon: Icons.translate_rounded,
                    title: 'Preferred language',
                    subtitle: '${AurelLanguages.name(settings.language)} - spoken and understood',
                    trailing: AurChip(
                      label: AurelLanguages.code(settings.language).toUpperCase(),
                      compact: true,
                    ),
                    onTap: () => _pickLanguage(context, app),
                    showDivider: false,
                  ),
                ),
                const SizedBox(height: 24),
                AurSectionLabel(label: 'Response style'),
                ...ResponseStyle.values.map((style) {
                  final selected = settings.responseStyle == style;
                  return Padding(
                    padding: const EdgeInsets.only(bottom: 8),
                    child: AurCard(
                      onTap: () => app.updateSettings(settings.copyWith(responseStyle: style)),
                      padding: const EdgeInsets.fromLTRB(15, 12, 15, 12),
                      color: selected ? aur.brass.withValues(alpha: 0.055) : null,
                      borderColor: selected ? aur.brass.withValues(alpha: 0.28) : null,
                      child: Row(
                        children: [
                          Container(
                            width: 19,
                            height: 19,
                            decoration: BoxDecoration(
                              shape: BoxShape.circle,
                              border: Border.all(
                                color: selected ? aur.brass : aur.hairline,
                                width: selected ? 5 : 1.2,
                              ),
                            ),
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  style.label,
                                  style: AurType.sansStyle(
                                    context,
                                    size: 12.5,
                                    weight: FontWeight.w600,
                                  ),
                                ),
                                const SizedBox(height: 2),
                                Text(
                                  style.description,
                                  style: AurType.sansStyle(context, size: 9.5, color: aur.inkMuted),
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                    ),
                  );
                }),
                const SizedBox(height: 16),
                AurSectionLabel(label: 'Speaking speed'),
                AurCard(
                  padding: const EdgeInsets.fromLTRB(15, 12, 15, 8),
                  child: Column(
                    children: [
                      Row(
                        children: [
                          Text(
                            'Slower',
                            style: AurType.sansStyle(context, size: 9.5, color: aur.inkFaint),
                          ),
                          const Spacer(),
                          Text(
                            '${settings.speakingSpeed.toStringAsFixed(2)}×  ·  Normal is 1.00×',
                            style: AurType.monoStyle(context, size: 9, color: aur.inkMuted),
                          ),
                          const Spacer(),
                          Text(
                            'Faster',
                            style: AurType.sansStyle(context, size: 9.5, color: aur.inkFaint),
                          ),
                        ],
                      ),
                      Slider(
                        value: settings.speakingSpeed,
                        min: 0.8,
                        max: 1.2,
                        divisions: 8,
                        onChanged: (value) {
                          app.updateSettings(settings.copyWith(speakingSpeed: value));
                        },
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 24),
                AurSectionLabel(label: 'Behaviour'),
                AurCard(
                  padding: EdgeInsets.zero,
                  child: Column(
                    children: [
                      AurSettingRow(
                        icon: Icons.tips_and_updates_outlined,
                        title: 'Proactive suggestions',
                        subtitle: 'Off by default · Phase 2 preview',
                        trailing: Switch(
                          value: settings.proactive,
                          onChanged: (value) {
                            app.updateSettings(settings.copyWith(proactive: value));
                          },
                        ),
                      ),
                      AurSettingRow(
                        icon: Icons.bookmark_border_rounded,
                        title: 'Memory',
                        subtitle: settings.memoryEnabled
                            ? 'On · every save is visible and editable'
                            : 'Paused · nothing new will be stored',
                        trailing: Switch(
                          value: settings.memoryEnabled,
                          onChanged: (value) => app.setMemoryEnabled(value),
                        ),
                        showDivider: false,
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 20),
                const AurInfoNote(
                  text:
                      'Personalization is optional. Resetting it returns voice, language, response style, speed and proactive suggestions to their defaults. It does not delete your memories.',
                  icon: Icons.restart_alt_rounded,
                ),
                const SizedBox(height: 20),
                Row(
                  children: [
                    Expanded(
                      child: AurButton(
                        label: 'Reset',
                        icon: Icons.restart_alt_rounded,
                        style: AurButtonStyle.secondary,
                        onTap: () {
                          app.resetPersonalization();
                          showAurToast(context, 'Personalization reset', icon: Icons.check_rounded);
                        },
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      flex: 2,
                      child: AurButton(
                        label: 'Done',
                        icon: Icons.check_rounded,
                        onTap: () => context.pop(),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
