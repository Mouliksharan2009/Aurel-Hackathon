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
import '../../shared/widgets/aur_orb.dart';

class HomeScreen extends StatelessWidget {
  const HomeScreen({super.key});

  void _openNewChat(BuildContext context) {
    final app = context.read<AppController>();
    final conversation = app.createConversation();
    context.push('/chat/${conversation.id}');
  }

  void _startSession(BuildContext context) {
    final app = context.read<AppController>();
    if (app.usage.voiceExhausted) {
      context.push('/subscription');
      return;
    }
    context.push('/live');
  }

  @override
  Widget build(BuildContext context) {
    final app = context.watch<AppController>();
    final aur = context.aur;
    final now = DateTime.now();
    final latest = app.conversations.isEmpty ? null : app.conversations.first;
    final connected = app.hasDevice;
    final exhausted = app.usage.voiceExhausted;
    final phoneMicOnBluetooth =
        connected && !app.device.inputRoute.toLowerCase().contains('bluetooth');

    return ListView(
      padding: const EdgeInsets.fromLTRB(20, 8, 20, 120),
      physics: const BouncingScrollPhysics(),
      children: [
        Row(
          children: [
            const AurelLogo(size: 15),
            const SizedBox(width: 10),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 4),
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(5),
                border: Border.all(color: aur.hairline),
              ),
              child: Text(
                'PROTOTYPE',
                style: AurType.label(
                  context,
                  size: 6.8,
                  letterSpacing: 1.1,
                  color: aur.inkFaint,
                ),
              ),
            ),
            const Spacer(),
            GlassIconButton(
              icon: Icons.chat_bubble_outline_rounded,
              tooltip: 'New conversation',
              onTap: () => _openNewChat(context),
            ),
            const SizedBox(width: 8),
            GlassIconButton(
              icon: Icons.settings_outlined,
              tooltip: 'Settings',
              onTap: () => context.push('/settings'),
            ),
          ],
        ),
        const SizedBox(height: 30),
        Text(
          '${greetingForHour(now.hour).toUpperCase()}, ${app.accountName.toUpperCase()}',
          style: AurType.label(context, letterSpacing: 1.8),
        ),
        const SizedBox(height: 12),
        Text(
          'Where should\nwe begin?',
          style: AurType.display(context, size: 45, height: 0.94),
        ),
        const SizedBox(height: 18),
        Align(
          alignment: Alignment.centerLeft,
          child: _DevicePill(
            connected: connected,
            device: app.device,
            onTap: () => context.go('/device'),
          ),
        ),
        const SizedBox(height: 20),
        Center(
          child: AurOrb(
            state: OrbState.idle,
            size: 220,
            label: exhausted ? 'View plans' : null,
            onTap: () => _startSession(context),
          ),
        ),
        const SizedBox(height: 14),
        Center(
          child: Column(
            children: [
              Text(
                exhausted ? 'Voice limit reached' : 'Talk to AUREL',
                style: AurType.display(context, size: 30, height: 1),
              ),
              const SizedBox(height: 7),
              Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Container(
                    width: 5,
                    height: 5,
                    decoration: BoxDecoration(
                      color: exhausted
                          ? aur.danger
                          : (connected ? aur.success : aur.inkFaint),
                      shape: BoxShape.circle,
                    ),
                  ),
                  const SizedBox(width: 6),
                  Flexible(
                    child: Text(
                      exhausted
                          ? 'ALLOWANCE USED  ·  TAP TO SEE PLANS'
                          : connected
                          ? 'THROUGH ${app.device.name.toUpperCase()}  ·  LIVE VOICE'
                          : 'THROUGH PHONE SPEAKER  ·  LIVE VOICE',
                      style: AurType.label(
                        context,
                        size: 7.6,
                        letterSpacing: 1.25,
                        color: aur.inkFaint,
                      ),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                ],
              ),
              if (phoneMicOnBluetooth) ...[
                const SizedBox(height: 9),
                AurChip(
                  label: 'PHONE MIC ACTIVE  ·  CHECK ROUTE',
                  icon: Icons.mic_none_rounded,
                  color: aur.brass,
                  compact: true,
                  onTap: () => context.go('/device'),
                ),
              ],
            ],
          ),
        ),
        const SizedBox(height: 28),
        AurCard(
          onTap: () => context.push('/eyes'),
          padding: const EdgeInsets.fromLTRB(16, 15, 14, 15),
          borderColor: aur.brass.withValues(alpha: 0.28),
          child: Row(
            children: [
              Container(
                width: 44,
                height: 44,
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(13),
                  color: aur.brass.withValues(alpha: 0.11),
                  border: Border.all(color: aur.brass.withValues(alpha: 0.24)),
                ),
                child: Icon(Icons.visibility_outlined, size: 21, color: aur.brass),
              ),
              const SizedBox(width: 13),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'AUREL Eyes',
                      style: AurType.sansStyle(
                        context,
                        size: 14.5,
                        weight: FontWeight.w600,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      'On-device camera assistant · objects, distance, text',
                      style: AurType.sansStyle(
                        context,
                        size: 10.5,
                        color: aur.inkMuted,
                      ),
                    ),
                  ],
                ),
              ),
              Icon(Icons.arrow_forward_rounded, size: 17, color: aur.brass),
            ],
          ),
        ),
        const SizedBox(height: 24),
        AurSectionLabel(
          label: 'Quick actions',
          trailing: Text(
            'YOUR MOMENT, SHORTER',
            style: AurType.label(
              context,
              size: 7.3,
              letterSpacing: 1,
              color: aur.inkFaint,
            ),
          ),
        ),
        SizedBox(
          height: 96,
          child: Stack(
            children: [
              ListView(
                scrollDirection: Axis.horizontal,
                physics: const BouncingScrollPhysics(),
                children: [
                  _QuickAction(
                    icon: Icons.visibility_outlined,
                    label: 'AUREL Eyes',
                    caption: 'On-device camera',
                    onTap: () => context.push('/eyes'),
                  ),
                  _QuickAction(
                    icon: Icons.translate_rounded,
                    label: 'Translate',
                    caption: 'Live interpreter',
                    onTap: () => context.push('/tools/interpreter'),
                  ),
                  _QuickAction(
                    icon: Icons.mic_none_rounded,
                    label: 'Voice note',
                    caption: 'Capture a thought',
                    onTap: () => context.push('/notes/record'),
                  ),
                  _QuickAction(
                    icon: Icons.chat_bubble_outline_rounded,
                    label: 'Ask',
                    caption: 'Type instead',
                    onTap: () => _openNewChat(context),
                  ),
                  _QuickAction(
                    icon: Icons.auto_awesome_outlined,
                    label: 'Summary',
                    caption: 'Make it shorter',
                    onTap: () => context.push('/tools/summary'),
                  ),
                  _QuickAction(
                    icon: Icons.wb_twilight_rounded,
                    label: 'Briefing',
                    caption: 'Preview · Phase 2',
                    preview: true,
                    onTap: () => context.push('/tools/briefing'),
                  ),
                  _QuickAction(
                    icon: Icons.notifications_none_rounded,
                    label: 'Reminders',
                    caption: 'Preview · Phase 2',
                    preview: true,
                    onTap: () => context.push('/reminders'),
                  ),
                ],
              ),
              Positioned(
                right: 0,
                top: 0,
                bottom: 0,
                child: IgnorePointer(
                  child: Container(
                    width: 24,
                    decoration: BoxDecoration(
                      gradient: LinearGradient(
                        colors: [aur.bg.withValues(alpha: 0), aur.bg],
                      ),
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 30),
        AurSectionLabel(
          label: 'Pick up the thread',
          trailing: AurTextAction(
            label: 'History',
            icon: Icons.history_rounded,
            onTap: () => context.push('/history'),
          ),
        ),
        if (latest != null)
          _RecentConversationCard(
            conversation: latest,
            onTap: () => context.push('/chat/${latest.id}'),
          )
        else
          AurCard(
            onTap: () => _openNewChat(context),
            padding: const EdgeInsets.all(20),
            child: Row(
              children: [
                Icon(Icons.forum_outlined, size: 22, color: aur.brass),
                const SizedBox(width: 14),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'No conversations yet',
                        style: AurType.sansStyle(
                          context,
                          size: 14,
                          weight: FontWeight.w500,
                        ),
                      ),
                      const SizedBox(height: 3),
                      Text(
                        'Start with a question, typed or spoken.',
                        style: AurType.sansStyle(
                          context,
                          size: 11.5,
                          color: aur.inkMuted,
                        ),
                      ),
                    ],
                  ),
                ),
                Icon(
                  Icons.arrow_forward_rounded,
                  size: 17,
                  color: aur.inkFaint,
                ),
              ],
            ),
          ),
        const SizedBox(height: 30),
        _AllowanceCard(usage: app.usage),
        const SizedBox(height: 26),
        AurScaffoldHint(
          text: 'AUDIO IS NOT RETAINED BY DEFAULT  ·  AUREL 0.1',
          icon: Icons.lock_outline_rounded,
        ),
      ],
    );
  }
}

class _DevicePill extends StatelessWidget {
  const _DevicePill({
    required this.connected,
    required this.device,
    required this.onTap,
  });

  final bool connected;
  final BluetoothDevice device;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final aur = context.aur;
    return Material(
      color: aur.surface.withValues(alpha: 0.7),
      shape: StadiumBorder(
        side: BorderSide(color: aur.hairline.withValues(alpha: 0.9)),
      ),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(11, 8, 10, 8),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(
                connected ? Icons.headphones_rounded : Icons.volume_up_outlined,
                size: 14,
                color: connected ? aur.brass : aur.inkMuted,
              ),
              const SizedBox(width: 8),
              ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 150),
                child: Text(
                  connected ? device.name : 'Phone speaker',
                  style: AurType.sansStyle(
                    context,
                    size: 11.5,
                    weight: FontWeight.w500,
                  ),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
              ),
              const SizedBox(width: 8),
              Container(width: 1, height: 10, color: aur.hairline),
              const SizedBox(width: 8),
              Container(
                width: 5,
                height: 5,
                decoration: BoxDecoration(
                  color: connected ? aur.success : aur.inkFaint,
                  shape: BoxShape.circle,
                ),
              ),
              const SizedBox(width: 5),
              Text(
                connected
                    ? device.batteryAvailable
                          ? '${device.battery}%'
                          : device.codec.split('·').first.trim()
                    : 'READY',
                style: AurType.monoStyle(
                  context,
                  size: 9.5,
                  color: aur.inkMuted,
                ),
              ),
              const SizedBox(width: 4),
              Icon(Icons.chevron_right_rounded, size: 15, color: aur.inkFaint),
            ],
          ),
        ),
      ),
    );
  }
}

class _QuickAction extends StatelessWidget {
  const _QuickAction({
    required this.icon,
    required this.label,
    required this.caption,
    required this.onTap,
    this.preview = false,
  });

  final IconData icon;
  final String label;
  final String caption;
  final VoidCallback onTap;
  final bool preview;

  @override
  Widget build(BuildContext context) {
    final aur = context.aur;
    return Padding(
      padding: const EdgeInsets.only(right: 9),
      child: SizedBox(
        width: 112,
        child: AurCard(
          onTap: onTap,
          padding: const EdgeInsets.fromLTRB(12, 12, 12, 10),
          radius: 17,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Container(
                    width: 28,
                    height: 28,
                    decoration: BoxDecoration(
                      color: aur.brass.withValues(alpha: 0.09),
                      borderRadius: BorderRadius.circular(9),
                      border: Border.all(
                        color: aur.brass.withValues(alpha: 0.15),
                      ),
                    ),
                    child: Icon(icon, size: 14, color: aur.brass),
                  ),
                  const Spacer(),
                  if (preview)
                    Container(
                      width: 4,
                      height: 4,
                      decoration: BoxDecoration(
                        color: aur.brass,
                        shape: BoxShape.circle,
                      ),
                    ),
                ],
              ),
              const Spacer(),
              Text(
                label,
                style: AurType.sansStyle(
                  context,
                  size: 12,
                  weight: FontWeight.w600,
                ),
                maxLines: 1,
              ),
              const SizedBox(height: 1),
              Text(
                caption,
                style: AurType.sansStyle(
                  context,
                  size: 8.5,
                  color: aur.inkFaint,
                ),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _RecentConversationCard extends StatelessWidget {
  const _RecentConversationCard({
    required this.conversation,
    required this.onTap,
  });

  final Conversation conversation;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final aur = context.aur;
    final last = conversation.lastMessage;
    final preview = last == null
        ? 'No messages yet'
        : last.content.replaceAll('\n', ' ');
    return AurCard(
      onTap: onTap,
      padding: const EdgeInsets.fromLTRB(16, 15, 16, 15),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                width: 6,
                height: 6,
                decoration: BoxDecoration(
                  color: aur.brass.withValues(alpha: 0.7),
                  shape: BoxShape.circle,
                ),
              ),
              const SizedBox(width: 7),
              Text(
                'CONVERSATION  ·  ${relativeDay(conversation.updatedAt).toUpperCase()}',
                style: AurType.label(context, size: 7.6, letterSpacing: 1.2),
              ),
              const Spacer(),
              Text(
                clockLabel(conversation.updatedAt),
                style: AurType.monoStyle(
                  context,
                  size: 9.5,
                  color: aur.inkFaint,
                ),
              ),
            ],
          ),
          const SizedBox(height: 11),
          Text(
            conversation.title,
            style: AurType.serifText(context, size: 22, height: 1.12),
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
          ),
          const SizedBox(height: 6),
          Text(
            preview,
            style: AurType.sansStyle(
              context,
              size: 11.5,
              color: aur.inkMuted,
              height: 1.45,
            ),
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
          ),
          const SizedBox(height: 12),
          Row(
            children: [
              Text(
                '${conversation.messages.length} messages',
                style: AurType.sansStyle(
                  context,
                  size: 9.5,
                  color: aur.inkFaint,
                ),
              ),
              const Spacer(),
              Text(
                'Continue',
                style: AurType.sansStyle(
                  context,
                  size: 10.5,
                  color: aur.brassText,
                  weight: FontWeight.w500,
                ),
              ),
              const SizedBox(width: 3),
              Icon(Icons.arrow_forward_rounded, size: 13, color: aur.brassText),
            ],
          ),
        ],
      ),
    );
  }
}

class _AllowanceCard extends StatelessWidget {
  const _AllowanceCard({required this.usage});

  final Usage usage;

  @override
  Widget build(BuildContext context) {
    final aur = context.aur;
    final minutes = usage.voiceMinutesRemaining;
    return AurCard(
      onTap: () => context.push('/usage'),
      padding: const EdgeInsets.all(16),
      child: Column(
        children: [
          Row(
            children: [
              Text(
                'VOICE ALLOWANCE',
                style: AurType.label(context, size: 8.3, letterSpacing: 1.3),
              ),
              const Spacer(),
              AurChip(
                label: usage.plan == Plan.plus ? 'AI PLUS' : 'FREE',
                compact: true,
                color: usage.plan == Plan.plus ? aur.brass : aur.inkMuted,
              ),
            ],
          ),
          const SizedBox(height: 12),
          Row(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              Text(
                '$minutes',
                style: AurType.display(context, size: 34, height: 0.9),
              ),
              const SizedBox(width: 4),
              Padding(
                padding: const EdgeInsets.only(bottom: 4),
                child: Text(
                  'min left',
                  style: AurType.sansStyle(
                    context,
                    size: 11,
                    color: aur.inkMuted,
                  ),
                ),
              ),
              const Spacer(),
              Icon(Icons.arrow_outward_rounded, size: 15, color: aur.inkFaint),
            ],
          ),
          const SizedBox(height: 12),
          ClipRRect(
            borderRadius: BorderRadius.circular(4),
            child: LinearProgressIndicator(
              value: usage.voiceProgress,
              minHeight: 4,
              backgroundColor: aur.hairline.withValues(alpha: 0.6),
              valueColor: AlwaysStoppedAnimation(aur.brass),
            ),
          ),
          const SizedBox(height: 9),
          Row(
            children: [
              Text(
                'Resets ${DateFormat('d MMM').format(usage.periodEnd)}',
                style: AurType.sansStyle(context, size: 9, color: aur.inkFaint),
              ),
              const Spacer(),
              Text(
                'Metered, capped, no surprises',
                style: AurType.sansStyle(context, size: 9, color: aur.inkFaint),
              ),
            ],
          ),
        ],
      ),
    );
  }
}
