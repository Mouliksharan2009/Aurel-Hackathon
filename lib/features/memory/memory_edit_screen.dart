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

class MemoryEditScreen extends StatefulWidget {
  const MemoryEditScreen({super.key});

  @override
  State<MemoryEditScreen> createState() => _MemoryEditScreenState();
}

class _MemoryEditScreenState extends State<MemoryEditScreen> {
  final _controller = TextEditingController();
  MemoryCategory _category = MemoryCategory.idea;
  bool _initialized = false;
  MemoryItem? _existing;
  bool _saving = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_initialized) return;
    _initialized = true;
    final id = GoRouterState.of(context).pathParameters['id'];
    if (id != null) {
      _existing = context.read<AppController>().memoryById(id);
      if (_existing != null) {
        _controller.text = _existing!.content;
        _category = _existing!.category;
      }
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    final content = _controller.text.trim();
    if (content.isEmpty) {
      showAurToast(context, 'Write something to remember first', icon: Icons.edit_outlined);
      return;
    }
    if (content.length > 600) {
      showAurToast(context, 'Keep a memory under 600 characters for now', icon: Icons.info_outline_rounded);
      return;
    }
    setState(() => _saving = true);
    final app = context.read<AppController>();
    if (_existing == null) {
      app.addMemory(content: content, category: _category);
    } else {
      app.updateMemory(_existing!.id, content: content, category: _category);
    }
    if (!mounted) return;
    showAurToast(
      context,
      _existing == null ? 'Memory saved' : 'Memory updated',
      icon: Icons.check_rounded,
    );
    popOrGo(context, fallback: '/memory');
  }

  Future<void> _delete() async {
    final confirmed = await showAurConfirm(
      context: context,
      title: 'Delete this memory?',
      message: 'This removes it from AUREL’s memory immediately. This can’t be undone.',
      confirmLabel: 'Delete',
      danger: true,
    );
    if (!confirmed || !mounted || _existing == null) return;
    context.read<AppController>().deleteMemory(_existing!.id);
    popOrGo(context, fallback: '/memory');
    showAurToast(context, 'Memory deleted', icon: Icons.check_rounded);
  }

  @override
  Widget build(BuildContext context) {
    final aur = context.aur;
    final app = context.watch<AppController>();
    final isNew = _existing == null;

    if (!isNew && app.memoryById(_existing!.id) == null) {
      return AurelScaffold(
        child: Column(
          children: [
            const AurTopBar(showBack: true),
            const Expanded(
              child: AurEmptyState(
                icon: Icons.search_off_rounded,
                title: 'Memory not found',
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
            title: isNew ? 'New memory' : 'Edit memory',
            padding: const EdgeInsets.fromLTRB(20, 6, 20, 6),
            actions: [
              if (!isNew)
                GlassIconButton(
                  icon: Icons.delete_outline_rounded,
                  tooltip: 'Delete memory',
                  color: aur.danger,
                  onTap: _delete,
                ),
            ],
          ),
          Expanded(
            child: ListView(
              padding: const EdgeInsets.fromLTRB(20, 22, 20, 32),
              physics: const BouncingScrollPhysics(),
              children: [
                Text(
                  isNew ? 'A THOUGHT,\nKEPT.' : 'KEEP IT\nACCURATE.',
                  style: AurType.display(context, size: 42, height: 0.95),
                ),
                const SizedBox(height: 14),
                Text(
                  isNew
                      ? 'Write it the way you’d want AUREL to remember it. Only you can approve a new memory.'
                      : 'Edit the exact wording. AUREL uses this memory only when it’s relevant to the conversation.',
                  style: AurType.sansStyle(context, size: 12.5, color: aur.inkMuted, height: 1.55),
                ),
                const SizedBox(height: 24),
                Text('MEMORY', style: AurType.label(context)),
                const SizedBox(height: 8),
                TextField(
                  controller: _controller,
                  minLines: 5,
                  maxLines: 10,
                  maxLength: 600,
                  autofocus: isNew,
                  style: AurType.serifText(context, size: 22, height: 1.35),
                  decoration: const InputDecoration(
                    hintText: 'What should AUREL remember?',
                    counterStyle: TextStyle(fontFamily: 'PlexMono', fontSize: 9),
                    contentPadding: EdgeInsets.all(17),
                  ),
                ),
                const SizedBox(height: 22),
                Text('CATEGORY', style: AurType.label(context)),
                const SizedBox(height: 10),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: MemoryCategory.values.map((category) {
                    final selected = category == _category;
                    return Material(
                      color: selected ? aur.ink : Colors.transparent,
                      shape: StadiumBorder(
                        side: BorderSide(color: selected ? Colors.transparent : aur.hairline),
                      ),
                      clipBehavior: Clip.antiAlias,
                      child: InkWell(
                        onTap: () => setState(() => _category = category),
                        child: Padding(
                          padding: const EdgeInsets.symmetric(horizontal: 13, vertical: 9),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Icon(
                                categoryIcon(category),
                                size: 13,
                                color: selected ? aur.bg : aur.inkMuted,
                              ),
                              const SizedBox(width: 6),
                              Text(
                                category.label,
                                style: AurType.sansStyle(
                                  context,
                                  size: 11.5,
                                  weight: selected ? FontWeight.w600 : FontWeight.w400,
                                  color: selected ? aur.bg : aur.inkMuted,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    );
                  }).toList(),
                ),
                const SizedBox(height: 24),
                if (!isNew) ...[
                  Text('DETAILS', style: AurType.label(context)),
                  const SizedBox(height: 10),
                  AurCard(
                    padding: const EdgeInsets.all(15),
                    child: Column(
                      children: [
                        _DetailRow(label: 'Source', value: _existing!.source),
                        const SizedBox(height: 10),
                        _DetailRow(
                          label: 'Created',
                          value:
                              '${relativeDay(_existing!.createdAt)} · ${clockLabel(_existing!.createdAt)}',
                        ),
                        const SizedBox(height: 10),
                        _DetailRow(label: 'Last edited', value: relativeDay(_existing!.updatedAt)),
                      ],
                    ),
                  ),
                  const SizedBox(height: 20),
                ],
                const AurInfoNote(
                  text:
                      'AUREL never creates memories silently. If memory is paused, it will not save anything new from a conversation.',
                  icon: Icons.verified_user_outlined,
                ),
                const SizedBox(height: 22),
                AurButton(
                  label: _saving ? 'Saving…' : (isNew ? 'Save memory' : 'Save changes'),
                  icon: Icons.check_rounded,
                  loading: _saving,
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

class _DetailRow extends StatelessWidget {
  const _DetailRow({required this.label, required this.value});
  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(label, style: AurType.sansStyle(context, size: 11, color: context.aur.inkFaint)),
        const Spacer(),
        Flexible(
          child: Text(
            value,
            textAlign: TextAlign.right,
            style: AurType.sansStyle(context, size: 11, color: context.aur.inkMuted),
          ),
        ),
      ],
    );
  }
}
