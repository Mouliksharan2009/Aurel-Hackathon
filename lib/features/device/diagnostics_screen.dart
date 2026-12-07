import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:go_router/go_router.dart';
import 'package:permission_handler/permission_handler.dart';
import 'package:provider/provider.dart';

import '../../app/theme/aur_colors.dart';
import '../../app/theme/aur_type.dart';
import '../../core/app_controller.dart';
import '../../shared/widgets/aur_background.dart';
import '../../shared/widgets/aur_buttons.dart';
import '../../shared/widgets/aur_common.dart';
import '../../shared/widgets/aur_waveform.dart';

class DiagnosticsScreen extends StatefulWidget {
  const DiagnosticsScreen({super.key});

  @override
  State<DiagnosticsScreen> createState() => _DiagnosticsScreenState();
}

class _DiagnosticsScreenState extends State<DiagnosticsScreen> {
  bool? _micPermission;
  bool _testingMic = false;
  bool _micTested = false;
  bool _testingTone = false;
  bool _toneTested = false;
  bool _nativeMicTest = false;
  double _micLevel = 0;
  double _micPeak = 0;
  String? _liveMicRoute;
  Timer? _micTimer;
  Timer? _toneTimer;
  StreamSubscription<Map<String, dynamic>>? _deviceEvents;
  late final AppController _app;

  @override
  void initState() {
    super.initState();
    _app = context.read<AppController>();
    _checkPermission();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted || !_app.isNativeAndroid) return;
      _deviceEvents = _app.deviceService.events.listen(_onDeviceEvent);
      _app.refreshDevice();
    });
  }

  @override
  void dispose() {
    _micTimer?.cancel();
    _toneTimer?.cancel();
    _deviceEvents?.cancel();
    if (_testingMic && _nativeMicTest) {
      _app.deviceService.stopMicTest();
    }
    super.dispose();
  }

  void _onDeviceEvent(Map<String, dynamic> event) {
    if (!mounted) return;
    switch (event['type']) {
      case 'micStarted':
        setState(() {
          _liveMicRoute = event['route']?.toString();
        });
      case 'micLevel':
        final level = (event['level'] as num?)?.toDouble() ?? 0;
        setState(() {
          _micLevel = level.clamp(0.0, 1.0);
          if (_micLevel > _micPeak) _micPeak = _micLevel;
          _liveMicRoute = event['route']?.toString() ?? _liveMicRoute;
        });
      case 'micError':
        if (!mounted) return;
        setState(() {
          _testingMic = false;
          _nativeMicTest = false;
        });
        showAurToast(
          context,
          event['message']?.toString() ?? 'Microphone test failed',
          icon: Icons.error_outline_rounded,
        );
      case 'micStopped':
        if (!mounted) return;
        setState(() {
          _testingMic = false;
          _nativeMicTest = false;
          _micTested = _micPeak > 0.03;
        });
    }
  }

  Future<void> _checkPermission() async {
    if (kIsWeb) {
      if (mounted) setState(() => _micPermission = null);
      return;
    }
    try {
      final status = await Permission.microphone.status;
      if (mounted) setState(() => _micPermission = status.isGranted);
    } catch (_) {
      if (mounted) setState(() => _micPermission = null);
    }
  }

  Future<bool> _requestPermission() async {
    if (kIsWeb) {
      showAurToast(
        context,
        'Microphone permission uses the browser prompt in web builds',
        icon: Icons.info_outline_rounded,
      );
      return false;
    }
    try {
      final status = await Permission.microphone.request();
      if (status.isPermanentlyDenied && mounted) {
        await openAppSettings();
        return false;
      }
      if (mounted) setState(() => _micPermission = status.isGranted);
      return status.isGranted;
    } catch (_) {
      if (mounted) {
        showAurToast(
          context,
          'Could not request microphone permission',
          icon: Icons.error_outline_rounded,
        );
      }
      return false;
    }
  }

  Future<void> _runMicTest() async {
    if (_testingMic) {
      await _stopMicTest();
      return;
    }
    if (!_app.isNativeAndroid) {
      _runPreviewMicTest();
      return;
    }
    final permitted = _micPermission == true || await _requestPermission();
    if (!permitted || !mounted) return;
    setState(() {
      _testingMic = true;
      _micTested = false;
      _nativeMicTest = true;
      _micLevel = 0;
      _micPeak = 0;
      _liveMicRoute = null;
    });
    _micTimer?.cancel();
    _micTimer = Timer(const Duration(seconds: 10), _stopMicTest);
    try {
      await _app.deviceService.startMicTest();
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _testingMic = false;
        _nativeMicTest = false;
      });
      showAurToast(
        context,
        'Could not start the microphone test',
        icon: Icons.error_outline_rounded,
      );
    }
  }

  Future<void> _stopMicTest() async {
    _micTimer?.cancel();
    if (_nativeMicTest) {
      await _app.deviceService.stopMicTest();
    }
    if (!mounted) return;
    setState(() {
      _testingMic = false;
      _nativeMicTest = false;
      _micTested = _micPeak > 0.03;
    });
    if (_micTested) {
      showAurToast(
        context,
        'Microphone test complete · ${_liveMicRoute ?? _app.device.inputRoute}',
        icon: Icons.check_rounded,
      );
    }
  }

  void _runPreviewMicTest() {
    setState(() {
      _testingMic = true;
      _micTested = false;
      _nativeMicTest = false;
      _micLevel = 0;
      _micPeak = 0;
    });
    _micTimer?.cancel();
    _micTimer = Timer(const Duration(milliseconds: 2500), () {
      if (!mounted) return;
      setState(() {
        _testingMic = false;
        _micTested = true;
      });
      showAurToast(
        context,
        'Preview level test complete — native tests run on Android',
        icon: Icons.check_rounded,
      );
    });
  }

  Future<void> _runToneTest() async {
    setState(() => _testingTone = true);
    _toneTimer?.cancel();
    if (_app.isNativeAndroid) {
      final played = await _app.deviceService.playTestTone();
      if (!mounted) return;
      _toneTimer = Timer(const Duration(milliseconds: 1600), () {
        if (!mounted) return;
        setState(() {
          _testingTone = false;
          _toneTested = played;
        });
        if (played) {
          showAurToast(
            context,
            'Real test tone sent through ${_app.hasDevice ? _app.device.name : 'the phone speaker'}',
            icon: Icons.check_rounded,
          );
        }
      });
    } else {
      _toneTimer = Timer(const Duration(milliseconds: 900), () {
        if (!mounted) return;
        setState(() {
          _testingTone = false;
          _toneTested = true;
        });
      });
    }
  }

  void _reset() {
    _micTimer?.cancel();
    _toneTimer?.cancel();
    if (_testingMic && _nativeMicTest) {
      _app.deviceService.stopMicTest();
    }
    setState(() {
      _micTested = false;
      _toneTested = false;
      _testingMic = false;
      _testingTone = false;
      _nativeMicTest = false;
      _micLevel = 0;
      _micPeak = 0;
      _liveMicRoute = null;
    });
    showAurToast(context, 'Diagnostics reset', icon: Icons.restart_alt_rounded);
  }

  Future<void> _copyReport() async {
    final app = _app;
    final report = [
      'AUREL AUDIO REPORT',
      'platform=${app.isNativeAndroid ? 'android' : 'preview'}',
      'route=${app.device.route.name}',
      'output=${app.device.name}',
      'link=${app.device.codec}',
      'input=${_liveMicRoute ?? app.device.inputRoute}',
      'input_name=${app.device.inputName}',
      'mic_permission=${_micPermission == true ? 'granted' : _micPermission == false ? 'denied' : 'unknown'}',
      'bluetooth_permission=${app.device.bluetoothPermissionDenied ? 'missing' : 'granted_or_not_needed'}',
      'bluetooth_mode=${app.device.audioMode}',
      'sco=${app.device.isScoOn}',
      'speakerphone=${app.device.isSpeakerphoneOn}',
      'mic_test=${_micTested ? 'passed' : 'not_tested'}',
      'mic_peak=${_micPeak.toStringAsFixed(2)}',
      'tone_test=${_toneTested ? 'sent' : 'not_tested'}',
      'source=${app.device.source}',
      'checked_at=${DateTime.now().toIso8601String()}',
    ].join('\n');
    await Clipboard.setData(ClipboardData(text: report));
    if (!mounted) return;
    showAurToast(context, 'Audio report copied', icon: Icons.copy_rounded);
  }

  @override
  Widget build(BuildContext context) {
    final app = context.watch<AppController>();
    final aur = context.aur;
    final hasDevice = app.hasDevice;
    final permissionLabel = kIsWeb
        ? 'Browser'
        : _micPermission == true
            ? 'Granted'
            : _micPermission == false
                ? 'Needs access'
                : 'Not checked';
    final permissionOk = kIsWeb || _micPermission == true;

    return AurelScaffold(
      child: Column(
        children: [
          AurTopBar(
            showBack: true,
            title: 'Audio check',
            padding: const EdgeInsets.fromLTRB(20, 6, 20, 6),
            actions: [
              AurTextAction(
                label: 'Copy',
                icon: Icons.copy_rounded,
                color: aur.inkMuted,
                onTap: _copyReport,
              ),
              const SizedBox(width: 12),
              AurTextAction(
                label: 'Reset',
                icon: Icons.restart_alt_rounded,
                color: aur.inkMuted,
                onTap: _reset,
              ),
            ],
          ),
          Expanded(
            child: ListView(
              padding: const EdgeInsets.fromLTRB(20, 20, 20, 30),
              physics: const BouncingScrollPhysics(),
              children: [
                Text('FOLLOW THE SIGNAL', style: AurType.label(context, letterSpacing: 1.9)),
                const SizedBox(height: 13),
                Text(
                  'Find where\nthe audio stops.',
                  style: AurType.display(context, size: 43, height: 0.95),
                ),
                const SizedBox(height: 13),
                Text(
                  'AUREL checks the permission, input route, active output and session connection separately. Every result comes with a next action — no raw logs or secrets.',
                  style: AurType.sansStyle(context, size: 12, color: aur.inkMuted, height: 1.55),
                ),
                const SizedBox(height: 22),
                _SignalOverview(
                  hasDevice: hasDevice,
                  deviceName: app.device.name,
                  inputRoute: _liveMicRoute ?? app.device.inputRoute,
                  outputRoute: app.device.route.label,
                  permissionOk: permissionOk,
                  micTested: _micTested,
                  toneTested: _toneTested,
                ),
                if (app.isNativeAndroid && app.device.bluetoothPermissionDenied) ...[
                  const SizedBox(height: 12),
                  AurInfoNote(
                    text:
                        'Bluetooth access is limited, so some device names and profile details may be missing. Allow Bluetooth access in Device settings, then refresh.',
                    icon: Icons.bluetooth_disabled_rounded,
                    color: aur.danger,
                  ),
                ],
                const SizedBox(height: 26),
                AurSectionLabel(label: 'Checks'),
                _DiagnosticCard(
                  icon: Icons.shield_outlined,
                  title: 'Microphone permission',
                  description: kIsWeb
                      ? 'Web builds use the browser prompt. AUREL asks when you start a voice feature.'
                      : 'Needed for capture. AUREL requests it when you tap Talk, not at launch.',
                  status: permissionLabel,
                  statusColor: permissionOk ? aur.success : (_micPermission == false ? aur.danger : aur.inkMuted),
                  actionLabel: permissionOk ? null : 'Allow',
                  onAction: _requestPermission,
                ),
                const SizedBox(height: 9),
                _DiagnosticCard(
                  icon: Icons.alt_route_rounded,
                  title: 'Input route',
                  description: _liveMicRoute != null
                      ? 'Verified by the real microphone probe. AUREL will use this input while the route remains active.'
                      : hasDevice
                          ? '${app.device.inputRoute} reported by Android. Run the level test to verify which input is actually used.'
                          : '${app.device.inputRoute} is active. Voice works without earbuds.',
                  status: _liveMicRoute ?? app.device.inputRoute,
                  statusColor: _liveMicRoute != null
                      ? aur.success
                      : (hasDevice ? aur.brass : aur.inkMuted),
                  actionLabel: 'Refresh',
                  onAction: () async {
                    await app.refreshDevice();
                    if (!context.mounted) return;
                    showAurToast(
                      context,
                      'Audio route refreshed from Android',
                      icon: Icons.refresh_rounded,
                    );
                  },
                ),
                const SizedBox(height: 9),
                _DiagnosticCard(
                  icon: Icons.graphic_eq_rounded,
                  title: 'Input level',
                  description: _testingMic
                      ? (_app.isNativeAndroid
                          ? 'Listening through the active Android input. Speak normally; the test stops automatically after 10 seconds.'
                          : 'Preview microphone level. Native capture runs on Android.')
                      : _micTested
                          ? 'Speech was detected on ${_liveMicRoute ?? app.device.inputRoute}.'
                          : 'Check that AUREL can see input from the selected microphone.',
                  status: _testingMic
                      ? 'Listening'
                      : _micTested
                          ? 'Clear'
                          : 'Not tested',
                  statusColor: _testingMic ? aur.brass : (_micTested ? aur.success : aur.inkMuted),
                  actionLabel: _testingMic ? 'Stop' : (_micTested ? 'Again' : 'Test'),
                  onAction: _testingMic ? _stopMicTest : _runMicTest,
                  custom: (_testingMic || _micTested)
                      ? _MicMeter(
                          level: _testingMic ? _micLevel : _micPeak,
                          route: _liveMicRoute ?? app.device.inputRoute,
                          live: _testingMic,
                        )
                      : null,
                ),
                const SizedBox(height: 9),
                _DiagnosticCard(
                  icon: Icons.volume_up_outlined,
                  title: 'Output route',
                  description: hasDevice
                      ? 'The real test tone plays through ${app.device.name}. Android can change this route when a call or another app takes focus.'
                      : 'The real test tone plays through the phone speaker.',
                  status: app.device.route.label,
                  statusColor: hasDevice ? aur.success : aur.brass,
                  actionLabel: _testingTone ? null : (_toneTested ? 'Again' : 'Play tone'),
                  onAction: _runToneTest,
                  custom: _testingTone
                      ? SizedBox(
                          height: 26,
                          child: AurWaveform(
                            height: 26,
                            barCount: 21,
                            barWidth: 2,
                            gap: 3,
                            color: aur.brass,
                            maxHeightFactor: 0.9,
                          ),
                        )
                      : null,
                ),
                const SizedBox(height: 9),
                _DiagnosticCard(
                  icon: Icons.wifi_rounded,
                  title: 'Session service',
                  description: 'LiveKit token and realtime checks appear here once the AUREL backend is configured.',
                  status: 'Pending',
                  statusColor: aur.brass,
                ),
                const SizedBox(height: 9),
                _DiagnosticCard(
                  icon: Icons.vpn_key_outlined,
                  title: 'Token security',
                  description: 'Live sessions must use a short-lived, backend-issued token. The client never holds provider API keys.',
                  status: 'Design rule',
                  statusColor: aur.success,
                ),
                const SizedBox(height: 20),
                const AurInfoNote(
                  text:
                      'If Bluetooth is connected but the route looks wrong: disconnect and reconnect in Android Settings, close other audio apps, then return here and refresh. AUREL never silently resumes the microphone after a route change.',
                  icon: Icons.tips_and_updates_outlined,
                ),
                const SizedBox(height: 20),
                Row(
                  children: [
                    Expanded(
                      child: AurButton(
                        label: 'Copy report',
                        icon: Icons.copy_rounded,
                        style: AurButtonStyle.secondary,
                        onTap: _copyReport,
                      ),
                    ),
                    const SizedBox(width: 9),
                    Expanded(
                      flex: 2,
                      child: AurButton(
                        label: permissionOk ? 'Open voice session' : 'Allow microphone',
                        icon: permissionOk ? Icons.graphic_eq_rounded : Icons.mic_none_rounded,
                        onTap: permissionOk
                            ? () {
                                context.pop();
                                context.push('/live');
                              }
                            : _requestPermission,
                        expand: true,
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _SignalOverview extends StatelessWidget {
  const _SignalOverview({
    required this.hasDevice,
    required this.deviceName,
    required this.inputRoute,
    required this.outputRoute,
    required this.permissionOk,
    required this.micTested,
    required this.toneTested,
  });

  final bool hasDevice;
  final String deviceName;
  final String inputRoute;
  final String outputRoute;
  final bool permissionOk;
  final bool micTested;
  final bool toneTested;

  @override
  Widget build(BuildContext context) {
    final aur = context.aur;
    final ready = permissionOk && micTested && toneTested;
    return AurCard(
      padding: const EdgeInsets.all(17),
      child: Column(
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Container(
                width: 42,
                height: 42,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: (ready ? aur.success : aur.brass).withValues(alpha: 0.1),
                  border: Border.all(color: (ready ? aur.success : aur.brass).withValues(alpha: 0.24)),
                ),
                child: Icon(
                  ready ? Icons.check_rounded : Icons.tune_rounded,
                  size: 19,
                  color: ready ? aur.success : aur.brass,
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      ready ? 'Path looks ready' : 'One path, checked in parts',
                      style: AurType.sansStyle(context, size: 13.5, weight: FontWeight.w600),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      ready
                          ? 'Permission, input and output passed the checked path.'
                          : 'Run the tests below to see where AUREL stops hearing or playing.',
                      style: AurType.sansStyle(context, size: 10, color: aur.inkMuted, height: 1.4),
                    ),
                  ],
                ),
              ),
              AurChip(
                label: ready ? 'READY' : 'CHECK',
                compact: true,
                color: ready ? aur.success : aur.brass,
              ),
            ],
          ),
          const SizedBox(height: 16),
          _SignalRow(
            icon: Icons.mic_none_rounded,
            label: 'Input',
            value: permissionOk ? inputRoute : 'Permission needed',
            ok: permissionOk,
          ),
          const SizedBox(height: 8),
          _SignalRow(
            icon: Icons.alt_route_rounded,
            label: 'Android route',
            value: hasDevice ? deviceName : 'Phone speaker',
            ok: true,
          ),
          const SizedBox(height: 8),
          _SignalRow(
            icon: Icons.volume_up_outlined,
            label: 'Output',
            value: outputRoute,
            ok: true,
          ),
        ],
      ),
    );
  }
}

class _SignalRow extends StatelessWidget {
  const _SignalRow({
    required this.icon,
    required this.label,
    required this.value,
    required this.ok,
  });

  final IconData icon;
  final String label;
  final String value;
  final bool ok;

  @override
  Widget build(BuildContext context) {
    final aur = context.aur;
    return Row(
      children: [
        Icon(icon, size: 13, color: ok ? aur.success : aur.danger),
        const SizedBox(width: 8),
        Text(label, style: AurType.sansStyle(context, size: 10.5, color: aur.inkMuted)),
        const Spacer(),
        Text(value, style: AurType.monoStyle(context, size: 9, color: aur.ink)),
      ],
    );
  }
}

class _MicMeter extends StatelessWidget {
  const _MicMeter({required this.level, required this.route, required this.live});

  final double level;
  final String route;
  final bool live;

  @override
  Widget build(BuildContext context) {
    final aur = context.aur;
    return Container(
      padding: const EdgeInsets.fromLTRB(10, 8, 10, 8),
      decoration: BoxDecoration(
        color: aur.surfaceHigh.withValues(alpha: 0.45),
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: aur.hairline.withValues(alpha: 0.7)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(Icons.graphic_eq_rounded, size: 13, color: aur.brass),
              const SizedBox(width: 7),
              Expanded(
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(3),
                  child: LinearProgressIndicator(
                    value: level.clamp(0.0, 1.0),
                    minHeight: 6,
                    backgroundColor: aur.hairline.withValues(alpha: 0.55),
                    valueColor: AlwaysStoppedAnimation(aur.brass),
                  ),
                ),
              ),
              const SizedBox(width: 8),
              SizedBox(
                width: 34,
                child: Text(
                  '${(level * 100).round()}%',
                  textAlign: TextAlign.right,
                  style: AurType.monoStyle(context, size: 9, color: aur.inkMuted),
                ),
              ),
            ],
          ),
          const SizedBox(height: 5),
          Text(
            live ? 'LIVE · $route' : 'PEAK · $route',
            style: AurType.label(
              context,
              size: 6.5,
              letterSpacing: 0.8,
              color: live ? aur.success : aur.inkFaint,
            ),
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
          ),
        ],
      ),
    );
  }
}

class _DiagnosticCard extends StatelessWidget {
  const _DiagnosticCard({
    required this.icon,
    required this.title,
    required this.description,
    required this.status,
    required this.statusColor,
    this.actionLabel,
    this.onAction,
    this.custom,
  });

  final IconData icon;
  final String title;
  final String description;
  final String status;
  final Color statusColor;
  final String? actionLabel;
  final VoidCallback? onAction;
  final Widget? custom;

  @override
  Widget build(BuildContext context) {
    final aur = context.aur;
    return AurCard(
      padding: const EdgeInsets.all(15),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            width: 36,
            height: 36,
            decoration: BoxDecoration(
              color: statusColor.withValues(alpha: 0.08),
              borderRadius: BorderRadius.circular(11),
              border: Border.all(color: statusColor.withValues(alpha: 0.15)),
            ),
            child: Icon(icon, size: 16, color: statusColor),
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
                        title,
                        style: AurType.sansStyle(context, size: 12.5, weight: FontWeight.w600),
                      ),
                    ),
                    AurChip(label: status, compact: true, color: statusColor),
                  ],
                ),
                const SizedBox(height: 5),
                Text(
                  description,
                  style: AurType.sansStyle(context, size: 10, color: aur.inkMuted, height: 1.5),
                ),
                if (custom != null) ...[
                  const SizedBox(height: 8),
                  custom!,
                ],
                if (actionLabel != null && onAction != null) ...[
                  const SizedBox(height: 6),
                  GestureDetector(
                    onTap: onAction,
                    child: Text(
                      actionLabel!,
                      style: AurType.sansStyle(
                        context,
                        size: 10.5,
                        weight: FontWeight.w500,
                        color: aur.brass,
                      ),
                    ),
                  ),
                ],
              ],
            ),
          ),
        ],
      ),
    );
  }
}
