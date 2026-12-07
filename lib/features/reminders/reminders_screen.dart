import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../app/theme/aur_colors.dart';
import '../../app/theme/aur_type.dart';
import '../../core/app_controller.dart';
import '../../core/models.dart';
import '../../shared/widgets/aur_background.dart';
import '../../shared/widgets/aur_buttons.dart';
import '../../shared/widgets/aur_common.dart';

class RemindersScreen extends StatefulWidget {
  const RemindersScreen({super.key});

  @override
  State<RemindersScreen> createState() => _RemindersScreenState();
}

class _RemindersScreenState extends State<RemindersScreen> {
  Future<void> _addReminder() async {
    final controller = TextEditingController();
    var dueChoice = 0;
    await showAurSheet<void>(
      context: context,
      child: StatefulBuilder(
        builder: (context, setSheetState) {
          final aur = context.aur;
          final now = DateTime.now();
          final dueOptions = [
            ('Today · 5:00 PM', DateTime(now.year, now.month, now.day, 17)),
            ('Tomorrow · 9:00 AM', DateTime(now.year, now.month, now.day + 1, 9)),
            ('No time', null),
          ];
          return Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text('New reminder', style: AurType.display(context, size: 30)),
              const SizedBox(height: 8),
              Text(
                'You confirm the details before anything is saved. Notifications are not scheduled in this prototype.',
                style: AurType.sansStyle(context, size: 11.5, color: aur.inkMuted, height: 1.5),
              ),
              const SizedBox(height: 16),
              TextField(
                controller: controller,
                autofocus: true,
                style: AurType.sansStyle(context, size: 14),
                decoration: const InputDecoration(hintText: 'What should AUREL remind you about?'),
                onChanged: (_) => setSheetState(() {}),
              ),
              const SizedBox(height: 16),
              Text('WHEN', style: AurType.label(context)),
              const SizedBox(height: 9),
              Wrap(
                spacing: 7,
                runSpacing: 7,
                children: List.generate(dueOptions.length, (index) {
                  final selected = dueChoice == index;
                  return GestureDetector(
                    onTap: () => setSheetState(() => dueChoice = index),
                    child: Container(
                      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 9),
                      decoration: BoxDecoration(
                        color: selected ? aur.ink : Colors.transparent,
                        borderRadius: BorderRadius.circular(999),
                        border: Border.all(color: selected ? Colors.transparent : aur.hairline),
                      ),
                      child: Text(
                        dueOptions[index].$1,
                        style: AurType.sansStyle(
                          context,
                          size: 11,
                          color: selected ? aur.bg : aur.inkMuted,
                        ),
                      ),
                    ),
                  );
                }),
              ),
              const SizedBox(height: 18),
              AurButton(
                label: 'Add reminder',
                icon: Icons.check_rounded,
                enabled: controller.text.trim().isNotEmpty,
                onTap: () {
                  if (controller.text.trim().isEmpty) return;
                  context.read<AppController>().addReminder(
                        controller.text,
                        dueOptions[dueChoice].$2,
                      );
                  Navigator.of(context).pop();
                },
                expand: true,
              ),
            ],
          );
        },
      ),
    );
    controller.dispose();
  }

  String _dueLabel(DateTime? due) {
    if (due == null) return 'No time set';
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    final day = DateTime(due.year, due.month, due.day);
    final diff = day.difference(today).inDays;
    final time = clockLabel(due);
    if (diff == 0) return 'Today · $time';
    if (diff == 1) return 'Tomorrow · $time';
    return '${relativeDay(due)} · $time';
  }

  @override
  Widget build(BuildContext context) {
    final app = context.watch<AppController>();
    final aur = context.aur;
    final open = app.reminders.where((r) => !r.done).toList();
    final done = app.reminders.where((r) => r.done).toList();

    return AurelScaffold(
      child: Column(
        children: [
          AurTopBar(
            showBack: true,
            title: 'Reminders',
            padding: const EdgeInsets.fromLTRB(20, 6, 20, 6),
            actions: [
              GlassIconButton(
                icon: Icons.add_rounded,
                tooltip: 'New reminder',
                color: aur.brass,
                onTap: _addReminder,
              ),
            ],
          ),
          Expanded(
            child: ListView(
              padding: const EdgeInsets.fromLTRB(20, 18, 20, 28),
              physics: const BouncingScrollPhysics(),
              children: [
                Text('A GENTLE NUDGE', style: AurType.label(context, letterSpacing: 1.8)),
                const SizedBox(height: 13),
                Text(
                  'Don’t hold it\nall in your head.',
                  style: AurType.display(context, size: 41, height: 0.95),
                ),
                const SizedBox(height: 13),
                Text(
                  'A local reminder list for the prototype. Extracting reminders from conversation, repeated alerts and notifications arrives in Phase 2.',
                  style: AurType.sansStyle(context, size: 11.5, color: aur.inkMuted, height: 1.55),
                ),
                const SizedBox(height: 20),
                const AurInfoNote(
                  text:
                      'Preview only: nothing will buzz or notify yet. No reminder is created from a conversation until you confirm the exact details.',
                  icon: Icons.notifications_paused_outlined,
                ),
                const SizedBox(height: 22),
                AurSectionLabel(
                  label: 'Open',
                  trailing: Text('${open.length}', style: AurType.monoStyle(context, size: 9, color: aur.inkFaint)),
                ),
                if (open.isEmpty)
                  const AurEmptyState(
                    icon: Icons.check_circle_outline_rounded,
                    title: 'Nothing open',
                    message: 'A clear list. Add something only when it deserves the space.',
                  )
                else
                  ...open.map((reminder) => Padding(
                        padding: const EdgeInsets.only(bottom: 9),
                        child: _ReminderTile(
                          reminder: reminder,
                          dueLabel: _dueLabel(reminder.dueAt),
                          onToggle: () => app.toggleReminder(reminder.id),
                          onDelete: () => app.deleteReminder(reminder.id),
                        ),
                      )),
                if (done.isNotEmpty) ...[
                  const SizedBox(height: 18),
                  AurSectionLabel(
                    label: 'Done',
                    trailing: Text('${done.length}', style: AurType.monoStyle(context, size: 9, color: aur.inkFaint)),
                  ),
                  ...done.map((reminder) => Padding(
                        padding: const EdgeInsets.only(bottom: 9),
                        child: _ReminderTile(
                          reminder: reminder,
                          dueLabel: _dueLabel(reminder.dueAt),
                          onToggle: () => app.toggleReminder(reminder.id),
                          onDelete: () => app.deleteReminder(reminder.id),
                        ),
                      )),
                ],
                const SizedBox(height: 14),
                AurButton(
                  label: 'Add a reminder',
                  icon: Icons.add_rounded,
                  style: AurButtonStyle.secondary,
                  onTap: _addReminder,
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

class _ReminderTile extends StatelessWidget {
  const _ReminderTile({
    required this.reminder,
    required this.dueLabel,
    required this.onToggle,
    required this.onDelete,
  });

  final Reminder reminder;
  final String dueLabel;
  final VoidCallback onToggle;
  final VoidCallback onDelete;

  @override
  Widget build(BuildContext context) {
    final aur = context.aur;
    return AurCard(
      padding: const EdgeInsets.fromLTRB(12, 11, 6, 11),
      color: reminder.done ? aur.surface.withValues(alpha: 0.4) : null,
      child: Row(
        children: [
          GestureDetector(
            onTap: onToggle,
            child: Container(
              width: 25,
              height: 25,
              margin: const EdgeInsets.only(left: 2),
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: reminder.done ? aur.brass : Colors.transparent,
                border: Border.all(
                  color: reminder.done ? aur.brass : aur.hairline,
                  width: 1.3,
                ),
              ),
              child: reminder.done
                  ? const Icon(Icons.check_rounded, size: 14, color: Color(0xFF171208))
                  : null,
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  reminder.title,
                  style: AurType.sansStyle(
                    context,
                    size: 13,
                    weight: FontWeight.w500,
                    color: reminder.done ? aur.inkFaint : aur.ink,
                  ),
                ),
                const SizedBox(height: 3),
                Text(
                  dueLabel,
                  style: AurType.sansStyle(
                    context,
                    size: 9.5,
                    color: reminder.done ? aur.inkFaint : aur.inkMuted,
                  ),
                ),
              ],
            ),
          ),
          IconButton(
            onPressed: onDelete,
            icon: Icon(Icons.close_rounded, size: 16, color: aur.inkFaint),
            visualDensity: VisualDensity.compact,
            tooltip: 'Delete reminder',
          ),
        ],
      ),
    );
  }
}
