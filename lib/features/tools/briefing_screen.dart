import 'dart:async';

import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';

import '../../app/theme/aur_colors.dart';
import '../../app/theme/aur_type.dart';
import '../../core/app_controller.dart';
import '../../core/aurel_api_client.dart';
import '../../core/tts_service.dart';
import '../../shared/widgets/aur_background.dart';
import '../../shared/widgets/aur_buttons.dart';
import '../../shared/widgets/aur_common.dart';
import '../../shared/widgets/aur_waveform.dart';

class BriefingScreen extends StatefulWidget {
  const BriefingScreen({super.key});

  @override
  State<BriefingScreen> createState() => _BriefingScreenState();
}

class _BriefingScreenState extends State<BriefingScreen> {
  final _tts = TtsService();
  late final AppController _app;
  AurelApiClient? _api;
  StreamSubscription<Duration>? _positionSub;
  StreamSubscription<Duration>? _durationSub;
  StreamSubscription<void>? _completeSub;

  bool _reminders = true;
  bool _notes = true;
  bool _weather = false;
  int _lengthSeconds = 120;
  bool _generating = false;
  bool _playing = false;
  String? _script;
  String? _error;
  TtsReply? _audio;
  Duration _position = Duration.zero;
  Duration _duration = Duration.zero;

  @override
  void initState() {
    super.initState();
    _app = context.read<AppController>();
    _positionSub = _tts.onPositionChanged.listen((value) {
      if (mounted) setState(() => _position = value);
    });
    _durationSub = _tts.onDurationChanged.listen((value) {
      if (mounted) setState(() => _duration = value);
    });
    _completeSub = _tts.onPlayerComplete.listen((_) {
      if (mounted) {
        setState(() {
          _playing = false;
          _position = Duration.zero;
        });
      }
    });
  }

  @override
  void dispose() {
    _positionSub?.cancel();
    _durationSub?.cancel();
    _completeSub?.cancel();
    unawaited(_tts.dispose());
    super.dispose();
  }

  Future<AurelApiClient> _client() async {
    final api = _api ?? await _app.apiForRequest();
    _api = api;
    return api;
  }

  Future<void> _generate() async {
    if (_generating) return;
    setState(() {
      _generating = true;
      _error = null;
    });
    try {
      final api = await _client();
      final reply = await api.briefing(
        reminders: [
          for (final reminder in _app.reminders)
            {
              'title': reminder.title,
              'done': reminder.done,
              'due_at': reminder.dueAt?.toIso8601String(),
            },
        ],
        notes: [
          for (final note in _app.notes)
            {'title': note.title, 'transcript': note.transcript},
        ],
        lengthSeconds: _lengthSeconds,
        includeReminders: _reminders,
        includeNotes: _notes,
        includeWeather: _weather,
      );
      if (reply.usage != null) _app.applyAurelUsage(reply.usage!);
      if (!mounted) return;
      await _tts.stop();
      if (!mounted) return;
      setState(() {
        _script = reply.script;
        _generating = false;
        _audio = null;
        _position = Duration.zero;
        _duration = Duration.zero;
        _playing = false;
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

  Future<void> _togglePlayback() async {
    if (_playing) {
      await _tts.stop();
      if (mounted) setState(() => _playing = false);
      return;
    }
    final script = _script;
    if (script == null) return;
    try {
      var audio = _audio;
      if (audio == null) {
        final api = await _client();
        audio = await api.tts(text: script, language: 'en-IN');
        if (audio.usage != null) _app.applyAurelUsage(audio.usage!);
        _audio = audio;
      }
      if (!mounted) return;
      setState(() {
        _playing = true;
        _position = Duration.zero;
      });
      await _tts.playBytes(audio.audio, audio.mimeType);
    } catch (error) {
      if (!mounted) return;
      setState(() => _playing = false);
      showAurToast(
        context,
        error is AurelApiException ? error.message : 'Could not play the briefing',
        icon: Icons.error_outline_rounded,
      );
    }
  }

  Future<void> _skipPlayback() async {
    await _tts.stop();
    if (!mounted) return;
    setState(() {
      _playing = false;
      _position = Duration.zero;
    });
  }

  void _save() {
    if (_script == null) return;
    context.read<AppController>().addNote(
          title: 'Daily briefing preview',
          transcript: _script!,
          duration: Duration(seconds: _lengthSeconds),
        );
    showAurToast(context, 'Briefing saved to voice notes', icon: Icons.check_rounded);
  }

  @override
  Widget build(BuildContext context) {
    final aur = context.aur;
    return AurelScaffold(
      child: Column(
        children: [
          AurTopBar(
            showBack: true,
            title: 'Daily briefing',
            padding: const EdgeInsets.fromLTRB(20, 6, 20, 6),
            actions: const [AurChip(label: 'LIVE · SARVAM', compact: true, color: Color(0xFFD9B873))],
          ),
          Expanded(
            child: ListView(
              padding: const EdgeInsets.fromLTRB(20, 18, 20, 28),
              physics: const BouncingScrollPhysics(),
              children: [
                Text('A SMALLER MORNING', style: AurType.label(context, letterSpacing: 1.8)),
                const SizedBox(height: 13),
                Text(
                  'Start with\nwhat matters.',
                  style: AurType.display(context, size: 43, height: 0.95),
                ),
                const SizedBox(height: 14),
                Text(
                  'A short, spoken briefing built only from sources you choose. Your selected reminders and notes are sent to the AUREL backend to write the script; weather and news are not connected.',
                  style: AurType.sansStyle(context, size: 12, color: aur.inkMuted, height: 1.55),
                ),
                const SizedBox(height: 22),
                AurSectionLabel(
                  label: 'Sources',
                  trailing: Text('YOU CHOOSE EACH ONE', style: AurType.label(context, size: 6.8, color: aur.inkFaint)),
                ),
                AurCard(
                  padding: EdgeInsets.zero,
                  child: Column(
                    children: [
                      _SourceRow(
                        icon: Icons.notifications_none_rounded,
                        title: 'Reminders',
                        caption: 'Open items from your local list',
                        value: _reminders,
                        onChanged: (value) => setState(() {
                          _reminders = value;
                          _script = null;
                        }),
                      ),
                      _SourceRow(
                        icon: Icons.mic_none_rounded,
                        title: 'Voice notes',
                        caption: 'The first line of your recent notes',
                        value: _notes,
                        onChanged: (value) => setState(() {
                          _notes = value;
                          _script = null;
                        }),
                      ),
                      _SourceRow(
                        icon: Icons.wb_sunny_outlined,
                        title: 'Weather',
                        caption: 'Needs a permitted weather source',
                        value: _weather,
                        onChanged: (value) => setState(() {
                          _weather = value;
                          _script = null;
                        }),
                        last: false,
                      ),
                      const _SourceRow(
                        icon: Icons.calendar_today_outlined,
                        title: 'Calendar',
                        caption: 'Connect in Phase 2',
                        value: false,
                        disabled: true,
                      ),
                      const _SourceRow(
                        icon: Icons.newspaper_rounded,
                        title: 'News',
                        caption: 'Choose publishers in Phase 2',
                        value: false,
                        disabled: true,
                        last: true,
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 22),
                Text('LENGTH', style: AurType.label(context)),
                const SizedBox(height: 8),
                AurSegmentedControl<int>(
                  values: const [90, 120, 180],
                  selected: _lengthSeconds,
                  labelBuilder: (value) => value < 120 ? '90 sec' : '$value sec',
                  onChanged: (value) => setState(() => _lengthSeconds = value),
                ),
                const SizedBox(height: 16),
                AurButton(
                  label: _script == null ? 'Generate briefing' : 'Regenerate briefing',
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
                if (_script != null) ...[
                  const SizedBox(height: 22),
                  _BriefingPlayerCard(
                    script: _script!,
                    progress: _duration.inMilliseconds == 0
                        ? 0
                        : (_position.inMilliseconds / _duration.inMilliseconds)
                            .clamp(0.0, 1.0),
                    playing: _playing,
                    lengthSeconds: _duration.inSeconds > 0
                        ? _duration.inSeconds
                        : _lengthSeconds,
                    onPlay: () => unawaited(_togglePlayback()),
                    onSkip: () => unawaited(_skipPlayback()),
                    onSave: _save,
                  ),
                ],
                const SizedBox(height: 22),
                AurCard(
                  padding: const EdgeInsets.all(15),
                  child: Row(
                    children: [
                      Icon(Icons.schedule_rounded, size: 18, color: aur.inkFaint),
                      const SizedBox(width: 11),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              'Schedule a daily briefing',
                              style: AurType.sansStyle(context, size: 12, weight: FontWeight.w500),
                            ),
                            const SizedBox(height: 2),
                            Text(
                              'Time selection, notifications and source refresh arrive in Phase 2.',
                              style: AurType.sansStyle(context, size: 9.5, color: aur.inkMuted, height: 1.45),
                            ),
                          ],
                        ),
                      ),
                      AurChip(label: 'SOON', compact: true, color: aur.inkMuted),
                    ],
                  ),
                ),
                const SizedBox(height: 18),
                const AurInfoNote(
                  text:
                      'AUREL will not connect a calendar, weather service or publisher without your explicit consent. The briefing is generated from the sources you select and marked AI-generated. Weather is not invented. Requests are metered server-side.',
                  icon: Icons.verified_outlined,
                  color: Color(0xFF83C9A2),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _SourceRow extends StatelessWidget {
  const _SourceRow({
    required this.icon,
    required this.title,
    required this.caption,
    required this.value,
    this.onChanged,
    this.disabled = false,
    this.last = false,
  });

  final IconData icon;
  final String title;
  final String caption;
  final bool value;
  final ValueChanged<bool>? onChanged;
  final bool disabled;
  final bool last;

  @override
  Widget build(BuildContext context) {
    final aur = context.aur;
    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(15, 11, 10, 11),
          child: Row(
            children: [
              Icon(icon, size: 18, color: disabled ? aur.inkFaint : aur.inkMuted),
              const SizedBox(width: 11),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      title,
                      style: AurType.sansStyle(
                        context,
                        size: 12.5,
                        weight: FontWeight.w500,
                        color: disabled ? aur.inkFaint : aur.ink,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      caption,
                      style: AurType.sansStyle(context, size: 9.5, color: aur.inkFaint),
                    ),
                  ],
                ),
              ),
              Switch(
                value: value,
                onChanged: disabled ? null : onChanged,
              ),
            ],
          ),
        ),
        if (!last)
          Padding(
            padding: const EdgeInsets.only(left: 44),
            child: Divider(color: aur.hairline.withValues(alpha: 0.55), height: 1),
          ),
      ],
    );
  }
}

class _BriefingPlayerCard extends StatelessWidget {
  const _BriefingPlayerCard({
    required this.script,
    required this.progress,
    required this.playing,
    required this.lengthSeconds,
    required this.onPlay,
    required this.onSkip,
    required this.onSave,
  });

  final String script;
  final double progress;
  final bool playing;
  final int lengthSeconds;
  final VoidCallback onPlay;
  final VoidCallback onSkip;
  final VoidCallback onSave;

  String _timeLabel(double progress) {
    final total = (lengthSeconds * progress).round();
    final minutes = total ~/ 60;
    final seconds = total % 60;
    return '$minutes:${seconds.toString().padLeft(2, '0')}';
  }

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
              const AurChip(label: 'PREVIEW SCRIPT', compact: true),
              const Spacer(),
              Text(
                'AI-GENERATED',
                style: AurType.label(context, size: 6.8, letterSpacing: 1.1, color: aur.brass),
              ),
            ],
          ),
          const SizedBox(height: 13),
          Text(
            script,
            style: AurType.serifText(context, size: 20, height: 1.38),
          ),
          const SizedBox(height: 16),
          Row(
            children: [
              GestureDetector(
                onTap: onPlay,
                child: Container(
                  width: 42,
                  height: 42,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: aur.brass,
                    boxShadow: [
                      BoxShadow(color: aur.brass.withValues(alpha: 0.22), blurRadius: 18),
                    ],
                  ),
                  child: Icon(
                    playing ? Icons.pause_rounded : Icons.play_arrow_rounded,
                    size: 22,
                    color: const Color(0xFF171208),
                  ),
                ),
              ),
              const SizedBox(width: 12),
              SizedBox(
                width: 56,
                height: 22,
                child: AurWaveform(
                  height: 22,
                  barCount: 13,
                  barWidth: 2,
                  gap: 2.3,
                  color: aur.brass,
                  animate: playing,
                  minHeightFactor: 0.18,
                ),
              ),
              const Spacer(),
              Text(
                '${_timeLabel(progress)} / ${lengthSeconds ~/ 60}:${(lengthSeconds % 60).toString().padLeft(2, '0')}',
                style: AurType.monoStyle(context, size: 9, color: aur.inkFaint),
              ),
            ],
          ),
          const SizedBox(height: 10),
          ClipRRect(
            borderRadius: BorderRadius.circular(4),
            child: LinearProgressIndicator(
              value: progress,
              minHeight: 3,
              backgroundColor: aur.hairline.withValues(alpha: 0.6),
              valueColor: AlwaysStoppedAnimation(aur.brass),
            ),
          ),
          const SizedBox(height: 10),
          Row(
            children: [
              AurTextAction(label: 'Skip', icon: Icons.skip_next_rounded, onTap: onSkip, color: aur.inkMuted),
              const SizedBox(width: 14),
              AurTextAction(label: 'Save to notes', icon: Icons.bookmark_add_outlined, onTap: onSave),
              const Spacer(),
              Text(
                'Speech via Sarvam',
                style: AurType.sansStyle(context, size: 8.5, color: aur.inkFaint),
              ),
            ],
          ),
        ],
      ),
    );
  }
}
