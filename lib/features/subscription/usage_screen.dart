import 'dart:async';

import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';

import '../../app/theme/aur_colors.dart';
import '../../app/theme/aur_type.dart';
import '../../core/app_controller.dart';
import '../../core/models.dart';
import '../../shared/widgets/aur_background.dart';
import '../../shared/widgets/aur_buttons.dart';
import '../../shared/widgets/aur_common.dart';

class UsageScreen extends StatefulWidget {
  const UsageScreen({super.key});

  @override
  State<UsageScreen> createState() => _UsageScreenState();
}

class _UsageScreenState extends State<UsageScreen> {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) unawaited(context.read<AppController>().syncUsage());
    });
  }

  @override
  Widget build(BuildContext context) {
    final app = context.watch<AppController>();
    final usage = app.usage;
    final aur = context.aur;
    final reset = DateFormat('d MMM').format(usage.periodEnd);

    return AurelScaffold(
      child: Column(
        children: [
          AurTopBar(
            showBack: true,
            title: 'Usage',
            padding: const EdgeInsets.fromLTRB(20, 6, 20, 6),
            actions: const [AurChip(label: 'SERVER METERED', compact: true)],
          ),
          Expanded(
            child: ListView(
              padding: const EdgeInsets.fromLTRB(20, 18, 20, 30),
              physics: const BouncingScrollPhysics(),
              children: [
                Text('THE METER, PLAINLY', style: AurType.label(context, letterSpacing: 1.8)),
                const SizedBox(height: 12),
                Text(
                  'Know what\nyou have left.',
                  style: AurType.display(context, size: 42, height: 0.95),
                ),
                const SizedBox(height: 13),
                Text(
                  'Usage exists so AUREL can stay affordable and honest. Limits are visible, bounded and enforced by the backend — never “unlimited”.',
                  style: AurType.sansStyle(context, size: 11.5, color: aur.inkMuted, height: 1.55),
                ),
                const SizedBox(height: 22),
                AurCard(
                  padding: const EdgeInsets.fromLTRB(16, 13, 10, 13),
                  child: Row(
                    children: [
                      Icon(
                        usage.plan == Plan.plus ? Icons.auto_awesome_rounded : Icons.headphones_rounded,
                        size: 18,
                        color: usage.plan == Plan.plus ? aur.brass : aur.inkMuted,
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              usage.plan.label,
                              style: AurType.sansStyle(context, size: 12.5, weight: FontWeight.w600),
                            ),
                            const SizedBox(height: 2),
                            Text(
                              'Resets ${DateFormat('d MMMM').format(usage.periodEnd)} · current billing period',
                              style: AurType.sansStyle(context, size: 9.5, color: aur.inkMuted),
                            ),
                          ],
                        ),
                      ),
                      AurTextAction(
                        label: usage.plan == Plan.plus ? 'Manage' : 'Upgrade',
                        onTap: () => context.push('/subscription'),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 22),
                AurCard(
                  padding: const EdgeInsets.fromLTRB(20, 18, 20, 18),
                  child: Column(
                    children: [
                      Row(
                        children: [
                          Text('VOICE AI', style: AurType.label(context, size: 8, letterSpacing: 1.4)),
                          const Spacer(),
                          Text(
                            '${(usage.voiceProgress * 100).round()}% USED',
                            style: AurType.label(context, size: 7, color: aur.brass),
                          ),
                        ],
                      ),
                      const SizedBox(height: 16),
                      SizedBox(
                        width: 160,
                        height: 160,
                        child: Stack(
                          alignment: Alignment.center,
                          children: [
                            TweenAnimationBuilder<double>(
                              tween: Tween(begin: 0, end: usage.voiceProgress),
                              duration: const Duration(milliseconds: 700),
                              curve: Curves.easeOutCubic,
                              builder: (context, value, child) {
                                return SizedBox(
                                  width: 160,
                                  height: 160,
                                  child: CircularProgressIndicator(
                                    value: value,
                                    strokeWidth: 5,
                                    strokeCap: StrokeCap.round,
                                    backgroundColor: aur.hairline.withValues(alpha: 0.55),
                                    valueColor: AlwaysStoppedAnimation(aur.brass),
                                  ),
                                );
                              },
                            ),
                            Column(
                              children: [
                                Text(
                                  '${usage.voiceMinutesRemaining}',
                                  style: AurType.display(context, size: 50, height: 0.9),
                                ),
                                const SizedBox(height: 2),
                                Text(
                                  'MIN LEFT',
                                  style: AurType.label(context, size: 7.5, letterSpacing: 1.5),
                                ),
                                const SizedBox(height: 6),
                                Text(
                                  'of ${usage.voiceLimitSeconds ~/ 60} min',
                                  style: AurType.sansStyle(context, size: 9.5, color: aur.inkFaint),
                                ),
                              ],
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: 15),
                      Text(
                        'Voice sessions count while the assistant is active. Ending a session stops the meter.',
                        textAlign: TextAlign.center,
                        style: AurType.sansStyle(context, size: 9.5, color: aur.inkMuted, height: 1.45),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 12),
                AurCard(
                  padding: const EdgeInsets.all(16),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Text('TEXT MESSAGES', style: AurType.label(context, size: 8, letterSpacing: 1.4)),
                          const Spacer(),
                          Text(
                            '${usage.textMessagesUsed} / ${usage.textLimit}',
                            style: AurType.monoStyle(context, size: 10.5, color: aur.ink),
                          ),
                        ],
                      ),
                      const SizedBox(height: 12),
                      ClipRRect(
                        borderRadius: BorderRadius.circular(4),
                        child: LinearProgressIndicator(
                          value: usage.textProgress,
                          minHeight: 5,
                          backgroundColor: aur.hairline.withValues(alpha: 0.55),
                          valueColor: AlwaysStoppedAnimation(aur.brass),
                        ),
                      ),
                      const SizedBox(height: 9),
                      Text(
                        'Each completed text-AI reply or tool request counts once. Failed provider requests are not charged.',
                        style: AurType.sansStyle(context, size: 9.5, color: aur.inkMuted, height: 1.45),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 22),
                AurSectionLabel(
                  label: 'Transcription',
                  trailing: Text('VOICE NOTES', style: AurType.label(context, size: 6.7, color: aur.inkFaint)),
                ),
                AurCard(
                  padding: const EdgeInsets.all(16),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Text('VOICE-NOTE AUDIO', style: AurType.label(context, size: 8, letterSpacing: 1.4)),
                          const Spacer(),
                          Text(
                            '${usage.transcriptionSecondsUsed} / ${usage.transcriptionLimitSeconds} sec',
                            style: AurType.monoStyle(context, size: 9.5, color: aur.ink),
                          ),
                        ],
                      ),
                      const SizedBox(height: 10),
                      ClipRRect(
                        borderRadius: BorderRadius.circular(4),
                        child: LinearProgressIndicator(
                          value: usage.transcriptionProgress,
                          minHeight: 5,
                          backgroundColor: aur.hairline.withValues(alpha: 0.55),
                          valueColor: AlwaysStoppedAnimation(aur.brass),
                        ),
                      ),
                      const SizedBox(height: 8),
                      Text(
                        '${usage.transcriptionMinutesRemaining} min of transcription left this period. Recordings are transcribed by Sarvam and deleted after save or discard; only the transcript and usage seconds remain.',
                        style: AurType.sansStyle(context, size: 9.5, color: aur.inkMuted, height: 1.45),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 22),
                AurSectionLabel(label: 'What counts'),
                AurCard(
                  padding: const EdgeInsets.all(15),
                  child: Column(
                    children: const [
                      _UsageRule(icon: Icons.graphic_eq_rounded, text: 'Voice session seconds on the active realtime connection.'),
                      _UsageRule(icon: Icons.chat_bubble_outline_rounded, text: 'Each completed text-AI reply.'),
                      _UsageRule(icon: Icons.translate_rounded, text: 'Translation and summary requests, once connected.'),
                      _UsageRule(icon: Icons.check_rounded, text: 'Browsing memories, notes, settings and device checks are free.', last: true),
                    ],
                  ),
                ),
                const SizedBox(height: 18),
                const AurInfoNote(
                  text:
                      'Voice, text and transcription usage is recorded by the backend and enforced before each request. The app keeps a local cache for offline display; the server remains the source of truth.',
                  icon: Icons.dns_outlined,
                ),
                const SizedBox(height: 20),
                if (usage.plan == Plan.free)
                  AurButton(
                    label: 'See AI Plus allowances',
                    icon: Icons.auto_awesome_rounded,
                    onTap: () => context.push('/subscription'),
                    expand: true,
                  )
                else
                  AurButton(
                    label: 'Manage plan',
                    icon: Icons.settings_outlined,
                    style: AurButtonStyle.secondary,
                    onTap: () => context.push('/subscription'),
                    expand: true,
                  ),
                const SizedBox(height: 10),
                Center(
                  child: Text(
                    'USAGE RESETS ${reset.toUpperCase()}  ·  SERVER METERED',
                    style: AurType.label(context, size: 6.8, letterSpacing: 1.1, color: aur.inkFaint),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _UsageRule extends StatelessWidget {
  const _UsageRule({required this.icon, required this.text, this.last = false});
  final IconData icon;
  final String text;
  final bool last;

  @override
  Widget build(BuildContext context) {
    final aur = context.aur;
    return Padding(
      padding: EdgeInsets.only(bottom: last ? 0 : 11),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(icon, size: 14, color: aur.brass),
          const SizedBox(width: 9),
          Expanded(
            child: Text(
              text,
              style: AurType.sansStyle(context, size: 10.5, color: aur.inkMuted, height: 1.45),
            ),
          ),
        ],
      ),
    );
  }
}
