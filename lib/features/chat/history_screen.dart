import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';

import '../../app/theme/aur_colors.dart';
import '../../app/theme/aur_type.dart';
import '../../core/app_controller.dart';
import '../../core/models.dart';
import '../../shared/widgets/aur_background.dart';
import '../../shared/widgets/aur_buttons.dart';
import '../../shared/widgets/aur_common.dart';

class HistoryScreen extends StatefulWidget {
  const HistoryScreen({super.key});

  @override
  State<HistoryScreen> createState() => _HistoryScreenState();
}

class _HistoryScreenState extends State<HistoryScreen> {
  String _query = '';

  Future<void> _showActions(Conversation conversation) async {
    final app = context.read<AppController>();
    await showAurSheet<void>(
      context: context,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(conversation.title, style: AurType.display(context, size: 30)),
          const SizedBox(height: 8),
          Text(
            '${conversation.messages.length} messages · ${relativeDay(conversation.updatedAt)}',
            style: AurType.sansStyle(context, size: 11, color: context.aur.inkMuted),
          ),
          const SizedBox(height: 20),
          AurButton(
            label: 'Continue conversation',
            icon: Icons.arrow_forward_rounded,
            style: AurButtonStyle.secondary,
            onTap: () {
              Navigator.of(context).pop();
              context.push('/chat/${conversation.id}');
            },
            expand: true,
          ),
          const SizedBox(height: 9),
          AurButton(
            label: 'Rename',
            icon: Icons.edit_outlined,
            style: AurButtonStyle.secondary,
            onTap: () {
              Navigator.of(context).pop();
              _rename(conversation);
            },
            expand: true,
          ),
          const SizedBox(height: 9),
          AurButton(
            label: 'Delete conversation',
            icon: Icons.delete_outline_rounded,
            style: AurButtonStyle.danger,
            onTap: () async {
              Navigator.of(context).pop();
              final confirmed = await showAurConfirm(
                context: context,
                title: 'Delete this conversation?',
                message: 'This removes it and its messages from this device. Memories saved from it stay in Memory.',
                confirmLabel: 'Delete',
                danger: true,
              );
              if (confirmed && mounted) {
                app.deleteConversation(conversation.id);
                showAurToast(context, 'Conversation deleted', icon: Icons.check_rounded);
              }
            },
            expand: true,
          ),
        ],
      ),
    );
  }

  Future<void> _rename(Conversation conversation) async {
    final app = context.read<AppController>();
    final controller = TextEditingController(text: conversation.title);
    await showAurSheet<void>(
      context: context,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text('Rename', style: AurType.display(context, size: 30)),
          const SizedBox(height: 16),
          TextField(
            controller: controller,
            autofocus: true,
            style: AurType.sansStyle(context, size: 14),
            decoration: const InputDecoration(hintText: 'Conversation title'),
          ),
          const SizedBox(height: 16),
          AurButton(
            label: 'Save title',
            onTap: () {
              app.renameConversation(conversation.id, controller.text);
              Navigator.of(context).pop();
            },
            expand: true,
          ),
        ],
      ),
    );
    controller.dispose();
  }

  Future<void> _clearAll(AppController app) async {
    if (app.conversations.isEmpty) return;
    final confirmed = await showAurConfirm(
      context: context,
      title: 'Clear conversation history?',
      message:
          'All ${app.conversations.length} conversations will be deleted. Saved memories and voice notes are not affected.',
      confirmLabel: 'Clear all',
      danger: true,
    );
    if (!confirmed || !mounted) return;
    app.clearConversations();
    showAurToast(context, 'Conversation history cleared', icon: Icons.check_rounded);
  }

  String _groupLabel(DateTime date) {
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    final day = DateTime(date.year, date.month, date.day);
    final diff = today.difference(day).inDays;
    if (diff == 0) return 'Today';
    if (diff == 1) return 'Yesterday';
    if (diff < 7) return 'Previous 7 days';
    return 'Earlier';
  }

  @override
  Widget build(BuildContext context) {
    final app = context.watch<AppController>();
    final aur = context.aur;
    final q = _query.trim().toLowerCase();
    final filtered = app.conversations.where((c) {
      if (q.isEmpty) return true;
      return c.title.toLowerCase().contains(q) ||
          c.messages.any((m) => m.content.toLowerCase().contains(q));
    }).toList();

    final groups = <String, List<Conversation>>{};
    for (final conversation in filtered) {
      groups.putIfAbsent(_groupLabel(conversation.updatedAt), () => []).add(conversation);
    }
    final order = ['Today', 'Yesterday', 'Previous 7 days', 'Earlier'];

    return AurelScaffold(
      child: Column(
        children: [
          AurTopBar(
            showBack: true,
            title: 'History',
            padding: const EdgeInsets.fromLTRB(20, 6, 20, 6),
            actions: [
              GlassIconButton(
                icon: Icons.add_comment_outlined,
                tooltip: 'New conversation',
                color: aur.brass,
                onTap: () {
                  final created = app.createConversation();
                  context.push('/chat/${created.id}');
                },
              ),
            ],
          ),
          Expanded(
            child: ListView(
              padding: const EdgeInsets.fromLTRB(20, 20, 20, 28),
              physics: const BouncingScrollPhysics(),
              children: [
                Text('THREADS, KEPT', style: AurType.label(context, letterSpacing: 1.9)),
                const SizedBox(height: 13),
                Row(
                  crossAxisAlignment: CrossAxisAlignment.end,
                  children: [
                    Expanded(
                      child: Text(
                        'Pick up\nwhere you left off.',
                        style: AurType.display(context, size: 40, height: 0.95),
                      ),
                    ),
                    if (app.conversations.isNotEmpty)
                      AurTextAction(
                        label: 'Clear all',
                        color: aur.danger,
                        onTap: () => _clearAll(app),
                      ),
                  ],
                ),
                const SizedBox(height: 16),
                Text(
                  'Conversation history and memories are separate. Deleting a thread never deletes a memory without asking.',
                  style: AurType.sansStyle(context, size: 11.5, color: aur.inkMuted, height: 1.5),
                ),
                const SizedBox(height: 20),
                AurSearchField(
                  hint: 'Search conversations',
                  onChanged: (value) => setState(() => _query = value),
                  padding: EdgeInsets.zero,
                ),
                const SizedBox(height: 20),
                if (filtered.isEmpty)
                  AurEmptyState(
                    icon: q.isEmpty ? Icons.forum_outlined : Icons.search_off_rounded,
                    title: q.isEmpty ? 'No conversations yet' : 'Nothing matches',
                    message: q.isEmpty
                        ? 'Your first question can be typed or spoken. Threads appear here.'
                        : 'Try a shorter search, or start a new conversation.',
                    actionLabel: q.isEmpty ? 'Start a conversation' : null,
                    onAction: q.isEmpty
                        ? () {
                            final created = app.createConversation();
                            context.push('/chat/${created.id}');
                          }
                        : null,
                  )
                else
                  ...order.where(groups.containsKey).expand((label) {
                    final items = groups[label]!;
                    return [
                      Padding(
                        padding: const EdgeInsets.only(bottom: 9, top: 6),
                        child: AurSectionLabel(
                          label: label,
                          trailing: Text(
                            '${items.length}',
                            style: AurType.monoStyle(context, size: 9, color: aur.inkFaint),
                          ),
                        ),
                      ),
                      ...items.map((conversation) {
                        final last = conversation.lastMessage;
                        final preview = last == null
                            ? 'No messages yet'
                            : last.content.replaceAll('\n', ' ');
                        return Padding(
                          padding: const EdgeInsets.only(bottom: 9),
                          child: AurCard(
                            onTap: () => context.push('/chat/${conversation.id}'),
                            padding: const EdgeInsets.fromLTRB(15, 13, 7, 13),
                            child: Row(
                              children: [
                                Container(
                                  width: 34,
                                  height: 34,
                                  decoration: BoxDecoration(
                                    color: aur.surfaceHigh.withValues(alpha: 0.6),
                                    borderRadius: BorderRadius.circular(10),
                                    border: Border.all(color: aur.hairline.withValues(alpha: 0.7)),
                                  ),
                                  child: Icon(Icons.forum_outlined, size: 15, color: aur.inkMuted),
                                ),
                                const SizedBox(width: 12),
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment: CrossAxisAlignment.start,
                                    children: [
                                      Row(
                                        children: [
                                          Expanded(
                                            child: Text(
                                              conversation.title,
                                              style: AurType.serifText(context, size: 18, height: 1.1),
                                              maxLines: 1,
                                              overflow: TextOverflow.ellipsis,
                                            ),
                                          ),
                                          const SizedBox(width: 8),
                                          Text(
                                            clockLabel(conversation.updatedAt),
                                            style: AurType.monoStyle(context, size: 8.5, color: aur.inkFaint),
                                          ),
                                        ],
                                      ),
                                      const SizedBox(height: 4),
                                      Text(
                                        preview,
                                        style: AurType.sansStyle(
                                          context,
                                          size: 10.5,
                                          color: aur.inkMuted,
                                          height: 1.4,
                                        ),
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis,
                                      ),
                                      const SizedBox(height: 4),
                                      Text(
                                        '${conversation.messages.length} messages',
                                        style: AurType.sansStyle(context, size: 8.5, color: aur.inkFaint),
                                      ),
                                    ],
                                  ),
                                ),
                                IconButton(
                                  onPressed: () => _showActions(conversation),
                                  icon: Icon(Icons.more_horiz_rounded, size: 17, color: aur.inkFaint),
                                  visualDensity: VisualDensity.compact,
                                  tooltip: 'Conversation options',
                                ),
                              ],
                            ),
                          ),
                        );
                      }),
                      const SizedBox(height: 12),
                    ];
                  }),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
