import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../features/chat/chat_screen.dart';
import '../features/chat/history_screen.dart';
import '../features/device/device_screen.dart';
import '../features/device/diagnostics_screen.dart';
import '../features/home/home_screen.dart';
import '../features/memory/memory_edit_screen.dart';
import '../features/memory/memory_screen.dart';
import '../features/notes/note_editor_screen.dart';
import '../features/notes/note_recorder_screen.dart';
import '../features/onboarding/account_screen.dart';
import '../features/onboarding/permissions_screen.dart';
import '../features/onboarding/splash_screen.dart';
import '../features/onboarding/welcome_screen.dart';
import '../features/reminders/reminders_screen.dart';
import '../features/settings/personalization_screen.dart';
import '../features/settings/privacy_screen.dart';
import '../features/settings/settings_screen.dart';
import '../features/shell/app_shell.dart';
import '../features/sound/equalizer_screen.dart';
import '../features/sound/sound_screen.dart';
import '../features/subscription/subscription_screen.dart';
import '../features/subscription/usage_screen.dart';
import '../features/tools/briefing_screen.dart';
import '../features/tools/live_interpreter_screen.dart';
import '../features/vision/vision_screen.dart';
import '../features/tools/summary_screen.dart';
import '../features/tools/translate_screen.dart';
import '../features/voice/live_voice_session_screen.dart';
import '../features/voice/voice_session_screen.dart';
import '../shared/widgets/aur_background.dart';
import '../shared/widgets/aur_buttons.dart';
import 'theme/aur_colors.dart';
import 'theme/aur_type.dart';

GoRouter createAurelRouter() {
  return GoRouter(
    initialLocation: '/splash',
    debugLogDiagnostics: false,
    routes: [
      GoRoute(
        path: '/splash',
        builder: (context, state) => const SplashScreen(),
      ),
      GoRoute(
        path: '/welcome',
        builder: (context, state) => const WelcomeScreen(),
      ),
      GoRoute(
        path: '/account',
        builder: (context, state) => const AccountScreen(),
      ),
      GoRoute(
        path: '/permissions',
        builder: (context, state) => const PermissionsScreen(),
      ),
      StatefulShellRoute.indexedStack(
        builder: (context, state, navigationShell) =>
            AppShell(navigationShell: navigationShell),
        branches: [
          StatefulShellBranch(
            routes: [
              GoRoute(
                path: '/ai',
                builder: (context, state) => const HomeScreen(),
              ),
            ],
          ),
          StatefulShellBranch(
            routes: [
              GoRoute(
                path: '/memory',
                builder: (context, state) => const MemoryScreen(),
              ),
            ],
          ),
          StatefulShellBranch(
            routes: [
              GoRoute(
                path: '/sound',
                builder: (context, state) => const SoundScreen(),
              ),
            ],
          ),
          StatefulShellBranch(
            routes: [
              GoRoute(
                path: '/device',
                builder: (context, state) => const DeviceScreen(),
              ),
            ],
          ),
        ],
      ),
      GoRoute(
        path: '/eyes',
        builder: (context, state) => const VisionScreen(),
      ),
      GoRoute(
        path: '/live',
        builder: (context, state) => const LiveVoiceSessionScreen(),
      ),
      GoRoute(
        path: '/session',
        builder: (context, state) => const VoiceSessionScreen(),
      ),
      GoRoute(
        path: '/chat/:id',
        builder: (context, state) =>
            ChatScreen(conversationId: state.pathParameters['id']!),
      ),
      GoRoute(
        path: '/history',
        builder: (context, state) => const HistoryScreen(),
      ),
      GoRoute(
        path: '/memory/new',
        builder: (context, state) => const MemoryEditScreen(),
      ),
      GoRoute(
        path: '/memory/edit/:id',
        builder: (context, state) => const MemoryEditScreen(),
      ),
      GoRoute(
        path: '/notes/record',
        builder: (context, state) => const NoteRecorderScreen(),
      ),
      GoRoute(
        path: '/notes/:id/edit',
        builder: (context, state) => const NoteEditorScreen(),
      ),
      GoRoute(
        path: '/tools/translate',
        builder: (context, state) => const TranslateScreen(),
      ),
      GoRoute(
        path: '/tools/interpreter',
        builder: (context, state) => const LiveInterpreterScreen(),
      ),
      GoRoute(
        path: '/tools/summary',
        builder: (context, state) => const SummaryScreen(),
      ),
      GoRoute(
        path: '/tools/briefing',
        builder: (context, state) => const BriefingScreen(),
      ),
      GoRoute(
        path: '/sound/equalizer',
        builder: (context, state) => const EqualizerScreen(),
      ),
      GoRoute(
        path: '/device/diagnostics',
        builder: (context, state) => const DiagnosticsScreen(),
      ),
      GoRoute(
        path: '/settings',
        builder: (context, state) => const SettingsScreen(),
      ),
      GoRoute(
        path: '/settings/personalization',
        builder: (context, state) => const PersonalizationScreen(),
      ),
      GoRoute(
        path: '/settings/privacy',
        builder: (context, state) => const PrivacyScreen(),
      ),
      GoRoute(
        path: '/subscription',
        builder: (context, state) => const SubscriptionScreen(),
      ),
      GoRoute(path: '/usage', builder: (context, state) => const UsageScreen()),
      GoRoute(
        path: '/reminders',
        builder: (context, state) => const RemindersScreen(),
      ),
    ],
    errorBuilder: (context, state) =>
        _NotFoundPage(error: state.error?.toString()),
  );
}

class _NotFoundPage extends StatelessWidget {
  const _NotFoundPage({this.error});
  final String? error;

  @override
  Widget build(BuildContext context) {
    final aur = context.aur;
    return AurelScaffold(
      child: Column(
        children: [
          const AurTopBar(showBack: true),
          Expanded(
            child: Center(
              child: Padding(
                padding: const EdgeInsets.all(24),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(
                      Icons.explore_off_outlined,
                      size: 32,
                      color: aur.brass,
                    ),
                    const SizedBox(height: 18),
                    Text(
                      'A quiet dead end.',
                      textAlign: TextAlign.center,
                      style: AurType.display(context, size: 36, height: 1.02),
                    ),
                    const SizedBox(height: 10),
                    Text(
                      'That route doesn’t exist in this prototype.',
                      textAlign: TextAlign.center,
                      style: AurType.sansStyle(
                        context,
                        size: 12.5,
                        color: aur.inkMuted,
                      ),
                    ),
                    const SizedBox(height: 20),
                    AurButton(
                      label: 'Back to AUREL',
                      onTap: () => context.go('/ai'),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
