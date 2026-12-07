import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';

import '../../app/theme/aur_colors.dart';
import '../../app/theme/aur_type.dart';
import '../../core/api_endpoint.dart';
import '../../core/app_controller.dart';
import '../../core/aurel_api_client.dart';
import '../../core/aurel_languages.dart';
import '../../shared/widgets/aur_background.dart';
import '../../shared/widgets/aur_buttons.dart';
import '../../shared/widgets/aur_common.dart';

class SettingsScreen extends StatelessWidget {
  const SettingsScreen({super.key});

  void _showInfo(BuildContext context, String title, String body) {
    showAurSheet<void>(
      context: context,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(title, style: AurType.display(context, size: 31, height: 1.04)),
          const SizedBox(height: 14),
          Text(
            body,
            style: AurType.sansStyle(
              context,
              size: 12.5,
              color: context.aur.inkMuted,
              height: 1.65,
            ),
          ),
          const SizedBox(height: 20),
          AurButton(
            label: 'Close',
            onTap: () => Navigator.of(context).pop(),
            expand: true,
          ),
        ],
      ),
    );
  }

  void _editName(BuildContext context) {
    final app = context.read<AppController>();
    final controller = TextEditingController(text: app.accountName);
    showAurSheet<void>(
      context: context,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text('Your name', style: AurType.display(context, size: 30)),
          const SizedBox(height: 8),
          Text(
            'Used only for the greeting in this prototype.',
            style: AurType.sansStyle(context, size: 11.5, color: context.aur.inkMuted),
          ),
          const SizedBox(height: 16),
          TextField(
            controller: controller,
            autofocus: true,
            style: AurType.sansStyle(context, size: 14),
            decoration: const InputDecoration(hintText: 'Display name'),
          ),
          const SizedBox(height: 16),
          AurButton(
            label: 'Save name',
            onTap: () {
              app.updateProfileName(controller.text);
              Navigator.of(context).pop();
            },
            expand: true,
          ),
        ],
      ),
    ).then((_) => controller.dispose());
  }

  void _editBackend(BuildContext context) {
    final app = context.read<AppController>();
    final controller = TextEditingController(text: app.apiBaseUrl);
    final backendStatus = ValueNotifier<String?>(null);
    showAurSheet<void>(
      context: context,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text('AUREL backend', style: AurType.display(context, size: 30)),
          const SizedBox(height: 8),
          Text(
            'Live voice, text chat, translation, summaries, briefings and Eyes '
            'answers all use this URL. Production uses the deployed HTTPS API; '
            'LAN IP and http://127.0.0.1:8000 with adb reverse are development-only.',
            style: AurType.sansStyle(
              context,
              size: 11.5,
              color: context.aur.inkMuted,
              height: 1.55,
            ),
          ),
          const SizedBox(height: 16),
          TextField(
            controller: controller,
            keyboardType: TextInputType.url,
            autocorrect: false,
            style: AurType.monoStyle(context, size: 12),
            decoration: const InputDecoration(hintText: 'https://api.yourdomain.com'),
          ),
          const SizedBox(height: 12),
          AurButton(
            label: 'Test connection',
            icon: Icons.wifi_tethering_rounded,
            style: AurButtonStyle.secondary,
            onTap: () => _testBackend(
              context,
              app,
              controller.text,
              backendStatus,
            ),
            expand: true,
          ),
          const SizedBox(height: 8),
          AurButton(
            label: 'Save backend URL',
            icon: Icons.check_rounded,
            onTap: () {
              final error = app.updateApiBaseUrl(controller.text);
              if (error != null) {
                backendStatus.value = error;
                return;
              }
              Navigator.of(context).pop();
              showAurToast(
                context,
                'Backend URL saved',
                icon: Icons.dns_outlined,
              );
            },
            expand: true,
          ),
          ValueListenableBuilder<String?>(
            valueListenable: backendStatus,
            builder: (context, value, _) {
              if (value == null || value.isEmpty) {
                return const SizedBox.shrink();
              }
              return Padding(
                padding: const EdgeInsets.only(top: 10),
                child: Text(
                  value,
                  style: AurType.sansStyle(
                    context,
                    size: 11,
                    color: value.startsWith('Backend reachable')
                        ? context.aur.success
                        : context.aur.danger,
                    height: 1.4,
                  ),
                ),
              );
            },
          ),
        ],
      ),
    ).then((_) {
      controller.dispose();
      backendStatus.dispose();
    });
  }

  Future<void> _testBackend(
    BuildContext context,
    AppController app,
    String raw,
    ValueNotifier<String?> status,
  ) async {
    final error = ApiEndpoint.validate(raw, requireHttps: kReleaseMode);
    if (error != null) {
      status.value = error;
      return;
    }
    status.value = 'Checking ${ApiEndpoint.normalize(raw)}…';
    try {
      final health = await AurelApiClient(
        baseUrl: ApiEndpoint.normalize(raw),
        deviceId: app.deviceId,
      ).health();
      final ready = health['ok'] == true;
      status.value = ready
          ? 'Backend reachable and ready'
          : 'Backend responded but is not fully ready';
    } on AurelApiException catch (error) {
      status.value = error.message;
    } catch (error) {
      status.value = 'Could not reach backend: $error';
    }
  }

  void _signIn(BuildContext context) {
    context.push('/account?mode=signin&returnTo=/settings');
  }

  Future<void> _signOut(BuildContext context) async {
    final app = context.read<AppController>();
    final confirmed = await showAurConfirm(
      context: context,
      title: 'Sign out of AUREL?',
      message:
          'Local notes and memories stay on this device. AI Plus stays with your account and can be restored after signing in again.',
      confirmLabel: 'Sign out',
    );
    if (!confirmed || !context.mounted) return;
    await app.signOut();
    if (!context.mounted) return;
    showAurToast(context, 'Signed out', icon: Icons.logout_rounded);
  }

  Future<void> _deleteAccount(BuildContext context) async {
    final confirmed = await showAurConfirm(
      context: context,
      title: 'Delete account and local data?',
      message:
          'This signs you out and removes your profile, memories, conversations, notes and reminders from this device. Server-side account and billing records are not deleted by this local action.',
      confirmLabel: 'Delete everything',
      danger: true,
    );
    if (!confirmed || !context.mounted) return;
    await context.read<AppController>().deleteAccount();
    if (context.mounted) context.go('/welcome');
  }

  @override
  Widget build(BuildContext context) {
    final app = context.watch<AppController>();
    final aur = context.aur;
    final isGuest = app.isGuest;
    final initial = app.accountName.trim().isEmpty ? 'A' : app.accountName.trim()[0].toUpperCase();

    return AurelScaffold(
      child: Column(
        children: [
          const AurTopBar(
            showBack: true,
            title: 'Settings',
            padding: EdgeInsets.fromLTRB(20, 6, 20, 6),
          ),
          Expanded(
            child: ListView(
              padding: const EdgeInsets.fromLTRB(20, 18, 20, 32),
              physics: const BouncingScrollPhysics(),
              children: [
                Text('YOUR SPACE', style: AurType.label(context, letterSpacing: 1.8)),
                const SizedBox(height: 12),
                Text('Make it\nyours.', style: AurType.display(context, size: 43, height: 0.95)),
                const SizedBox(height: 12),
                Text(
                  'Everything is changeable. Nothing about your personality or preferences is inferred in the background.',
                  style: AurType.sansStyle(context, size: 11.5, color: aur.inkMuted, height: 1.55),
                ),
                const SizedBox(height: 22),
                AurCard(
                  padding: const EdgeInsets.all(16),
                  child: Row(
                    children: [
                      Container(
                        width: 52,
                        height: 52,
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          gradient: LinearGradient(
                            colors: [aur.brassSoft, aur.brassDeep],
                            begin: Alignment.topLeft,
                            end: Alignment.bottomRight,
                          ),
                          border: Border.all(color: aur.brass.withValues(alpha: 0.35)),
                        ),
                        child: Center(
                          child: Text(
                            initial,
                            style: AurType.serifText(context, size: 24, color: const Color(0xFF171208)),
                          ),
                        ),
                      ),
                      const SizedBox(width: 13),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              app.accountName,
                              style: AurType.serifText(context, size: 23),
                            ),
                            const SizedBox(height: 3),
                            Text(
                              isGuest ? 'Guest profile · local only' : app.accountEmail,
                              style: AurType.sansStyle(context, size: 9.5, color: aur.inkMuted),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                            ),
                          ],
                        ),
                      ),
                      AurChip(
                        label: app.isPlus ? 'AI PLUS' : 'FREE',
                        compact: true,
                        color: app.isPlus ? aur.brass : aur.inkMuted,
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 24),
                _SettingsGroup(
                  label: 'Account',
                  children: [
                    AurSettingRow(
                      icon: Icons.badge_outlined,
                      title: 'Display name',
                      subtitle: app.accountName,
                      onTap: () => _editName(context),
                    ),
                    if (isGuest)
                      AurSettingRow(
                        icon: Icons.person_add_alt_1_outlined,
                        title: 'Sign in or create an account',
                        subtitle: 'Guest data is metered by this device only.',
                        onTap: () => _signIn(context),
                      )
                    else ...[
                      AurSettingRow(
                        icon: Icons.alternate_email_rounded,
                        title: 'Account email',
                        subtitle: app.accountEmail,
                        trailing: AurChip(label: 'SUPABASE', compact: true, color: aur.inkMuted),
                      ),
                      AurSettingRow(
                        icon: Icons.logout_rounded,
                        title: 'Sign out',
                        subtitle: 'Keep local data on this device',
                        onTap: () => _signOut(context),
                      ),
                    ],
                    AurSettingRow(
                      icon: Icons.workspace_premium_outlined,
                      title: 'Plan',
                      subtitle: app.isPlus ? 'AI Plus · active' : 'AUREL Free',
                      onTap: () => context.push('/subscription'),
                      showDivider: false,
                    ),
                  ],
                ),
                const SizedBox(height: 24),
                _SettingsGroup(
                  label: 'AI & voice',
                  children: [
                    AurSettingRow(
                      icon: Icons.tune_rounded,
                      title: 'Personalization',
                      subtitle: 'Voice, language, response style',
                      onTap: () => context.push('/settings/personalization'),
                    ),
                    AurSettingRow(
                      icon: Icons.translate_rounded,
                      title: 'Language',
                      subtitle: AurelLanguages.name(app.settings.language),
                      onTap: () => context.push('/settings/personalization'),
                    ),
                    AurSettingRow(
                      icon: Icons.record_voice_over_outlined,
                      title: 'AUREL’s voice',
                      subtitle: app.settings.voiceId == 'aurel'
                          ? 'Aurel · warm, unhurried'
                          : app.settings.voiceId == 'sage'
                              ? 'Sage · calm and precise'
                              : 'Nova · bright and clear',
                      onTap: () => context.push('/settings/personalization'),
                      showDivider: false,
                    ),
                  ],
                ),
                const SizedBox(height: 24),
                _SettingsGroup(
                  label: 'Memory & privacy',
                  children: [
                    AurSettingRow(
                      icon: Icons.bookmark_border_rounded,
                      title: 'Memory',
                      subtitle: app.settings.memoryEnabled
                          ? 'On · suggestions require your approval'
                          : 'Paused · no new memories will be written',
                      trailing: Switch(
                        value: app.settings.memoryEnabled,
                        onChanged: (value) => app.setMemoryEnabled(value),
                      ),
                    ),
                    AurSettingRow(
                      icon: Icons.privacy_tip_outlined,
                      title: 'Privacy & data',
                      subtitle: 'Retention, export and deletion',
                      onTap: () => context.push('/settings/privacy'),
                      showDivider: false,
                    ),
                  ],
                ),
                const SizedBox(height: 24),
                _SettingsGroup(
                  label: 'Experience',
                  children: [
                    AurSettingRow(
                      icon: Icons.notifications_none_rounded,
                      title: 'Notifications',
                      subtitle: 'Reminders, briefing readiness and status',
                      trailing: Switch(
                        value: app.settings.notificationsEnabled,
                        onChanged: (value) {
                          app.updateSettings(app.settings.copyWith(notificationsEnabled: value));
                          showAurToast(
                            context,
                            value
                                ? 'Preference saved · scheduling arrives in Phase 2'
                                : 'Notifications turned off',
                            icon: Icons.notifications_none_rounded,
                          );
                        },
                      ),
                    ),
                    AurSettingRow(
                      icon: Icons.dark_mode_outlined,
                      title: 'Dark appearance',
                      subtitle: 'Obsidian & brass',
                      trailing: Switch(
                        value: app.settings.darkMode,
                        onChanged: (_) => app.toggleTheme(),
                      ),
                    ),
                    AurSettingRow(
                      icon: Icons.notifications_active_outlined,
                      title: 'Reminders',
                      subtitle: 'Local preview list · Phase 2 full support',
                      onTap: () => context.push('/reminders'),
                      showDivider: false,
                    ),
                  ],
                ),
                const SizedBox(height: 24),
                _SettingsGroup(
                  label: 'Audio',
                  children: [
                    AurSettingRow(
                      icon: Icons.equalizer_rounded,
                      title: 'Sound profile',
                      subtitle: '${app.settings.soundProfile} · AUREL playback',
                      onTap: () => context.go('/sound'),
                    ),
                    AurSettingRow(
                      icon: Icons.headphones_outlined,
                      title: 'Device status',
                      subtitle: app.hasDevice ? app.device.name : 'Phone speaker',
                      onTap: () => context.go('/device'),
                    ),
                    AurSettingRow(
                      icon: Icons.troubleshoot_rounded,
                      title: 'Audio diagnostics',
                      subtitle: 'Check permission, input and output',
                      onTap: () => context.push('/device/diagnostics'),
                      showDivider: false,
                    ),
                  ],
                ),
                const SizedBox(height: 24),
                _SettingsGroup(
                  label: 'Plan & usage',
                  children: [
                    AurSettingRow(
                      icon: Icons.auto_awesome_rounded,
                      title: 'AI Plus',
                      subtitle: app.isPlus ? 'Active · managed by Google Play' : 'More voice, more room to think',
                      onTap: () => context.push('/subscription'),
                    ),
                    AurSettingRow(
                      icon: Icons.insights_rounded,
                      title: 'Usage',
                      subtitle: '${app.usage.voiceMinutesRemaining} min of voice left',
                      onTap: () => context.push('/usage'),
                      showDivider: false,
                    ),
                  ],
                ),
                const SizedBox(height: 24),
                _SettingsGroup(
                  label: 'Developer',
                  children: [
                    AurSettingRow(
                      icon: Icons.dns_outlined,
                      title: 'AUREL backend',
                      subtitle: app.apiConfigured
                          ? app.apiBaseUrl
                          : 'Not configured',
                      onTap: () => _editBackend(context),
                    ),
                    AurSettingRow(
                      icon: Icons.fingerprint_rounded,
                      title: 'Device ID',
                      subtitle: app.deviceId,
                      trailing: AurChip(label: 'DEV', compact: true, color: aur.inkMuted),
                      showDivider: false,
                    ),
                  ],
                ),
                const SizedBox(height: 24),
                _SettingsGroup(
                  label: 'About',
                  children: [
                    AurSettingRow(
                      icon: Icons.info_outline_rounded,
                      title: 'How this prototype works',
                      onTap: () => _showInfo(
                        context,
                        'A prototype, honestly.',
                        'AUREL is an audio-first companion for ordinary Bluetooth earbuds. Live voice, text chat, voice-note transcription, translation, summaries, briefings and read-aloud now use the AUREL backend with LiveKit, Sarvam and DeepSeek. Accounts use Supabase Auth and monthly usage is enforced server-side.\n\nConversations, memories and notes still live on this device; cloud sync is not enabled yet. Weather, calendar and news sources are not connected. The demo voice screen and the local chat fallback are clearly labelled.',
                      ),
                    ),
                    AurSettingRow(
                      icon: Icons.policy_outlined,
                      title: 'Privacy notes',
                      onTap: () => _showInfo(
                        context,
                        'Privacy, in plain language',
                        'Your memories, conversations and notes are stored on this device. Live voice audio goes to LiveKit and the configured AI providers while a session is active; the backend stores session duration and usage, not the raw call audio. Voice notes upload a short WAV for Sarvam transcription and delete it after you save or discard. Only the transcript is kept.\n\nNo provider key is embedded in the APK. A production build still needs TLS, platform secure storage for refresh tokens, retention controls, export/delete endpoints and scrubbed logs.',
                      ),
                    ),
                    AurSettingRow(
                      icon: Icons.description_outlined,
                      title: 'Terms',
                      onTap: () => _showInfo(
                        context,
                        'Prototype terms',
                        'This is a non-commercial product prototype created for evaluation. AI responses are generated by third-party providers and may be inaccurate. Google Play subscriptions are real purchases when billing is enabled; the backend verifies them before granting AI Plus.\n\nDo not rely on this build for emergencies, medical advice, navigation or any irreversible action. You can delete local data from Settings.',
                      ),
                    ),
                    AurSettingRow(
                      icon: Icons.science_outlined,
                      title: 'Reset demo data',
                      onTap: () async {
                        final confirmed = await showAurConfirm(
                          context: context,
                          title: 'Reset demo content?',
                          message:
                              'Restores the sample conversations, memories, notes, reminders, usage and settings. This removes anything you added.',
                          confirmLabel: 'Reset',
                          danger: true,
                        );
                        if (confirmed && context.mounted) {
                          app.resetDemoData();
                          showAurToast(context, 'Demo content restored', icon: Icons.restart_alt_rounded);
                        }
                      },
                    ),
                    AurSettingRow(
                      icon: Icons.waving_hand_outlined,
                      title: 'Replay welcome',
                      onTap: () {
                        app.replayOnboarding();
                        context.go('/welcome');
                      },
                      showDivider: false,
                    ),
                  ],
                ),
                const SizedBox(height: 24),
                _SettingsGroup(
                  label: 'Danger zone',
                  children: [
                    AurSettingRow(
                      icon: Icons.delete_forever_outlined,
                      title: 'Delete account & local data',
                      subtitle: 'Removes profile, memories, notes and history',
                      danger: true,
                      onTap: () => _deleteAccount(context),
                      showDivider: false,
                    ),
                  ],
                ),
                const SizedBox(height: 28),
                Center(
                  child: Text(
                    'AUREL 0.1.0  ·  PROTOTYPE\nNO BILLING  ·  NO LIVE AUDIO  ·  NO CLOUD',
                    textAlign: TextAlign.center,
                    style: AurType.label(context, size: 6.8, letterSpacing: 1.2, color: aur.inkFaint),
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

class _SettingsGroup extends StatelessWidget {
  const _SettingsGroup({required this.label, required this.children});
  final String label;
  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        AurSectionLabel(label: label),
        AurCard(padding: EdgeInsets.zero, child: Column(children: children)),
      ],
    );
  }
}
