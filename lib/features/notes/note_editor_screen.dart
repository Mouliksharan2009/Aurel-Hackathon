import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';

import '../../app/theme/aur_colors.dart';
import '../../app/theme/aur_type.dart';
import '../../core/app_controller.dart';
import '../../core/models.dart';
import '../../core/navigation.dart';
import '../../shared/widgets/aur_background.dart';
import '../../shared/widgets/aur_buttons.dart';
import '../../shared/widgets/aur_common.dart';

class NoteEditorScreen extends StatefulWidget {
  const NoteEditorScreen({super.key});

  @override
  State<NoteEditorScreen> createState() => _NoteEditorScreenState();
}

class _NoteEditorScreenState extends State<NoteEditorScreen> {
  final _titleController = TextEditingController();
  final _transcriptController = TextEditingController();
  bool _initialized = false;
  VoiceNote? _note;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_initialized) return;
    _initialized = true;
    final id = GoRouterState.of(context).pathParameters['id'];
    if (id != null) {
      _note = context.read<AppController>().noteById(id);
      if (_note != null) {
        _titleController.text = _note!.title;
        _transcriptController.text = _note!.transcript;
      }
    }
  }

  @override
  void dispose() {
    _titleController.dispose();
    _transcriptController.dispose();
    super.dispose();
  }

  void _save() {
    if (_note == null) return;
    context.read<AppController>().updateNote(
          _note!.id,
          title: _titleController.text,
          transcript: _transcriptController.text,
        );
    showAurToast(context, 'Note updated', icon: Icons.check_rounded);
    popOrGo(context, fallback: '/memory');
  }

  Future<void> _delete() async {
    if (_note == null) return;
    final confirmed = await showAurConfirm(
      context: context,
      title: 'Delete this note?',
      message: 'The transcript will be removed from this device. Raw audio was already discarded.',
      confirmLabel: 'Delete',
      danger: true,
    );
    if (!confirmed || !mounted) return;
    context.read<AppController>().deleteNote(_note!.id);
    popOrGo(context, fallback: '/memory');
    showAurToast(context, 'Note deleted', icon: Icons.check_rounded);
  }

  @override
  Widget build(BuildContext context) {
    final aur = context.aur;
    final app = context.watch<AppController>();
    final exists = _note != null && app.noteById(_note!.id) != null;

    if (!exists) {
      return AurelScaffold(
        child: Column(
          children: [
            const AurTopBar(showBack: true),
            const Expanded(
              child: AurEmptyState(
                icon: Icons.mic_off_rounded,
                title: 'Note not found',
                message: 'It may have already been deleted.',
              ),
            ),
          ],
        ),
      );
    }

    return AurelScaffold(
      child: Column(
        children: [
          AurTopBar(
            showBack: true,
            title: 'Voice note',
            padding: const EdgeInsets.fromLTRB(20, 6, 20, 6),
            actions: [
              GlassIconButton(
                icon: Icons.delete_outline_rounded,
                tooltip: 'Delete note',
                color: aur.danger,
                onTap: _delete,
              ),
            ],
          ),
          Expanded(
            child: ListView(
              padding: const EdgeInsets.fromLTRB(20, 22, 20, 28),
              physics: const BouncingScrollPhysics(),
              children: [
                Row(
                  children: [
                    AurChip(
                      label: formatDuration(_note!.duration),
                      icon: Icons.graphic_eq_rounded,
                      compact: true,
                    ),
                    const SizedBox(width: 8),
                    AurChip(
                      label: relativeDay(_note!.createdAt),
                      color: aur.inkMuted,
                      compact: true,
                    ),
                  ],
                ),
                const SizedBox(height: 18),
                TextField(
                  controller: _titleController,
                  style: AurType.display(context, size: 36, height: 1.05),
                  decoration: const InputDecoration(
                    hintText: 'Untitled note',
                    border: InputBorder.none,
                    enabledBorder: InputBorder.none,
                    focusedBorder: InputBorder.none,
                    filled: false,
                    contentPadding: EdgeInsets.zero,
                  ),
                ),
                const SizedBox(height: 12),
                Text(
                  'EDITABLE TRANSCRIPT',
                  style: AurType.label(context, letterSpacing: 1.5),
                ),
                const SizedBox(height: 10),
                TextField(
                  controller: _transcriptController,
                  minLines: 10,
                  maxLines: 24,
                  style: AurType.serifText(context, size: 20, height: 1.5),
                  decoration: const InputDecoration(
                    hintText: 'Your transcript',
                    contentPadding: EdgeInsets.all(17),
                  ),
                ),
                const SizedBox(height: 18),
                const AurInfoNote(
                  text:
                      'This note is a transcript, not a recording. Raw audio was discarded after transcription and is not stored on this device.',
                  icon: Icons.lock_outline_rounded,
                ),
                const SizedBox(height: 20),
                AurButton(
                  label: 'Save changes',
                  icon: Icons.check_rounded,
                  onTap: _save,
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
