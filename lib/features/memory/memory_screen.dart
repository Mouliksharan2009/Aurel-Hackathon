import 'dart:async';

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

class MemoryScreen extends StatefulWidget {
  const MemoryScreen({super.key});

  @override
  State<MemoryScreen> createState() => _MemoryScreenState();
}

class _MemoryScreenState extends State<MemoryScreen> {
  int _segment = 0;
  String _query = '';
  MemoryCategory? _category;
  String? _playingNoteId;
  Timer? _playTimer;

  @override
  void dispose() {
    _playTimer?.cancel();
    super.dispose();
  }

  void _playNote(String id) {
    _playTimer?.cancel();
    setState(() => _playingNoteId = id);
    _playTimer = Timer(const Duration(seconds: 4), () {
      if (mounted) setState(() => _playingNoteId = null);
    });
  }

  void _openComposer(BuildContext context) {
    if (_segment == 0) {
      context.push('/memory/new');
    } else {
      context.push('/notes/record');
    }
  }

  Future<void> _showMemoryActions(BuildContext context, MemoryItem item) async {
    await showAurSheet<void>(
      context: context,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text('Memory', style: AurType.display(context, size: 30)),
          const SizedBox(height: 12),
          Text(
            item.content,
            style: AurType.sansStyle(
              context,
              size: 13,
              color: context.aur.inkMuted,
              height: 1.55,
            ),
          ),
          const SizedBox(height: 20),
          AurButton(
            label: 'Edit memory',
            icon: Icons.edit_outlined,
            onTap: () {
              Navigator.of(context).pop();
              context.push('/memory/edit/${item.id}');
            },
            style: AurButtonStyle.secondary,
            expand: true,
          ),
          const SizedBox(height: 10),
          AurButton(
            label: 'Delete memory',
            icon: Icons.delete_outline_rounded,
            onTap: () async {
              Navigator.of(context).pop();
              final confirmed = await showAurConfirm(
                context: context,
                title: 'Delete this memory?',
                message: 'AUREL will no longer use this in future conversations. This can’t be undone.',
                confirmLabel: 'Delete',
                danger: true,
              );
              if (confirmed && context.mounted) {
                context.read<AppController>().deleteMemory(item.id);
                showAurToast(context, 'Memory deleted', icon: Icons.check_rounded);
              }
            },
            style: AurButtonStyle.danger,
            expand: true,
          ),
        ],
      ),
    );
  }

  Future<void> _showNoteActions(BuildContext context, VoiceNote note) async {
    await showAurSheet<void>(
      context: context,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(note.title, style: AurType.display(context, size: 30)),
          const SizedBox(height: 12),
          Text(
            note.transcript,
            style: AurType.sansStyle(
              context,
              size: 13,
              color: context.aur.inkMuted,
              height: 1.55,
            ),
          ),
          const SizedBox(height: 20),
          AurButton(
            label: 'Open note',
            icon: Icons.edit_outlined,
            onTap: () {
              Navigator.of(context).pop();
              context.push('/notes/${note.id}/edit');
            },
            style: AurButtonStyle.secondary,
            expand: true,
          ),
          const SizedBox(height: 10),
          AurButton(
            label: 'Delete note',
            icon: Icons.delete_outline_rounded,
            onTap: () async {
              Navigator.of(context).pop();
              final confirmed = await showAurConfirm(
                context: context,
                title: 'Delete this note?',
                message: 'The transcript will be removed from this device.',
                confirmLabel: 'Delete',
                danger: true,
              );
              if (confirmed && context.mounted) {
                context.read<AppController>().deleteNote(note.id);
                showAurToast(context, 'Note deleted', icon: Icons.check_rounded);
              }
            },
            style: AurButtonStyle.danger,
            expand: true,
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final app = context.watch<AppController>();
    final aur = context.aur;
    final q = _query.trim().toLowerCase();

    final memories = app.memories.where((m) {
      final matchesQuery = q.isEmpty || m.content.toLowerCase().contains(q);
      final matchesCategory = _category == null || m.category == _category;
      return matchesQuery && matchesCategory;
    }).toList();

    final notes = app.notes
        .where((n) =>
            q.isEmpty ||
            n.title.toLowerCase().contains(q) ||
            n.transcript.toLowerCase().contains(q))
        .toList();

    return ListView(
      padding: const EdgeInsets.fromLTRB(20, 10, 20, 120),
      physics: const BouncingScrollPhysics(),
      children: [
        Row(
          children: [
            Text('MEMORY', style: AurType.label(context, letterSpacing: 2)),
            const Spacer(),
            GlassIconButton(
              icon: Icons.add_rounded,
              tooltip: _segment == 0 ? 'New memory' : 'Record voice note',
              onTap: (_segment == 0 && !app.settings.memoryEnabled)
                  ? null
                  : () => _openComposer(context),
              color: (_segment == 0 && !app.settings.memoryEnabled) ? aur.inkFaint : aur.brass,
            ),
          ],
        ),
        const SizedBox(height: 24),
        Text(
          _segment == 0 ? 'What matters.' : 'Thoughts,\nkept close.',
          style: AurType.display(context, size: 45, height: 0.95),
        ),
        const SizedBox(height: 12),
        Text(
          _segment == 0
              ? 'Saved only when you say so. Review it, edit it, or remove it — always.'
              : 'Record a thought and turn it into a transcript. Raw audio is not kept by default.',
          style: AurType.sansStyle(context, size: 12.5, color: aur.inkMuted, height: 1.55),
        ),
        const SizedBox(height: 22),
        AurSegmentedControl<int>(
          values: const [0, 1],
          selected: _segment,
          labelBuilder: (value) => value == 0
              ? 'Memories  ${app.memories.length}'
              : 'Voice notes  ${app.notes.length}',
          onChanged: (value) => setState(() {
            _segment = value;
            _query = '';
            _category = null;
          }),
        ),
        const SizedBox(height: 16),
        if (_segment == 0)
          _MemoryToggleCard(
            enabled: app.settings.memoryEnabled,
            onChanged: (value) => app.setMemoryEnabled(value),
          ),
        if (_segment == 0 && !app.settings.memoryEnabled) ...[
          const SizedBox(height: 12),
          const AurInfoNote(
            text:
                'Memory is paused. AUREL won’t write new memories from conversations. Existing memories are still visible and deletable below.',
            icon: Icons.pause_circle_outline_rounded,
          ),
        ],
        const SizedBox(height: 16),
        AurSearchField(
          hint: _segment == 0 ? 'Search memories' : 'Search voice notes',
          onChanged: (value) => setState(() => _query = value),
          padding: EdgeInsets.zero,
        ),
        if (_segment == 0 && app.memories.isNotEmpty) ...[
          const SizedBox(height: 12),
          SizedBox(
            height: 32,
            child: ListView(
              scrollDirection: Axis.horizontal,
              children: [
                AurPillButton(
                  label: 'All',
                  isActive: _category == null,
                  onTap: () => setState(() => _category = null),
                ),
                const SizedBox(width: 7),
                ...MemoryCategory.values.map((category) {
                  return Padding(
                    padding: const EdgeInsets.only(right: 7),
                    child: AurPillButton(
                      label: category.label,
                      isActive: _category == category,
                      onTap: () => setState(() {
                        _category = _category == category ? null : category;
                      }),
                    ),
                  );
                }),
              ],
            ),
          ),
        ],
        const SizedBox(height: 18),
        if (_segment == 0)
          ..._buildMemories(context, app, memories)
        else
          ..._buildNotes(context, app, notes),
      ],
    );
  }

  List<Widget> _buildMemories(BuildContext context, AppController app, List<MemoryItem> items) {
    final aur = context.aur;
    if (items.isEmpty) {
      return [
        AurEmptyState(
          icon: Icons.bookmark_border_rounded,
          title: app.memories.isEmpty ? 'Nothing saved yet' : 'No memories found',
          message: app.memories.isEmpty
              ? 'When something feels worth keeping, save it here — from a conversation, a note, or this screen.'
              : 'Try a different search or category.',
          actionLabel: app.settings.memoryEnabled ? 'Add a memory' : null,
          onAction: app.settings.memoryEnabled ? () => context.push('/memory/new') : null,
        ),
      ];
    }

    return [
      AurSectionLabel(
        label: _category == null ? 'Your memories' : _category!.label,
        trailing: AurTextAction(
          label: 'Clear all',
          color: aur.inkFaint,
          onTap: () async {
            final confirmed = await showAurConfirm(
              context: context,
              title: 'Clear every memory?',
              message:
                  'This removes all ${app.memories.length} memories from this device. Conversations and notes are unaffected.',
              confirmLabel: 'Clear all',
              danger: true,
            );
            if (confirmed && context.mounted) {
              app.clearMemories();
              showAurToast(context, 'All memories cleared', icon: Icons.check_rounded);
            }
          },
        ),
      ),
      ...items.map((item) {
        return Padding(
          padding: const EdgeInsets.only(bottom: 10),
          child: AurCard(
            onTap: () => context.push('/memory/edit/${item.id}'),
            padding: const EdgeInsets.fromLTRB(15, 13, 6, 14),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Container(
                  width: 34,
                  height: 34,
                  decoration: BoxDecoration(
                    color: aur.brass.withValues(alpha: 0.08),
                    borderRadius: BorderRadius.circular(10),
                    border: Border.all(color: aur.brass.withValues(alpha: 0.13)),
                  ),
                  child: Icon(categoryIcon(item.category), size: 16, color: aur.brass),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Text(
                            item.category.label.toUpperCase(),
                            style: AurType.label(context, size: 7.4, letterSpacing: 1.2, color: aur.brass),
                          ),
                          const SizedBox(width: 7),
                          Container(width: 2, height: 2, decoration: BoxDecoration(color: aur.inkFaint, shape: BoxShape.circle)),
                          const SizedBox(width: 7),
                          Text(
                            relativeDay(item.updatedAt).toUpperCase(),
                            style: AurType.label(context, size: 7.2, letterSpacing: 1.1, color: aur.inkFaint),
                          ),
                        ],
                      ),
                      const SizedBox(height: 6),
                      Text(
                        item.content,
                        style: AurType.sansStyle(context, size: 13, height: 1.5),
                        maxLines: 3,
                        overflow: TextOverflow.ellipsis,
                      ),
                      const SizedBox(height: 7),
                      Text(
                        item.source,
                        style: AurType.sansStyle(context, size: 9.5, color: aur.inkFaint),
                      ),
                    ],
                  ),
                ),
                IconButton(
                  onPressed: () => _showMemoryActions(context, item),
                  icon: Icon(Icons.more_horiz_rounded, size: 18, color: aur.inkFaint),
                  visualDensity: VisualDensity.compact,
                  tooltip: 'Memory options',
                ),
              ],
            ),
          ),
        );
      }),
    ];
  }

  List<Widget> _buildNotes(BuildContext context, AppController app, List<VoiceNote> items) {
    final aur = context.aur;
    if (items.isEmpty) {
      return [
        AurEmptyState(
          icon: Icons.mic_none_rounded,
          title: app.notes.isEmpty ? 'No voice notes yet' : 'No notes found',
          message: app.notes.isEmpty
              ? 'Hold a thought before it disappears. Record, review the transcript, then save it.'
              : 'Try a different search.',
          actionLabel: 'Record a voice note',
          onAction: () => context.push('/notes/record'),
        ),
      ];
    }

    return [
      AurSectionLabel(
        label: 'Voice notes',
        trailing: Text(
          'RAW AUDIO NOT KEPT',
          style: AurType.label(context, size: 7.1, letterSpacing: 1, color: aur.inkFaint),
        ),
      ),
      ...items.map((note) {
        final isPlaying = _playingNoteId == note.id;
        return Padding(
          padding: const EdgeInsets.only(bottom: 10),
          child: AurCard(
            onTap: () => context.push('/notes/${note.id}/edit'),
            padding: const EdgeInsets.fromLTRB(14, 14, 6, 14),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                GestureDetector(
                  onTap: () => _playNote(note.id),
                  child: Container(
                    width: 38,
                    height: 38,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      color: isPlaying
                          ? aur.brass.withValues(alpha: 0.17)
                          : aur.surfaceHigh.withValues(alpha: 0.7),
                      border: Border.all(
                        color: isPlaying ? aur.brass.withValues(alpha: 0.4) : aur.hairline,
                      ),
                    ),
                    child: Icon(
                      isPlaying ? Icons.pause_rounded : Icons.play_arrow_rounded,
                      size: 19,
                      color: isPlaying ? aur.brass : aur.inkMuted,
                    ),
                  ),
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
                              note.title,
                              style: AurType.serifText(context, size: 20, height: 1.1),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                            ),
                          ),
                          Text(
                            formatDuration(note.duration),
                            style: AurType.monoStyle(context, size: 9.5, color: aur.inkFaint),
                          ),
                        ],
                      ),
                      const SizedBox(height: 5),
                      Text(
                        note.transcript,
                        style: AurType.sansStyle(context, size: 11.5, color: aur.inkMuted, height: 1.45),
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                      ),
                      const SizedBox(height: 7),
                      Row(
                        children: [
                          Text(
                            relativeDay(note.createdAt).toUpperCase(),
                            style: AurType.label(context, size: 7.2, letterSpacing: 1, color: aur.inkFaint),
                          ),
                          const SizedBox(width: 8),
                          if (isPlaying)
                            SizedBox(
                              width: 16,
                              height: 10,
                              child: Row(
                                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                                children: List.generate(3, (i) {
                                  return Container(
                                    width: 2,
                                    height: 4.0 + (i == 1 ? 6 : 2),
                                    decoration: BoxDecoration(
                                      color: aur.brass,
                                      borderRadius: BorderRadius.circular(1),
                                    ),
                                  );
                                }),
                              ),
                            ),
                        ],
                      ),
                    ],
                  ),
                ),
                IconButton(
                  onPressed: () => _showNoteActions(context, note),
                  icon: Icon(Icons.more_horiz_rounded, size: 18, color: aur.inkFaint),
                  visualDensity: VisualDensity.compact,
                  tooltip: 'Note options',
                ),
              ],
            ),
          ),
        );
      }),
      const SizedBox(height: 4),
      Center(
        child: AurButton(
          label: 'Record another note',
          icon: Icons.mic_none_rounded,
          onTap: () => context.push('/notes/record'),
          style: AurButtonStyle.secondary,
          small: true,
        ),
      ),
    ];
  }
}

class _MemoryToggleCard extends StatelessWidget {
  const _MemoryToggleCard({required this.enabled, required this.onChanged});

  final bool enabled;
  final ValueChanged<bool> onChanged;

  @override
  Widget build(BuildContext context) {
    final aur = context.aur;
    return AurCard(
      padding: const EdgeInsets.fromLTRB(15, 12, 10, 12),
      color: enabled ? aur.brass.withValues(alpha: 0.055) : null,
      borderColor: enabled ? aur.brass.withValues(alpha: 0.18) : null,
      child: Row(
        children: [
          Icon(
            enabled ? Icons.auto_awesome_rounded : Icons.auto_awesome_outlined,
            size: 17,
            color: enabled ? aur.brass : aur.inkFaint,
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  enabled ? 'Memory is on' : 'Memory is paused',
                  style: AurType.sansStyle(context, size: 12.5, weight: FontWeight.w600),
                ),
                const SizedBox(height: 2),
                Text(
                  enabled
                      ? 'AUREL can suggest memories, but only saves after you approve.'
                      : 'Nothing new will be saved from conversations.',
                  style: AurType.sansStyle(context, size: 10, color: aur.inkMuted, height: 1.4),
                ),
              ],
            ),
          ),
          Switch(value: enabled, onChanged: onChanged),
        ],
      ),
    );
  }
}
