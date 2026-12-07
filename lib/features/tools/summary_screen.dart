import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';

import '../../app/theme/aur_colors.dart';
import '../../app/theme/aur_type.dart';
import '../../core/app_controller.dart';
import '../../core/aurel_api_client.dart';
import '../../core/mock_ai_service.dart';
import '../../core/tts_service.dart';
import '../../shared/widgets/aur_background.dart';
import '../../shared/widgets/aur_buttons.dart';
import '../../shared/widgets/aur_common.dart';

class SummaryScreen extends StatefulWidget {
  const SummaryScreen({super.key});

  @override
  State<SummaryScreen> createState() => _SummaryScreenState();
}

class _SummaryScreenState extends State<SummaryScreen> {
  static const _sample =
      'AUREL is an audio-first companion designed for the Bluetooth earbuds people already own. '
      'The product should make it possible to ask a question, hear a short answer, interrupt the assistant, and continue a conversation without looking at a screen. '
      'Voice notes let someone capture a thought and edit the transcript before saving. '
      'Memory is opt-in and every memory is reviewable, editable and deletable. '
      'The prototype should use ordinary TWS earbuds rather than waiting for custom hardware. '
      'Usage needs to be metered on the server so that the business can understand the real cost per voice minute. '
      'The team should test on at least two TWS models and should not promise universal ANC, gesture or firmware control.';

  final _input = TextEditingController(text: _sample);
  final _scrollController = ScrollController();
  final _tts = TtsService();
  late final AppController _app;
  AurelApiClient? _api;
  StreamSubscription<void>? _ttsComplete;
  SummaryLength _length = SummaryLength.standard;
  SummaryResult? _result;
  String? _error;
  bool _generating = false;
  bool _readAloud = false;

  @override
  void initState() {
    super.initState();
    _app = context.read<AppController>();
    _ttsComplete = _tts.onPlayerComplete.listen((_) {
      if (mounted && _readAloud) setState(() => _readAloud = false);
    });
  }

  @override
  void dispose() {
    _input.dispose();
    _scrollController.dispose();
    _ttsComplete?.cancel();
    unawaited(_tts.dispose());
    super.dispose();
  }

  Future<AurelApiClient> _client() async {
    final api = _api ?? await _app.apiForRequest();
    _api = api;
    return api;
  }

  Future<void> _generate() async {
    if (_input.text.trim().isEmpty || _generating) {
      if (_input.text.trim().isEmpty) {
        showAurToast(context, 'Add some text to summarise', icon: Icons.edit_outlined);
      }
      return;
    }
    FocusScope.of(context).unfocus();
    setState(() {
      _generating = true;
      _result = null;
      _error = null;
    });
    try {
      final api = await _client();
      final reply = await api.summarize(
        text: _input.text.trim(),
        length: _length.name,
      );
      if (reply.usage != null) _app.applyAurelUsage(reply.usage!);
      if (!mounted) return;
      setState(() {
        _result = SummaryResult(
          summary: reply.summary,
          keyPoints: reply.keyPoints,
          actionItems: reply.actionItems,
        );
        _generating = false;
      });
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (_scrollController.hasClients) {
          _scrollController.animateTo(
            _scrollController.position.maxScrollExtent,
            duration: const Duration(milliseconds: 420),
            curve: Curves.easeOutCubic,
          );
        }
      });
    } on AurelApiException catch (error) {
      if (!mounted) return;
      setState(() {
        _generating = false;
        _error = error.message;
      });
      if (error.code == 'quota_exceeded') {
        final go = await showAurConfirm(
          context: context,
          title: 'Text allowance reached',
          message: error.message,
          confirmLabel: 'View plans',
        );
        if (go && mounted) context.push('/subscription');
      }
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _generating = false;
        _error = error is AurelApiException
            ? error.message
            : 'Could not reach the AUREL backend. Check the backend URL and try again.';
      });
    }
  }

  void _saveToNotes() {
    final result = _result;
    if (result == null) return;
    final transcript = StringBuffer(result.summary);
    if (result.keyPoints.isNotEmpty) {
      transcript.writeln('\n\nKey points');
      for (final point in result.keyPoints) {
        transcript.writeln('• $point');
      }
    }
    context.read<AppController>().addNote(
          title: 'Summary · ${_length.label}',
          transcript: transcript.toString(),
          duration: Duration.zero,
        );
    showAurToast(context, 'Summary saved to voice notes', icon: Icons.check_rounded);
  }

  Future<void> _toggleReadAloud() async {
    if (_readAloud) {
      await _tts.stop();
      if (mounted) setState(() => _readAloud = false);
      return;
    }
    final result = _result;
    if (result == null) return;
    try {
      final api = await _client();
      setState(() => _readAloud = true);
      await _tts.speak(
        api: api,
        app: _app,
        text: result.summary,
        language: 'en-IN',
      );
    } catch (error) {
      if (!mounted) return;
      setState(() => _readAloud = false);
      showAurToast(
        context,
        error is AurelApiException ? error.message : 'Could not play the summary',
        icon: Icons.error_outline_rounded,
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final aur = context.aur;
    return AurelScaffold(
      child: Column(
        children: [
          AurTopBar(
            showBack: true,
            title: 'Summaries',
            padding: const EdgeInsets.fromLTRB(20, 6, 20, 6),
            actions: const [AurChip(label: 'LIVE · SARVAM', compact: true)],
          ),
          Expanded(
            child: ListView(
              controller: _scrollController,
              padding: const EdgeInsets.fromLTRB(20, 18, 20, 28),
              physics: const BouncingScrollPhysics(),
              children: [
                Text('LESS READING, MORE LISTENING', style: AurType.label(context, letterSpacing: 1.8)),
                const SizedBox(height: 13),
                Text(
                  'Make it\nshorter.',
                  style: AurType.display(context, size: 43, height: 0.95),
                ),
                const SizedBox(height: 14),
                Text(
                  'Paste something worth keeping. AUREL extracts the signal, keeps the source intact, and clearly marks the result as AI-generated.',
                  style: AurType.sansStyle(context, size: 12, color: aur.inkMuted, height: 1.55),
                ),
                const SizedBox(height: 22),
                Row(
                  children: [
                    Text('SOURCE TEXT', style: AurType.label(context)),
                    const Spacer(),
                    AurTextAction(
                      label: 'Use sample',
                      icon: Icons.auto_fix_high_rounded,
                      onTap: () => setState(() {
                        _input.text = _sample;
                        _result = null;
                      }),
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                TextField(
                  controller: _input,
                  minLines: 7,
                  maxLines: 14,
                  style: AurType.sansStyle(context, size: 13, height: 1.55),
                  decoration: const InputDecoration(
                    hintText: 'Paste an article, transcript or your own notes…',
                    contentPadding: EdgeInsets.all(16),
                  ),
                ),
                const SizedBox(height: 16),
                Text('LENGTH', style: AurType.label(context)),
                const SizedBox(height: 8),
                AurSegmentedControl<SummaryLength>(
                  values: SummaryLength.values,
                  selected: _length,
                  labelBuilder: (value) => value.label,
                  onChanged: (value) => setState(() {
                    _length = value;
                    _result = null;
                  }),
                ),
                const SizedBox(height: 16),
                AurButton(
                  label: 'Generate summary',
                  icon: Icons.auto_awesome_rounded,
                  loading: _generating,
                  onTap: () => unawaited(_generate()),
                  expand: true,
                ),
                if (_error != null) ...[
                  const SizedBox(height: 16),
                  AurInfoNote(
                    text: _error!,
                    icon: Icons.error_outline_rounded,
                    color: aur.danger,
                  ),
                ],
                if (_result != null) ...[
                  const SizedBox(height: 24),
                  _SummaryResultCard(
                    result: _result!,
                    length: _length,
                    reading: _readAloud,
                    onPlay: () => unawaited(_toggleReadAloud()),
                    onCopy: () async {
                      await Clipboard.setData(ClipboardData(text: _result!.summary));
                      if (!context.mounted) return;
                      showAurToast(context, 'Summary copied', icon: Icons.check_rounded);
                    },
                    onSave: _saveToNotes,
                  ),
                ],
                const SizedBox(height: 22),
                AurCard(
                  padding: const EdgeInsets.all(15),
                  child: Row(
                    children: [
                      Icon(Icons.attach_file_rounded, size: 18, color: aur.inkFaint),
                      const SizedBox(width: 11),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              'Audio & file summaries',
                              style: AurType.sansStyle(context, size: 12, weight: FontWeight.w500),
                            ),
                            const SizedBox(height: 2),
                            Text(
                              'Uploaded audio and user-authorised sources arrive in Phase 2. AUREL does not claim access to other apps’ audio.',
                              style: AurType.sansStyle(context, size: 9.5, color: aur.inkMuted, height: 1.45),
                            ),
                          ],
                        ),
                      ),
                      AurChip(label: 'PHASE 2', compact: true, color: aur.inkMuted),
                    ],
                  ),
                ),
                const SizedBox(height: 16),
                const AurInfoNote(
                  text:
                      'Summaries are generated by the AUREL backend with DeepSeek through Sarvam and marked AI-generated. The source stays only on this device; the provider receives the text needed to produce the summary. Requests are metered server-side.',
                  icon: Icons.verified_outlined,
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _SummaryResultCard extends StatelessWidget {
  const _SummaryResultCard({
    required this.result,
    required this.length,
    required this.reading,
    required this.onPlay,
    required this.onCopy,
    required this.onSave,
  });

  final SummaryResult result;
  final SummaryLength length;
  final bool reading;
  final VoidCallback onPlay;
  final VoidCallback onCopy;
  final VoidCallback onSave;

  @override
  Widget build(BuildContext context) {
    final aur = context.aur;
    return AurCard(
      padding: const EdgeInsets.fromLTRB(17, 15, 17, 15),
      color: aur.brass.withValues(alpha: 0.045),
      borderColor: aur.brass.withValues(alpha: 0.2),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(Icons.auto_awesome_rounded, size: 14, color: aur.brass),
              const SizedBox(width: 6),
              Text('AI-GENERATED SUMMARY', style: AurType.label(context, size: 7.2, color: aur.brass)),
              const Spacer(),
              Text(length.caption, style: AurType.monoStyle(context, size: 8.5, color: aur.inkFaint)),
            ],
          ),
          const SizedBox(height: 14),
          Text(
            result.summary,
            style: AurType.serifText(context, size: 21, height: 1.38),
          ),
          if (result.keyPoints.isNotEmpty) ...[
            const SizedBox(height: 16),
            Divider(color: aur.brass.withValues(alpha: 0.13), height: 1),
            const SizedBox(height: 13),
            Text('KEY POINTS', style: AurType.label(context, size: 7)),
            const SizedBox(height: 8),
            ...result.keyPoints.map((point) {
              return Padding(
                padding: const EdgeInsets.only(bottom: 7),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Padding(
                      padding: const EdgeInsets.only(top: 6),
                      child: Container(
                        width: 3,
                        height: 3,
                        decoration: BoxDecoration(color: aur.brass, shape: BoxShape.circle),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        point,
                        style: AurType.sansStyle(context, size: 10.5, color: aur.inkMuted, height: 1.45),
                      ),
                    ),
                  ],
                ),
              );
            }),
          ],
          if (result.actionItems.isNotEmpty) ...[
            const SizedBox(height: 6),
            Text('POSSIBLE ACTIONS', style: AurType.label(context, size: 7)),
            const SizedBox(height: 8),
            ...result.actionItems.map((item) {
              return Padding(
                padding: const EdgeInsets.only(bottom: 6),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Icon(Icons.check_box_outline_blank_rounded, size: 12, color: aur.brass),
                    const SizedBox(width: 7),
                    Expanded(
                      child: Text(
                        item,
                        style: AurType.sansStyle(context, size: 10.5, color: aur.inkMuted, height: 1.45),
                      ),
                    ),
                  ],
                ),
              );
            }),
          ],
          const SizedBox(height: 14),
          Row(
            children: [
              GestureDetector(
                onTap: onPlay,
                child: Container(
                  width: 32,
                  height: 32,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: aur.brass.withValues(alpha: 0.12),
                    border: Border.all(color: aur.brass.withValues(alpha: 0.2)),
                  ),
                  child: Icon(
                    reading ? Icons.stop_rounded : Icons.play_arrow_rounded,
                    size: 17,
                    color: aur.brass,
                  ),
                ),
              ),
              const SizedBox(width: 8),
              Text(
                reading ? 'Reading…' : 'Read aloud',
                style: AurType.sansStyle(context, size: 10.5, color: aur.brassText),
              ),
              const Spacer(),
              AurTextAction(label: 'Copy', icon: Icons.copy_rounded, onTap: onCopy),
              const SizedBox(width: 12),
              AurTextAction(label: 'Save', icon: Icons.bookmark_add_outlined, onTap: onSave),
            ],
          ),
        ],
      ),
    );
  }
}
