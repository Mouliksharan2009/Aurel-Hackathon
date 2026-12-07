import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:permission_handler/permission_handler.dart';
import 'package:provider/provider.dart';

import '../../app/theme/aur_colors.dart';
import '../../app/theme/aur_type.dart';
import '../../core/app_controller.dart';
import '../../shared/widgets/aur_background.dart';
import '../../shared/widgets/aur_buttons.dart';
import '../../shared/widgets/aur_common.dart';

class PermissionsScreen extends StatefulWidget {
  const PermissionsScreen({super.key});

  @override
  State<PermissionsScreen> createState() => _PermissionsScreenState();
}

class _PermissionsScreenState extends State<PermissionsScreen> {
  bool _requesting = false;

  Future<void> _finish({required bool guest, String? email}) async {
    final app = context.read<AppController>();
    app.completeOnboarding(guest: guest, email: email);
    if (mounted) context.go('/ai');
  }

  Future<void> _requestMicrophone({required bool guest, String? email}) async {
    setState(() => _requesting = true);
    var granted = true;
    if (!kIsWeb) {
      try {
        final status = await Permission.microphone.request();
        granted = status.isGranted;
        if (!granted && status.isPermanentlyDenied) {
          if (!mounted) return;
          setState(() => _requesting = false);
          final proceed = await showAurConfirm(
            context: context,
            title: 'Microphone is blocked',
            message:
                'You can still read and write with AUREL. To talk later, enable Microphone for AUREL in Android Settings.',
            confirmLabel: 'Continue with text',
          );
          if (proceed && mounted) {
            await _finish(guest: guest, email: email);
          }
          return;
        }
      } catch (_) {
        granted = false;
      }
    }
    if (!mounted) return;
    setState(() => _requesting = false);
    if (!granted) {
      final proceed = await showAurConfirm(
        context: context,
        title: 'No microphone yet',
        message:
            'Voice needs microphone access, but you can use text chat, memories, notes and sound settings without it. AUREL will ask again when you tap Talk.',
        confirmLabel: 'Continue with text',
      );
      if (!proceed || !mounted) return;
    }
    await _finish(guest: guest, email: email);
  }

  @override
  Widget build(BuildContext context) {
    final aur = context.aur;
    final params = GoRouterState.of(context).uri.queryParameters;
    final guest = params['guest'] != 'false';
    final email = params['email'];

    return AurelScaffold(
      child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(20, 6, 20, 30),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const AurTopBar(showBack: true, padding: EdgeInsets.zero),
            const SizedBox(height: 34),
            Text('PERMISSIONS, ON YOUR TERMS', style: AurType.label(context, letterSpacing: 2)),
            const SizedBox(height: 14),
            Text(
              'A few things,\nwhen you need them.',
              style: AurType.display(context, size: 46, height: 0.96),
            ),
            const SizedBox(height: 16),
            Text(
              'Nothing starts listening at launch. Each permission is requested only when the related feature needs it, and you can keep using AUREL without all of them.',
              style: AurType.sansStyle(context, size: 13, color: aur.inkMuted, height: 1.6),
            ),
            const SizedBox(height: 28),
            _PermissionCard(
              icon: Icons.mic_none_rounded,
              title: 'Microphone',
              status: 'NEEDED FOR VOICE',
              description:
                  'Lets AUREL hear you during a voice session or voice note. The mic is released as soon as a session ends.',
              accent: aur.brass,
            ),
            const SizedBox(height: 10),
            _PermissionCard(
              icon: Icons.visibility_outlined,
              title: 'Camera',
              status: 'ONLY FOR AUREL EYES',
              description:
                  'Used only when you open AUREL Eyes. Frames are processed on this phone and are not uploaded or stored.',
              accent: aur.brass,
            ),
            const SizedBox(height: 10),
            _PermissionCard(
              icon: Icons.bluetooth_rounded,
              title: 'Bluetooth audio',
              status: 'MANAGED BY ANDROID',
              description:
                  'AUREL reads the active audio route. Pairing stays in Android Settings. Location is not requested just to find your earbuds.',
              accent: aur.inkMuted,
            ),
            const SizedBox(height: 10),
            _PermissionCard(
              icon: Icons.notifications_none_rounded,
              title: 'Notifications',
              status: 'OPTIONAL · PHASE 2',
              description:
                  'Only for reminders, briefing readiness and session status. You can enable it later in Settings.',
              accent: aur.inkMuted,
            ),
            const SizedBox(height: 24),
            const AurInfoNote(
              text:
                  'AUREL treats earbud microphones as best-effort. Android decides the actual input route, so the app verifies it in Device → Audio diagnostics rather than assuming it.',
              icon: Icons.graphic_eq_rounded,
            ),
            const SizedBox(height: 26),
            AurButton(
              label: 'Allow microphone & continue',
              icon: Icons.mic_rounded,
              loading: _requesting,
              onTap: () => _requestMicrophone(guest: guest, email: email),
              expand: true,
            ),
            const SizedBox(height: 10),
            AurButton(
              label: 'Not now — continue with text',
              onTap: () => _finish(guest: guest, email: email),
              style: AurButtonStyle.ghost,
              expand: true,
            ),
            const SizedBox(height: 8),
            Center(
              child: Text(
                'You can change everything later in Settings.',
                style: AurType.sansStyle(context, size: 10.5, color: aur.inkFaint),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _PermissionCard extends StatelessWidget {
  const _PermissionCard({
    required this.icon,
    required this.title,
    required this.status,
    required this.description,
    required this.accent,
  });

  final IconData icon;
  final String title;
  final String status;
  final String description;
  final Color accent;

  @override
  Widget build(BuildContext context) {
    final aur = context.aur;
    return AurCard(
      padding: const EdgeInsets.all(16),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            width: 40,
            height: 40,
            decoration: BoxDecoration(
              color: accent.withValues(alpha: 0.08),
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: accent.withValues(alpha: 0.16)),
            ),
            child: Icon(icon, size: 19, color: accent),
          ),
          const SizedBox(width: 13),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        title,
                        style: AurType.sansStyle(context, size: 14, weight: FontWeight.w600),
                      ),
                    ),
                    Text(
                      status,
                      style: AurType.label(
                        context,
                        size: 7.3,
                        letterSpacing: 0.9,
                        color: accent == aur.brass ? aur.brass : aur.inkFaint,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 6),
                Text(
                  description,
                  style: AurType.sansStyle(
                    context,
                    size: 11.5,
                    color: aur.inkMuted,
                    height: 1.5,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
