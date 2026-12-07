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

class DeviceScreen extends StatefulWidget {
  const DeviceScreen({super.key});

  @override
  State<DeviceScreen> createState() => _DeviceScreenState();
}

class _DeviceScreenState extends State<DeviceScreen> {
  bool _askedForBluetooth = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => _bootstrapDevice());
  }

  Future<void> _bootstrapDevice() async {
    if (!mounted) return;
    final app = context.read<AppController>();
    if (!app.isNativeAndroid) return;
    if (_askedForBluetooth) return;
    _askedForBluetooth = true;
    final granted = await app.deviceService.isBluetoothPermissionGranted();
    if (!granted) {
      await app.requestBluetoothPermission();
    } else {
      await app.refreshDevice();
    }
  }

  Future<void> _refresh(BuildContext context) async {
    final app = context.read<AppController>();
    await app.refreshDevice();
    if (!context.mounted) return;
    showAurToast(
      context,
      app.isNativeAndroid
          ? 'Audio route refreshed from Android'
          : 'Preview route refreshed',
      icon: Icons.refresh_rounded,
    );
  }

  void _showPairingHelp(BuildContext context) {
    showAurSheet<void>(
      context: context,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text('Pair in Android Settings', style: AurType.display(context, size: 31)),
          const SizedBox(height: 10),
          Text(
            'AUREL doesn’t take over pairing. Open your phone’s Bluetooth settings, put the earbuds in pairing mode, and connect them there. AUREL will use the active audio route once Android reports it.',
            style: AurType.sansStyle(
              context,
              size: 13,
              color: context.aur.inkMuted,
              height: 1.6,
            ),
          ),
          const SizedBox(height: 16),
          AurCard(
            padding: const EdgeInsets.all(14),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                _Step(number: '01', text: 'Open Bluetooth in Android Settings.'),
                const SizedBox(height: 10),
                _Step(number: '02', text: 'Pair your earbuds and confirm media audio.'),
                const SizedBox(height: 10),
                _Step(number: '03', text: 'Return to AUREL and open Audio diagnostics.'),
              ],
            ),
          ),
          const SizedBox(height: 16),
          const AurInfoNote(
            text:
                'AUREL does not request location just to find a Bluetooth device. On some older Android versions, system-level discovery may require it externally.',
            icon: Icons.location_off_outlined,
          ),
          const SizedBox(height: 18),
          if (context.read<AppController>().isNativeAndroid) ...[
            AurButton(
              label: 'Open Bluetooth settings',
              icon: Icons.bluetooth_searching_rounded,
              onTap: () async {
                await context.read<AppController>().deviceService.openBluetoothSettings();
              },
              expand: true,
            ),
            const SizedBox(height: 9),
          ],
          AurButton(
            label: 'Got it',
            onTap: () => Navigator.of(context).pop(),
            style: context.read<AppController>().isNativeAndroid
                ? AurButtonStyle.secondary
                : AurButtonStyle.primary,
            expand: true,
          ),
        ],
      ),
    );
  }

  Future<void> _showRawAudioDevices(BuildContext context) async {
    final raw = await context.read<AppController>().deviceService.rawSnapshot();
    if (!context.mounted) return;
    if (raw == null) {
      showAurToast(context, 'Could not read Android audio devices', icon: Icons.error_outline_rounded);
      return;
    }
    final outputs = (raw['outputs'] as List?) ?? const [];
    final inputs = (raw['inputs'] as List?) ?? const [];
    await showAurSheet<void>(
      context: context,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text('Android audio devices', style: AurType.display(context, size: 30)),
          const SizedBox(height: 8),
          Text(
            'Raw route data from AudioManager on this device. Use this to see exactly what Android exposes to AUREL.',
            style: AurType.sansStyle(
              context,
              size: 11.5,
              color: context.aur.inkMuted,
              height: 1.5,
            ),
          ),
          const SizedBox(height: 16),
          Text('OUTPUTS', style: AurType.label(context)),
          const SizedBox(height: 8),
          ...outputs.map((item) => _RawDeviceRow(device: item as Map)),
          const SizedBox(height: 16),
          Text('INPUTS', style: AurType.label(context)),
          const SizedBox(height: 8),
          ...inputs.map((item) => _RawDeviceRow(device: item as Map)),
          const SizedBox(height: 18),
          AurButton(
            label: 'Close',
            onTap: () => Navigator.of(context).pop(),
            expand: true,
          ),
        ],
      ),
    );
  }

  void _showTroubleshooting(BuildContext context, String title, String body) {
    showAurSheet<void>(
      context: context,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(title, style: AurType.display(context, size: 30, height: 1.06)),
          const SizedBox(height: 12),
          Text(
            body,
            style: AurType.sansStyle(
              context,
              size: 13,
              color: context.aur.inkMuted,
              height: 1.6,
            ),
          ),
          const SizedBox(height: 18),
          AurButton(
            label: 'Run audio diagnostics',
            icon: Icons.graphic_eq_rounded,
            onTap: () {
              Navigator.of(context).pop();
              context.push('/device/diagnostics');
            },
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
    final connected = app.hasDevice;
    final checking = app.isNativeAndroid &&
        app.device.source == 'unknown' &&
        app.device.route == AudioRoute.none;

    return ListView(
      padding: const EdgeInsets.fromLTRB(20, 10, 20, 120),
      physics: const BouncingScrollPhysics(),
      children: [
        Row(
          children: [
            Text('DEVICE', style: AurType.label(context, letterSpacing: 2)),
            const Spacer(),
            GlassIconButton(
              icon: Icons.refresh_rounded,
              tooltip: 'Refresh audio route',
              onTap: () => _refresh(context),
            ),
            const SizedBox(width: 7),
            GlassIconButton(
              icon: Icons.troubleshoot_rounded,
              tooltip: 'Audio diagnostics',
              onTap: () => context.push('/device/diagnostics'),
            ),
          ],
        ),
        const SizedBox(height: 24),
        Text(
          checking
              ? 'Checking\nyour audio.'
              : connected
                  ? 'What’s in\nyour ears?'
                  : 'The phone\nwill do.',
          style: AurType.display(context, size: 45, height: 0.95),
        ),
        const SizedBox(height: 12),
        Text(
          checking
              ? 'Reading the active Android audio route now. AUREL never assumes a remembered earbud is still connected.'
              : connected
                  ? 'AUREL reads the active audio route from Android. It never assumes a device is connected just because it remembers the name.'
                  : 'No external audio device is active. Voice and playback fall back to the phone speaker and microphone.',
          style: AurType.sansStyle(context, size: 12.5, color: aur.inkMuted, height: 1.55),
        ),
        if (app.isNativeAndroid && app.device.bluetoothPermissionDenied) ...[
          const SizedBox(height: 16),
          AurCard(
            padding: const EdgeInsets.all(14),
            color: aur.danger.withValues(alpha: 0.06),
            borderColor: aur.danger.withValues(alpha: 0.22),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Icon(Icons.bluetooth_disabled_rounded, size: 18, color: aur.danger),
                const SizedBox(width: 10),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Bluetooth access is limited',
                        style: AurType.sansStyle(context, size: 12, weight: FontWeight.w600),
                      ),
                      const SizedBox(height: 3),
                      Text(
                        'Android needs Bluetooth permission before AUREL can read device names, profile state or battery.',
                        style: AurType.sansStyle(context, size: 10, color: aur.inkMuted, height: 1.45),
                      ),
                      const SizedBox(height: 7),
                      AurTextAction(
                        label: 'Allow Bluetooth access',
                        icon: Icons.lock_open_rounded,
                        color: aur.brass,
                        onTap: () async {
                          final granted = await app.requestBluetoothPermission();
                          if (!context.mounted) return;
                          if (!granted) {
                            showAurToast(
                              context,
                              'Bluetooth access was not granted',
                              icon: Icons.info_outline_rounded,
                            );
                          }
                        },
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ],
        const SizedBox(height: 24),
        _DeviceHero(
          connected: connected,
          checking: checking,
          name: connected ? app.device.name : 'Phone speaker',
          battery: app.device.batteryAvailable ? app.device.battery : null,
          codec: connected ? app.device.codec : 'Built-in',
          inputRoute: app.device.inputRoute,
          route: app.device.route,
          source: app.device.source,
          isNative: app.isNativeAndroid,
        ),
        const SizedBox(height: 18),
        Row(
          children: [
            Expanded(
              child: AurButton(
                label: 'Test sound',
                icon: Icons.volume_up_outlined,
                style: AurButtonStyle.secondary,
                onTap: () async {
                  if (app.isNativeAndroid) {
                    final played = await app.deviceService.playTestTone();
                    if (!context.mounted) return;
                    showAurToast(
                      context,
                      played
                          ? 'Playing a real test tone through ${app.hasDevice ? app.device.name : 'the phone speaker'}'
                          : 'Could not start the test tone',
                      icon: Icons.graphic_eq_rounded,
                    );
                  } else {
                    showAurToast(
                      context,
                      'Preview mode — native audio tests run on Android',
                      icon: Icons.graphic_eq_rounded,
                    );
                  }
                },
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: AurButton(
                label: 'Diagnose',
                icon: Icons.troubleshoot_rounded,
                onTap: () => context.push('/device/diagnostics'),
              ),
            ),
          ],
        ),
        const SizedBox(height: 12),
        Center(
          child: Text(
            app.isNativeAndroid
                ? 'ROUTE FROM ANDROID AUDIO MANAGER  ·  BEST EFFORT'
                : 'PREVIEW ROUTE  ·  ANDROID READS THE REAL ROUTE',
            style: AurType.label(context, size: 6.8, letterSpacing: 1, color: aur.inkFaint),
          ),
        ),
        const SizedBox(height: 28),
        AurSectionLabel(
          label: 'What AUREL can see',
          trailing: Text(
            'GENERIC TWS',
            style: AurType.label(context, size: 7, letterSpacing: 1, color: aur.inkFaint),
          ),
        ),
        AurCard(
          padding: EdgeInsets.zero,
          child: Column(
            children: [
              _CapabilityRow(
                icon: Icons.alt_route_rounded,
                title: 'Audio routing',
                caption: app.isNativeAndroid
                    ? 'Active route reported by Android AudioManager'
                    : 'Preview route — native route on Android',
                supported: !checking,
              ),
              _CapabilityRow(
                icon: Icons.mic_none_rounded,
                title: 'Microphone route',
                caption: connected
                    ? '${app.device.inputRoute} · ${app.device.micRouteVerified ? 'verified by test' : 'reported by Android, verify in diagnostics'}'
                    : 'Phone mic in use',
                supported: app.device.micRouteVerified,
                partial: connected && !app.device.micRouteVerified,
              ),
              _CapabilityRow(
                icon: Icons.battery_5_bar_rounded,
                title: 'Battery',
                caption: !connected
                    ? 'Not applicable to phone speaker'
                    : app.device.batteryAvailable
                        ? 'Reported by Android · single value when available'
                        : 'Not exposed reliably by this earbud',
                supported: connected && app.device.batteryAvailable,
                partial: connected && !app.device.batteryAvailable,
              ),
              _CapabilityRow(
                icon: Icons.hearing_rounded,
                title: 'ANC / transparency',
                caption: 'Needs manufacturer SDK',
                supported: false,
              ),
              _CapabilityRow(
                icon: Icons.touch_app_rounded,
                title: 'Touch gestures',
                caption: 'Not exposed by generic Bluetooth',
                supported: false,
              ),
              _CapabilityRow(
                icon: Icons.system_update_alt_rounded,
                title: 'Firmware / OTA',
                caption: 'Needs manufacturer SDK',
                supported: false,
                last: true,
              ),
            ],
          ),
        ),
        if (app.isNativeAndroid)
          Padding(
            padding: const EdgeInsets.only(top: 12),
            child: AurTextAction(
              label: 'Inspect raw Android audio devices',
              icon: Icons.developer_mode_rounded,
              onTap: () => _showRawAudioDevices(context),
            ),
          ),
        const SizedBox(height: 28),
        AurSectionLabel(label: 'Troubleshooting'),
        AurCard(
          padding: EdgeInsets.zero,
          child: Column(
            children: [
              _FaqRow(
                title: 'It’s connected, but AUREL hears the phone mic',
                onTap: () => _showTroubleshooting(
                  context,
                  'The earbud mic isn’t being used',
                  'Android may route input to the phone even when media output is on Bluetooth. Check the active input in diagnostics, and make sure the earbuds support hands-free/headset mode. Switching to a call or reconnect can sometimes reset the route.',
                ),
              ),
              _FaqRow(
                title: 'The answer comes out of the phone speaker',
                onTap: () => _showTroubleshooting(
                  context,
                  'Output is using the speaker',
                  'Confirm media audio is enabled for the earbuds in Android’s Bluetooth settings. If another app is holding the audio route, close it and reconnect. AUREL shows the route it can see — it never forces a change silently.',
                ),
              ),
              _FaqRow(
                title: 'One earbud is silent',
                onTap: () => _showTroubleshooting(
                  context,
                  'This usually lives outside AUREL',
                  'Check the earbuds in another app and inspect balance in Android accessibility settings. Generic TWS devices rarely expose per-bud state to apps, so AUREL cannot diagnose the hardware itself.',
                ),
              ),
              _FaqRow(
                title: 'A call interrupts the session',
                onTap: () => _showTroubleshooting(
                  context,
                  'Calls take the audio route',
                  'This is expected. Android gives phone calls priority. AUREL pauses when audio focus is lost, and does not silently restart the microphone when the call ends. Return to the session and tap Talk again.',
                ),
              ),
              _FaqRow(
                title: 'Pair a new device',
                onTap: () => _showPairingHelp(context),
                last: true,
              ),
            ],
          ),
        ),
        if (!app.isNativeAndroid) ...[
          const SizedBox(height: 28),
          AurSectionLabel(label: 'Preview controls'),
          AurCard(
            padding: const EdgeInsets.fromLTRB(16, 12, 10, 12),
            child: Row(
              children: [
                const Icon(Icons.science_outlined, size: 17, color: Colors.grey),
                const SizedBox(width: 10),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Preview an earbud route',
                        style: AurType.sansStyle(context, size: 12.5, weight: FontWeight.w500),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        'Web preview only. Android always reads the real route.',
                        style: AurType.sansStyle(context, size: 10, color: aur.inkMuted),
                      ),
                    ],
                  ),
                ),
                Switch(
                  value: connected,
                  onChanged: (value) {
                    app.setDeviceConnected(value);
                    showAurToast(
                      context,
                      value ? 'Preview route: AURA TWS' : 'Preview route: phone speaker',
                      icon: Icons.headphones_rounded,
                    );
                  },
                ),
              ],
            ),
          ),
        ],
        const SizedBox(height: 26),
        Center(
          child: Text(
            'PAIRING STAYS IN ANDROID SETTINGS',
            style: AurType.label(context, size: 6.9, letterSpacing: 1.1, color: aur.inkFaint),
          ),
        ),
      ],
    );
  }
}

class _DeviceHero extends StatelessWidget {
  const _DeviceHero({
    required this.connected,
    required this.checking,
    required this.name,
    required this.battery,
    required this.codec,
    required this.inputRoute,
    required this.route,
    required this.source,
    required this.isNative,
  });

  final bool connected;
  final bool checking;
  final String name;
  final int? battery;
  final String codec;
  final String inputRoute;
  final AudioRoute route;
  final String source;
  final bool isNative;

  IconData get _icon => switch (route) {
        AudioRoute.earbuds => Icons.headphones_rounded,
        AudioRoute.wired => Icons.headset_rounded,
        AudioRoute.usb => Icons.usb_rounded,
        AudioRoute.speaker || AudioRoute.none => Icons.volume_up_rounded,
      };

  String get _routeLabel => switch (route) {
        AudioRoute.earbuds => 'BLUETOOTH AUDIO',
        AudioRoute.wired => 'WIRED AUDIO',
        AudioRoute.usb => 'USB AUDIO',
        AudioRoute.speaker => 'PHONE SPEAKER',
        AudioRoute.none => 'NO AUDIO ROUTE',
      };

  @override
  Widget build(BuildContext context) {
    final aur = context.aur;
    final tag = checking
        ? 'CHECKING'
        : !isNative
            ? 'PREVIEW'
            : source == 'android'
                ? 'LIVE'
                : 'UNKNOWN';
    return AurCard(
      padding: const EdgeInsets.fromLTRB(18, 18, 18, 15),
      child: Column(
        children: [
          Row(
            children: [
              Container(
                width: 58,
                height: 58,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  gradient: RadialGradient(
                    colors: [
                      aur.brass.withValues(alpha: 0.15),
                      aur.brass.withValues(alpha: 0.02),
                    ],
                  ),
                  border: Border.all(color: aur.brass.withValues(alpha: 0.24)),
                ),
                child: Icon(
                  _icon,
                  size: 25,
                  color: connected ? aur.brass : aur.inkMuted,
                ),
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      name,
                      style: AurType.serifText(context, size: 25, height: 1.05),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                    const SizedBox(height: 4),
                    Row(
                      children: [
                        Container(
                          width: 5,
                          height: 5,
                          decoration: BoxDecoration(
                            color: connected ? aur.success : aur.inkFaint,
                            shape: BoxShape.circle,
                          ),
                        ),
                        const SizedBox(width: 5),
                        Flexible(
                          child: Text(
                            connected ? '$_routeLabel  ·  CONNECTED' : '$_routeLabel  ·  FALLBACK',
                            style: AurType.label(
                              context,
                              size: 6.9,
                              letterSpacing: 1,
                              color: connected ? aur.success : aur.inkFaint,
                            ),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
              AurChip(
                label: tag,
                compact: true,
                color: checking
                    ? aur.inkMuted
                    : isNative
                        ? (connected ? aur.success : aur.inkMuted)
                        : aur.inkMuted,
              ),
            ],
          ),
          const SizedBox(height: 17),
          Divider(color: aur.hairline.withValues(alpha: 0.7), height: 1),
          const SizedBox(height: 14),
          Row(
            children: [
              _Metric(
                label: 'BATTERY',
                value: connected ? (battery == null ? '—' : '$battery%') : '—',
                icon: Icons.battery_5_bar_rounded,
              ),
              _Metric(
                label: 'LINK',
                value: connected ? codec : 'Built-in',
                icon: Icons.settings_input_component_rounded,
              ),
              _Metric(
                label: 'MIC ROUTE',
                value: inputRoute,
                icon: Icons.mic_none_rounded,
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _RawDeviceRow extends StatelessWidget {
  const _RawDeviceRow({required this.device});

  final Map device;

  @override
  Widget build(BuildContext context) {
    final aur = context.aur;
    final name = device['name']?.toString() ?? 'Unknown';
    final type = device['type']?.toString() ?? 'unknown';
    final id = device['id']?.toString() ?? '—';
    return Padding(
      padding: const EdgeInsets.only(bottom: 7),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 9),
        decoration: BoxDecoration(
          color: aur.surfaceHigh.withValues(alpha: 0.35),
          borderRadius: BorderRadius.circular(10),
          border: Border.all(color: aur.hairline.withValues(alpha: 0.65)),
        ),
        child: Row(
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    name,
                    style: AurType.sansStyle(context, size: 11.5, weight: FontWeight.w500),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    type.replaceAll('_', ' '),
                    style: AurType.monoStyle(context, size: 8.5, color: aur.inkFaint),
                  ),
                ],
              ),
            ),
            Text(
              'ID $id',
              style: AurType.monoStyle(context, size: 8, color: aur.inkFaint),
            ),
          ],
        ),
      ),
    );
  }
}

class _Metric extends StatelessWidget {
  const _Metric({required this.label, required this.value, required this.icon});
  final String label;
  final String value;
  final IconData icon;

  @override
  Widget build(BuildContext context) {
    final aur = context.aur;
    return Expanded(
      child: Column(
        children: [
          Icon(icon, size: 14, color: aur.inkFaint),
          const SizedBox(height: 5),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 4),
            child: Text(
              value,
              style: AurType.monoStyle(context, size: 9.3, color: aur.ink),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              textAlign: TextAlign.center,
            ),
          ),
          const SizedBox(height: 3),
          Text(label, style: AurType.label(context, size: 6.4, letterSpacing: 0.9)),
        ],
      ),
    );
  }
}

class _CapabilityRow extends StatelessWidget {
  const _CapabilityRow({
    required this.icon,
    required this.title,
    required this.caption,
    required this.supported,
    this.partial = false,
    this.last = false,
  });

  final IconData icon;
  final String title;
  final String caption;
  final bool supported;
  final bool partial;
  final bool last;

  @override
  Widget build(BuildContext context) {
    final aur = context.aur;
    final color = supported ? aur.success : (partial ? aur.brass : aur.inkFaint);
    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(15, 13, 15, 13),
          child: Row(
            children: [
              Icon(icon, size: 17, color: color),
              const SizedBox(width: 11),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(title, style: AurType.sansStyle(context, size: 12.5, weight: FontWeight.w500)),
                    const SizedBox(height: 2),
                    Text(caption, style: AurType.sansStyle(context, size: 9.5, color: aur.inkMuted)),
                  ],
                ),
              ),
              Text(
                supported ? 'AVAILABLE' : (partial ? 'BEST EFFORT' : 'NOT AVAILABLE'),
                style: AurType.label(
                  context,
                  size: 6.6,
                  letterSpacing: 0.8,
                  color: color,
                ),
              ),
            ],
          ),
        ),
        if (!last)
          Padding(
            padding: const EdgeInsets.only(left: 43),
            child: Divider(color: aur.hairline.withValues(alpha: 0.55), height: 1),
          ),
      ],
    );
  }
}

class _FaqRow extends StatelessWidget {
  const _FaqRow({required this.title, required this.onTap, this.last = false});
  final String title;
  final VoidCallback onTap;
  final bool last;

  @override
  Widget build(BuildContext context) {
    final aur = context.aur;
    return Column(
      children: [
        Material(
          color: Colors.transparent,
          child: InkWell(
            onTap: onTap,
            child: Padding(
              padding: const EdgeInsets.fromLTRB(15, 14, 12, 14),
              child: Row(
                children: [
                  Expanded(
                    child: Text(
                      title,
                      style: AurType.sansStyle(context, size: 12, color: aur.inkMuted, height: 1.4),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Icon(Icons.arrow_forward_rounded, size: 14, color: aur.inkFaint),
                ],
              ),
            ),
          ),
        ),
        if (!last)
          Padding(
            padding: const EdgeInsets.only(left: 15),
            child: Divider(color: aur.hairline.withValues(alpha: 0.55), height: 1),
          ),
      ],
    );
  }
}

class _Step extends StatelessWidget {
  const _Step({required this.number, required this.text});
  final String number;
  final String text;

  @override
  Widget build(BuildContext context) {
    final aur = context.aur;
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(number, style: AurType.monoStyle(context, size: 9, color: aur.brass)),
        const SizedBox(width: 9),
        Expanded(
          child: Text(
            text,
            style: AurType.sansStyle(context, size: 11.5, color: aur.inkMuted, height: 1.5),
          ),
        ),
      ],
    );
  }
}
