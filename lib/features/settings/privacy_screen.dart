import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';

import '../../app/theme/aur_colors.dart';
import '../../app/theme/aur_type.dart';
import '../../core/app_controller.dart';
import '../../shared/widgets/aur_background.dart';
import '../../shared/widgets/aur_buttons.dart';
import '../../shared/widgets/aur_common.dart';

class PrivacyScreen extends StatelessWidget {
  const PrivacyScreen({super.key});

  Future<void> _deleteAccount(BuildContext context) async {
    final confirmed = await showAurConfirm(
      context: context,
      title: 'Delete account and local data?',
      message:
          'This removes your profile, memories, conversations, notes and reminders from this device. A production build would also revoke the session and delete server-side records.',
      confirmLabel: 'Delete everything',
      danger: true,
    );
    if (!confirmed || !context.mounted) return;
    await context.read<AppController>().deleteAccount();
    if (context.mounted) context.go('/welcome');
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
            title: 'Privacy & data',
            padding: EdgeInsets.fromLTRB(20, 6, 20, 6),
          ),
          Expanded(
            child: ListView(
              padding: const EdgeInsets.fromLTRB(20, 18, 20, 30),
              physics: const BouncingScrollPhysics(),
              children: [
                Text('NOTHING HIDDEN. NOTHING INFERRED.', style: AurType.label(context, letterSpacing: 1.6)),
                const SizedBox(height: 13),
                Text(
                  'Your data,\nin plain words.',
                  style: AurType.display(context, size: 42, height: 0.95),
                ),
                const SizedBox(height: 13),
                Text(
                  'Memory is not the same as conversation history. Audio is not the same as transcript. This screen keeps those boundaries visible.',
                  style: AurType.sansStyle(context, size: 11.5, color: aur.inkMuted, height: 1.55),
                ),
                const SizedBox(height: 22),
                AurSectionLabel(label: 'Memory'),
                AurCard(
                  padding: EdgeInsets.zero,
                  child: Column(
                    children: [
                      AurSettingRow(
                        icon: Icons.bookmark_border_rounded,
                        title: 'Long-term memory',
                        subtitle: settings.memoryEnabled
                            ? 'On · AUREL may suggest, but never saves without approval'
                            : 'Paused · no new memories from conversations',
                        trailing: Switch(
                          value: settings.memoryEnabled,
                          onChanged: (value) => app.setMemoryEnabled(value),
                        ),
                      ),
                      AurSettingRow(
                        icon: Icons.psychology_alt_outlined,
                        title: 'How memory is used',
                        subtitle: 'Relevant saved text may inform a response. No hidden profile fields.',
                        trailing: Icon(Icons.lock_outline_rounded, size: 15, color: aur.inkFaint),
                        showDivider: false,
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 22),
                AurSectionLabel(label: 'Retention'),
                AurCard(
                  padding: EdgeInsets.zero,
                  child: Column(
                    children: [
                      AurSettingRow(
                        icon: Icons.text_snippet_outlined,
                        title: 'Save voice-session transcripts',
                        subtitle: 'The text is stored in History after a session. Audio is not.',
                        trailing: Switch(
                          value: settings.saveVoiceTranscripts,
                          onChanged: (value) {
                            app.updateSettings(settings.copyWith(saveVoiceTranscripts: value));
                          },
                        ),
                      ),
                      AurSettingRow(
                        icon: Icons.mic_off_outlined,
                        title: 'Raw audio',
                        subtitle: 'Not captured in this prototype. No cloud recording.',
                        trailing: const AurChip(label: 'NOT STORED', compact: true, color: Color(0xFF83C9A2)),
                      ),
                      AurSettingRow(
                        icon: Icons.analytics_outlined,
                        title: 'Anonymous analytics',
                        subtitle: 'Off by default. Never includes audio or transcript text.',
                        trailing: Switch(
                          value: settings.analyticsEnabled,
                          onChanged: (value) {
                            app.updateSettings(settings.copyWith(analyticsEnabled: value));
                          },
                        ),
                        showDivider: false,
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 22),
                AurSectionLabel(label: 'What lives on this device'),
                AurCard(
                  padding: const EdgeInsets.all(16),
                  child: Column(
                    children: [
                      _CountRow(label: 'Memories', value: '${app.memories.length}'),
                      const SizedBox(height: 10),
                      _CountRow(label: 'Conversations', value: '${app.conversations.length}'),
                      const SizedBox(height: 10),
                      _CountRow(label: 'Voice notes', value: '${app.notes.length}'),
                      const SizedBox(height: 10),
                      _CountRow(label: 'Reminders', value: '${app.reminders.length}'),
                      const SizedBox(height: 14),
                      Row(
                        children: [
                          Expanded(
                            child: AurButton(
                              label: 'Preview data',
                              style: AurButtonStyle.secondary,
                              small: true,
                              onTap: () {
                                showAurSheet<void>(
                                  context: context,
                                  child: Column(
                                    crossAxisAlignment: CrossAxisAlignment.start,
                                    children: [
                                      Text('Local data preview', style: AurType.display(context, size: 30)),
                                      const SizedBox(height: 10),
                                      Text(
                                        'This prototype stores structured text locally with SharedPreferences. A production build should move to an encrypted local store, with a clear export format and backend deletion path.',
                                        style: AurType.sansStyle(
                                          context,
                                          size: 12,
                                          color: aur.inkMuted,
                                          height: 1.6,
                                        ),
                                      ),
                                      const SizedBox(height: 16),
                                      AurCard(
                                        padding: const EdgeInsets.all(14),
                                        child: Text(
                                          '{\n  "profile": "${app.accountName}",\n  "plan": "${app.usage.plan.name}",\n  "memories": ${app.memories.length},\n  "conversations": ${app.conversations.length},\n  "notes": ${app.notes.length},\n  "reminders": ${app.reminders.length},\n  "raw_audio": false\n}',
                                          style: AurType.monoStyle(
                                            context,
                                            size: 10,
                                            color: aur.inkMuted,
                                            height: 1.6,
                                          ),
                                        ),
                                      ),
                                      const SizedBox(height: 16),
                                      AurButton(
                                        label: 'Close',
                                        onTap: () => Navigator.of(context).pop(),
                                        expand: true,
                                      ),
                                    ],
                                  ),
                                );
                              },
                            ),
                          ),
                          const SizedBox(width: 8),
                          Expanded(
                            child: AurButton(
                              label: 'Clear content',
                              style: AurButtonStyle.danger,
                              small: true,
                              onTap: () async {
                                final confirmed = await showAurConfirm(
                                  context: context,
                                  title: 'Clear all content?',
                                  message:
                                      'Removes memories, conversations, voice notes and reminders from this device. Your profile and settings remain.',
                                  confirmLabel: 'Clear content',
                                  danger: true,
                                );
                                if (confirmed && context.mounted) {
                                  app.clearAllUserContent();
                                  showAurToast(context, 'Local content cleared', icon: Icons.check_rounded);
                                }
                              },
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 22),
                AurSectionLabel(label: 'Built-in safeguards'),
                AurCard(
                  padding: const EdgeInsets.all(16),
                  child: Column(
                    children: const [
                      _ShieldRow(
                        icon: Icons.mic_off_outlined,
                        text: 'No raw audio is captured or uploaded in this prototype.',
                      ),
                      _ShieldRow(
                        icon: Icons.key_outlined,
                        text: 'Provider keys stay server-side. Realtime use short-lived tokens.',
                      ),
                      _ShieldRow(
                        icon: Icons.visibility_outlined,
                        text: 'Every memory is shown before saving and can be deleted.',
                      ),
                      _ShieldRow(
                        icon: Icons.storage_outlined,
                        text: 'Transcripts and settings stay on this device in this build.',
                        last: true,
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 18),
                const AurInfoNote(
                  text:
                      'For production: use TLS, secure platform storage for tokens, access control per record, provider retention review, log scrubbing and tested account-deletion paths. This prototype is not a compliance certification.',
                  icon: Icons.gavel_rounded,
                ),
                const SizedBox(height: 20),
                AurButton(
                  label: 'Delete account & all local data',
                  icon: Icons.delete_forever_outlined,
                  style: AurButtonStyle.danger,
                  onTap: () => _deleteAccount(context),
                  expand: true,
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _CountRow extends StatelessWidget {
  const _CountRow({required this.label, required this.value});
  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Text(label, style: AurType.sansStyle(context, size: 11.5, color: context.aur.inkMuted)),
        const Spacer(),
        Text(value, style: AurType.monoStyle(context, size: 11, color: context.aur.ink)),
      ],
    );
  }
}

class _ShieldRow extends StatelessWidget {
  const _ShieldRow({required this.icon, required this.text, this.last = false});
  final IconData icon;
  final String text;
  final bool last;

  @override
  Widget build(BuildContext context) {
    final aur = context.aur;
    return Padding(
      padding: EdgeInsets.only(bottom: last ? 0 : 13),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(icon, size: 15, color: aur.success),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              text,
              style: AurType.sansStyle(context, size: 11, color: aur.inkMuted, height: 1.5),
            ),
          ),
        ],
      ),
    );
  }
}
