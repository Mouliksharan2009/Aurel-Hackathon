import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:permission_handler/permission_handler.dart';
import 'package:provider/provider.dart';

import '../../app/theme/aur_colors.dart';
import '../../app/theme/aur_type.dart';
import '../../core/app_controller.dart';
import '../../core/aurel_api_client.dart';
import '../../core/aurel_device_service.dart';
import '../../core/mock_ai_service.dart';
import '../../core/navigation.dart';
import '../../core/models.dart';
import '../../shared/widgets/aur_background.dart';
import '../../shared/widgets/aur_buttons.dart';
import '../../shared/widgets/aur_common.dart';
import '../../shared/widgets/aur_waveform.dart';

enum _RecorderStage { idle, recording, review }

class NoteRecorderScreen extends StatefulWidget {
  const NoteRecorderScreen({super.key});

  @override
  State<NoteRecorderScreen> createState() => _NoteRecorderScreenState();
}

class _NoteRecorderScreenState extends State<NoteRecorderScreen> {
  final _titleController = TextEditingController();
  final _transcriptController = TextEditingController();
  final _ai = MockAiService();
  late final AppController _app;
  AurelApiClient? _api;

  _RecorderStage _stage = _RecorderStage.idle;
  Timer? _timer;
  int _seconds = 0;
  bool _saving = false;
  bool _transcribing = false;
  bool _starting = false;
  bool _isRecording = false;
  bool _isNative = false;
  String? _error;
  VoiceNoteRecording? _recording;

  @override
  void initState() {
    super.initState();
    _app = context.read<AppController>();
    _isNative = _app.deviceService.isNativeAndroid;
  }

  @override
  void dispose() {
    _timer?.cancel();
    if (_isRecording) {
      _app.deviceService.stopVoiceNoteRecording().then((recording) {
        _app.deviceService.deleteVoiceNoteRecording(recording.path);
      }).catchError((_) {});
    }
    _titleController.dispose();
    _transcriptController.dispose();
    super.dispose();
  }

  Future<void> _start() async {
    if (_starting || _isRecording) return;
    setState(() {
      _starting = true;
      _error = null;
    });
    if (!_isNative) {
      setState(() {
        _starting = false;
        _isRecording = true;
        _stage = _RecorderStage.recording;
        _seconds = 0;
      });
      _startTimer();
      return;
    }
    try {
      final permission = await Permission.microphone.request();
      if (!permission.isGranted) {
        if (!mounted) return;
        setState(() {
          _starting = false;
          _error = 'Microphone access is required for a voice note.';
        });
        showAurToast(context, 'Microphone access is required', icon: Icons.mic_off_rounded);
        return;
      }
      if (await _app.deviceService.isCallActive()) {
        if (!mounted) return;
        setState(() {
          _starting = false;
          _error = 'A phone call is active. End it before recording a voice note.';
        });
        showAurToast(context, _error!, icon: Icons.phone_in_talk_rounded);
        return;
      }
      final started = await _app.deviceService.startVoiceNoteRecording();
      if (!started) {
        throw PlatformException(
          code: 'RECORDING_FAILED',
          message: 'The Android recorder did not start.',
        );
      }
      if (!mounted) return;
      setState(() {
        _starting = false;
        _isRecording = true;
        _stage = _RecorderStage.recording;
        _seconds = 0;
      });
      _startTimer();
    } on PlatformException catch (error) {
      if (!mounted) return;
      setState(() {
        _starting = false;
        _error = error.message ?? 'Could not start recording.';
      });
      showAurToast(context, _error!, icon: Icons.error_outline_rounded);
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _starting = false;
        _error = 'Could not start recording.';
      });
      showAurToast(context, 'Could not start recording', icon: Icons.error_outline_rounded);
    }
  }

  void _startTimer() {
    _timer?.cancel();
    _timer = Timer.periodic(const Duration(seconds: 1), (timer) {
      if (!mounted) return;
      if (_seconds >= 299) {
        timer.cancel();
        unawaited(_stop());
      } else {
        setState(() => _seconds++);
      }
    });
  }

  Future<void> _stop() async {
    if (!_isRecording) return;
    _timer?.cancel();
    _isRecording = false;
    if (!_isNative) {
      final transcript = _ai.demoTranscript();
      _transcriptController.text = transcript;
      _titleController.text = _titleFrom(transcript);
      setState(() => _stage = _RecorderStage.review);
      return;
    }

    setState(() {
      _stage = _RecorderStage.review;
      _transcribing = true;
      _error = null;
    });
    try {
      final recording = await _app.deviceService.stopVoiceNoteRecording();
      _recording = recording;
      await _transcribe(recording);
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _transcribing = false;
        _error = _messageFor(error);
      });
      showAurToast(context, _error!, icon: Icons.error_outline_rounded);
    }
  }

  Future<void> _transcribe(VoiceNoteRecording recording) async {
    final api = _api ?? await _app.apiForRequest();
    _api = api;
    final result = await api.transcribe(
      filePath: recording.path,
      durationSeconds: recording.durationSeconds,
    );
    if (result.usage != null) _app.applyAurelUsage(result.usage!);
    if (!mounted) return;
    _transcriptController.text = result.transcript;
    _titleController.text = _titleFrom(result.transcript);
    setState(() {
      _transcribing = false;
      _error = null;
      _seconds = result.durationSeconds;
    });
  }

  Future<void> _retryTranscription() async {
    if (_transcribing) return;
    final recording = _recording;
    if (recording == null) {
      if (!_isNative) {
        final transcript = _ai.demoTranscript();
        _transcriptController.text = transcript;
        _titleController.text = _titleFrom(transcript);
        setState(() {});
        showAurToast(context, 'Demo transcript refreshed', icon: Icons.refresh_rounded);
      } else {
        showAurToast(
          context,
          'There is no saved audio to retry. Record again.',
          icon: Icons.info_outline_rounded,
        );
      }
      return;
    }
    setState(() {
      _transcribing = true;
      _error = null;
    });
    try {
      await _transcribe(recording);
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _transcribing = false;
        _error = _messageFor(error);
      });
      showAurToast(context, _error!, icon: Icons.error_outline_rounded);
    }
  }

  String _titleFrom(String transcript) {
    final words = transcript.trim().split(RegExp(r'\s+'));
    return words.take(7).join(' ').replaceAll(RegExp(r'[.,:;]$'), '');
  }

  String _messageFor(Object error) {
    if (error is AurelApiException) return error.message;
    if (error is PlatformException) {
      return error.message ?? 'The recorder returned an error.';
    }
    return 'Could not complete the request. Check the backend and try again.';
  }

  Future<void> _deleteRecording() async {
    final recording = _recording;
    _recording = null;
    if (recording != null) {
      await _app.deviceService.deleteVoiceNoteRecording(recording.path);
    }
  }

  Future<void> _save() async {
    if (_transcribing) return;
    if (_transcriptController.text.trim().isEmpty) {
      showAurToast(context, 'Add a transcript before saving', icon: Icons.edit_outlined);
      return;
    }
    setState(() => _saving = true);
    await _deleteRecording();
    _app.addNote(
      title: _titleController.text,
      transcript: _transcriptController.text,
      duration: Duration(seconds: _seconds == 0 ? 1 : _seconds),
    );
    if (!mounted) return;
    popOrGo(context, fallback: '/memory');
    showAurToast(context, 'Voice note saved', icon: Icons.check_rounded);
  }

  Future<void> _discard() async {
    final confirmed = await showAurConfirm(
      context: context,
      title: 'Discard this note?',
      message: 'The recording and transcript will be removed. Raw audio is deleted from the device.',
      confirmLabel: 'Discard',
      danger: true,
    );
    if (!confirmed || !mounted) return;
    _timer?.cancel();
    await _deleteRecording();
    if (mounted) popOrGo(context, fallback: '/memory');
  }

  Future<void> _leaveRecording() async {
    _timer?.cancel();
    if (_isRecording) {
      _isRecording = false;
      try {
        final recording = await _app.deviceService.stopVoiceNoteRecording();
        await _app.deviceService.deleteVoiceNoteRecording(recording.path);
      } catch (_) {}
    }
    if (mounted) popOrGo(context, fallback: '/memory');
  }

  @override
  Widget build(BuildContext context) {
    return AurelScaffold(
      child: Column(
        children: [
          AurTopBar(
            showBack: true,
            onBack: () {
              if (_stage == _RecorderStage.review) {
                _discard();
              } else if (_isRecording) {
                unawaited(_leaveRecording());
              } else {
                popOrGo(context, fallback: '/memory');
              }
            },
            title: 'Voice note',
            padding: const EdgeInsets.fromLTRB(20, 6, 20, 6),
            actions: [
              AurChip(
                label: _isNative ? 'ON DEVICE' : 'DEMO',
                compact: true,
              ),
            ],
          ),
          Expanded(
            child: AnimatedSwitcher(
              duration: const Duration(milliseconds: 320),
              switchInCurve: Curves.easeOutCubic,
              child: switch (_stage) {
                _RecorderStage.idle => _buildIdle(context),
                _RecorderStage.recording => _buildRecording(context),
                _RecorderStage.review => _buildReview(context),
              },
            ),
          ),
          if (_stage == _RecorderStage.review)
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 8, 20, 20),
              child: Row(
                children: [
                  Expanded(
                    child: AurButton(
                      label: 'Discard',
                      onTap: _discard,
                      style: AurButtonStyle.secondary,
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    flex: 2,
                    child: AurButton(
                      label: 'Save note',
                      icon: Icons.check_rounded,
                      loading: _saving || _transcribing,
                      onTap: _save,
                    ),
                  ),
                ],
              ),
            ),
          if (_stage == _RecorderStage.recording)
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 8, 20, 20),
              child: AurButton(
                label: 'Stop recording',
                icon: Icons.stop_rounded,
                onTap: () => unawaited(_stop()),
                expand: true,
              ),
            ),
        ],
      ),
    );
  }

  Widget _buildIdle(BuildContext context) {
    final aur = context.aur;
    return Padding(
      key: const ValueKey('idle'),
      padding: const EdgeInsets.fromLTRB(24, 10, 24, 20),
      child: Column(
        children: [
          const Spacer(flex: 2),
          Text(
            'Hold that\nthought.',
            textAlign: TextAlign.center,
            style: AurType.display(context, size: 46, height: 0.96),
          ),
          const SizedBox(height: 14),
          Text(
            'Speak for a moment. AUREL turns it into a transcript you can edit before saving.',
            textAlign: TextAlign.center,
            style: AurType.sansStyle(context, size: 12.5, color: aur.inkMuted, height: 1.55),
          ),
          const Spacer(flex: 2),
          GestureDetector(
            onTap: _starting ? null : _start,
            child: Container(
              width: 104,
              height: 104,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                gradient: const LinearGradient(
                  colors: [Color(0xFFEBD5A3), Color(0xFFC8A35D)],
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                ),
                boxShadow: [
                  BoxShadow(
                    color: aur.brass.withValues(alpha: 0.27),
                    blurRadius: 36,
                    spreadRadius: 2,
                  ),
                ],
              ),
              child: _starting
                  ? const Padding(
                      padding: EdgeInsets.all(34),
                      child: CircularProgressIndicator(strokeWidth: 2),
                    )
                  : const Icon(Icons.mic_rounded, size: 38, color: Color(0xFF171208)),
            ),
          ),
          const SizedBox(height: 18),
          Text(
            _starting ? 'STARTING…' : 'TAP TO RECORD',
            style: AurType.label(context, size: 8.5, letterSpacing: 2),
          ),
          if (_error != null) ...[
            const SizedBox(height: 12),
            AurInfoNote(
              text: _error!,
              icon: Icons.error_outline_rounded,
              color: aur.danger,
            ),
          ],
          const Spacer(flex: 2),
          AurInfoNote(
            text: _isNative
                ? 'AUREL records a 16 kHz mono WAV on this device, sends it to your backend for Sarvam transcription, then deletes the audio after you save or discard. Only the transcript is kept.'
                : 'Demo mode: this browser preview simulates the recording, timer and transcript. No microphone audio is captured or uploaded.',
            icon: Icons.lock_outline_rounded,
          ),
          const SizedBox(height: 12),
          Text(
            _isNative ? 'RAW AUDIO IS DELETED AFTER SAVE OR DISCARD' : 'DEMO PREVIEW',
            style: AurType.label(context, size: 7.2, letterSpacing: 1.2, color: aur.inkFaint),
          ),
        ],
      ),
    );
  }

  Widget _buildRecording(BuildContext context) {
    final aur = context.aur;
    return Padding(
      key: const ValueKey('recording'),
      padding: const EdgeInsets.fromLTRB(24, 0, 24, 14),
      child: Column(
        children: [
          const Spacer(),
          AurChip(label: 'RECORDING', color: aur.danger, leadingDot: true, pulse: true),
          const SizedBox(height: 20),
          Text(
            formatDuration(Duration(seconds: _seconds)),
            style: AurType.monoStyle(context, size: 56, color: aur.ink, weight: FontWeight.w400),
          ),
          const SizedBox(height: 10),
          Text(
            _isNative ? 'Speak naturally. The earbud mic is preferred.' : 'Speak naturally.',
            style: AurType.sansStyle(context, size: 12.5, color: aur.inkMuted),
          ),
          const Spacer(),
          SizedBox(
            height: 120,
            child: AurWaveform(
              height: 110,
              barCount: 35,
              barWidth: 3,
              gap: 4.5,
              color: aur.brass,
              secondaryColor: aur.brassSoft,
              maxHeightFactor: 0.95,
            ),
          ),
          const Spacer(),
          Text(
            'TAP STOP WHEN YOU’RE DONE',
            style: AurType.label(context, size: 8, letterSpacing: 1.7, color: aur.inkFaint),
          ),
          const SizedBox(height: 6),
        ],
      ),
    );
  }

  Widget _buildReview(BuildContext context) {
    final aur = context.aur;
    return ListView(
      key: const ValueKey('review'),
      padding: const EdgeInsets.fromLTRB(20, 10, 20, 26),
      physics: const BouncingScrollPhysics(),
      children: [
        Text(
          _transcribing ? 'TRANSCRIBING…' : 'TRANSCRIPT READY',
          style: AurType.label(context, letterSpacing: 1.8),
        ),
        const SizedBox(height: 12),
        Text(
          'Make it\nyours.',
          style: AurType.display(context, size: 42, height: 0.96),
        ),
        const SizedBox(height: 12),
        Row(
          children: [
            AurChip(
              label: formatDuration(Duration(seconds: _seconds)),
              icon: Icons.graphic_eq_rounded,
              color: aur.brass,
              compact: true,
            ),
            const SizedBox(width: 8),
            AurChip(
              label: _transcribing
                  ? 'SARVAM STT'
                  : (_isNative ? 'SARVAM TRANSCRIPT' : 'DEMO TRANSCRIPT'),
              icon: _transcribing ? Icons.graphic_eq_rounded : Icons.translate_rounded,
              color: aur.inkMuted,
              compact: true,
            ),
          ],
        ),
        if (_error != null) ...[
          const SizedBox(height: 12),
          AurInfoNote(
            text: _error!,
            icon: Icons.error_outline_rounded,
            color: aur.danger,
          ),
        ],
        const SizedBox(height: 22),
        Text('TITLE', style: AurType.label(context)),
        const SizedBox(height: 8),
        TextField(
          controller: _titleController,
          style: AurType.sansStyle(context, size: 14, weight: FontWeight.w500),
          decoration: const InputDecoration(hintText: 'Give this note a title'),
        ),
        const SizedBox(height: 18),
        Row(
          children: [
            Text('TRANSCRIPT', style: AurType.label(context)),
            const Spacer(),
            AurTextAction(
              label: 'Retry',
              icon: Icons.refresh_rounded,
              onTap: _transcribing ? () {} : _retryTranscription,
            ),
          ],
        ),
        const SizedBox(height: 8),
        TextField(
          controller: _transcriptController,
          minLines: 7,
          maxLines: 16,
          enabled: !_transcribing,
          style: AurType.serifText(context, size: 20, height: 1.4),
          decoration: InputDecoration(
            hintText: _transcribing
                ? 'Uploading and transcribing…'
                : 'Your words will appear here',
            contentPadding: const EdgeInsets.all(17),
          ),
        ),
        const SizedBox(height: 16),
        AurInfoNote(
          text: _isNative
              ? 'The WAV is uploaded only for transcription and is deleted when you save or discard. The transcript is the only thing kept.'
              : 'You’re reviewing the only thing that will be saved: this demo transcript. No microphone audio is captured in the web preview.',
          icon: Icons.lock_outline_rounded,
          color: aur.success,
        ),
      ],
    );
  }
}
