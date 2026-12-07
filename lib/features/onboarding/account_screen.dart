import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';

import '../../app/theme/aur_colors.dart';
import '../../app/theme/aur_type.dart';
import '../../core/app_controller.dart';
import '../../core/aurel_api_client.dart';
import '../../shared/widgets/aur_background.dart';
import '../../shared/widgets/aur_buttons.dart';
import '../../shared/widgets/aur_common.dart';

class AccountScreen extends StatefulWidget {
  const AccountScreen({super.key});

  @override
  State<AccountScreen> createState() => _AccountScreenState();
}

class _AccountScreenState extends State<AccountScreen> {
  final _formKey = GlobalKey<FormState>();
  final _emailController = TextEditingController();
  final _passwordController = TextEditingController();
  final _confirmController = TextEditingController();
  bool _busy = false;
  bool _showPassword = false;
  String? _error;

  @override
  void dispose() {
    _emailController.dispose();
    _passwordController.dispose();
    _confirmController.dispose();
    super.dispose();
  }

  bool get _isSignIn =>
      GoRouterState.of(context).uri.queryParameters['mode'] == 'signin';

  Future<void> _submit() async {
    if (_busy) return;
    if (!(_formKey.currentState?.validate() ?? false)) return;
    final email = _emailController.text.trim().toLowerCase();
    final password = _passwordController.text;
    final app = context.read<AppController>();
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      final session = _isSignIn
          ? await app.signIn(email: email, password: password)
          : await app.signUp(email: email, password: password);
      if (!mounted) return;
      if (session.confirmationRequired) {
        setState(() => _busy = false);
        await showAurSheet<void>(
          context: context,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text('Check your email', style: AurType.display(context, size: 30)),
              const SizedBox(height: 10),
              Text(
                'Supabase sent a confirmation link to $email. Open it, then come back and choose Sign in. '
                'If you do not see it, check spam or ask the project owner to enable email auth correctly.',
                style: AurType.sansStyle(
                  context,
                  size: 12.5,
                  color: context.aur.inkMuted,
                  height: 1.6,
                ),
              ),
              const SizedBox(height: 18),
              AurButton(
                label: 'I have confirmed — sign in',
                onTap: () {
                  Navigator.of(context).pop();
                  context.pushReplacement('/account?mode=signin');
                },
                expand: true,
              ),
            ],
          ),
        );
        return;
      }
      if (session.accessToken.isEmpty) {
        throw AurelApiException('The auth backend did not return a session.');
      }
      if (!mounted) return;
      final returnTo = GoRouterState.of(context).uri.queryParameters['returnTo'];
      if (returnTo != null && returnTo.startsWith('/')) {
        context.go(returnTo);
      } else {
        context.push('/permissions?guest=false&email=${Uri.encodeComponent(email)}');
      }
    } on AurelApiException catch (error) {
      if (!mounted) return;
      setState(() {
        _busy = false;
        _error = error.message;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _busy = false;
        _error = 'Could not reach the AUREL backend. Start it and check the backend URL in Settings.';
      });
    }
  }

  void _continueAsGuest() {
    context.push('/permissions?guest=true');
  }

  @override
  Widget build(BuildContext context) {
    final aur = context.aur;
    final returnTo = GoRouterState.of(context).uri.queryParameters['returnTo'];
    final returnSuffix = returnTo == null
        ? ''
        : '&returnTo=${Uri.encodeComponent(returnTo)}';
    return AurelScaffold(
      child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(20, 6, 20, 30),
        child: Form(
          key: _formKey,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              AurTopBar(
                showBack: true,
                padding: EdgeInsets.zero,
                actions: [const AurelLogo(size: 13)],
              ),
              const SizedBox(height: 38),
              Text(
                _isSignIn ? 'WELCOME BACK' : 'YOUR SPACE',
                style: AurType.label(context, letterSpacing: 2.1),
              ),
              const SizedBox(height: 14),
              Text(
                _isSignIn ? 'Pick up\nwhere you left off.' : 'Make it\nyours.',
                style: AurType.display(context, size: 48, height: 0.96),
              ),
              const SizedBox(height: 16),
              Text(
                'AUREL keeps conversations, notes and approved memories together. Your account is handled by Supabase; the app never stores your password.',
                style: AurType.sansStyle(
                  context,
                  size: 13.5,
                  color: aur.inkMuted,
                  height: 1.6,
                ),
              ),
              const SizedBox(height: 28),
              Text('EMAIL', style: AurType.label(context)),
              const SizedBox(height: 8),
              TextFormField(
                controller: _emailController,
                keyboardType: TextInputType.emailAddress,
                autofillHints: const [AutofillHints.email],
                textInputAction: TextInputAction.next,
                style: AurType.sansStyle(context, size: 14),
                decoration: const InputDecoration(
                  hintText: 'you@example.com',
                  prefixIcon: Icon(Icons.alternate_email_rounded, size: 18),
                ),
                validator: (value) {
                  final email = value?.trim() ?? '';
                  if (email.isEmpty) return 'Enter an email to continue';
                  if (!RegExp(r'^[^@\s]+@[^@\s]+\.[^@\s]+$').hasMatch(email)) {
                    return 'That email doesn’t look complete';
                  }
                  return null;
                },
              ),
              const SizedBox(height: 14),
              Text('PASSWORD', style: AurType.label(context)),
              const SizedBox(height: 8),
              TextFormField(
                controller: _passwordController,
                obscureText: !_showPassword,
                autofillHints: _isSignIn
                    ? const [AutofillHints.password]
                    : const [AutofillHints.newPassword],
                textInputAction: _isSignIn ? TextInputAction.done : TextInputAction.next,
                onFieldSubmitted: (_) {
                  if (_isSignIn) _submit();
                },
                style: AurType.sansStyle(context, size: 14),
                decoration: InputDecoration(
                  hintText: 'At least 8 characters',
                  prefixIcon: const Icon(Icons.lock_outline_rounded, size: 18),
                  suffixIcon: IconButton(
                    tooltip: _showPassword ? 'Hide password' : 'Show password',
                    icon: Icon(
                      _showPassword ? Icons.visibility_off_outlined : Icons.visibility_outlined,
                      size: 18,
                    ),
                    onPressed: () => setState(() => _showPassword = !_showPassword),
                  ),
                ),
                validator: (value) {
                  if (value == null || value.isEmpty) return 'Enter your password';
                  if (!_isSignIn && value.length < 8) {
                    return 'Use at least 8 characters';
                  }
                  return null;
                },
              ),
              if (!_isSignIn) ...[
                const SizedBox(height: 14),
                Text('CONFIRM PASSWORD', style: AurType.label(context)),
                const SizedBox(height: 8),
                TextFormField(
                  controller: _confirmController,
                  obscureText: !_showPassword,
                  autofillHints: const [AutofillHints.newPassword],
                  textInputAction: TextInputAction.done,
                  onFieldSubmitted: (_) => _submit(),
                  style: AurType.sansStyle(context, size: 14),
                  decoration: const InputDecoration(
                    hintText: 'Repeat your password',
                    prefixIcon: Icon(Icons.lock_outline_rounded, size: 18),
                  ),
                  validator: (value) {
                    if (_isSignIn) return null;
                    if (value != _passwordController.text) {
                      return 'Passwords do not match';
                    }
                    return null;
                  },
                ),
              ],
              if (_error != null) ...[
                const SizedBox(height: 14),
                AurInfoNote(
                  text: _error!,
                  icon: Icons.error_outline_rounded,
                  color: aur.danger,
                ),
              ],
              const SizedBox(height: 20),
              AurButton(
                label: _isSignIn ? 'Sign in' : 'Create account',
                icon: Icons.arrow_forward_rounded,
                loading: _busy,
                onTap: _submit,
                expand: true,
              ),
              const SizedBox(height: 12),
              AurButton(
                label: 'Continue as guest',
                onTap: _continueAsGuest,
                style: AurButtonStyle.secondary,
                expand: true,
              ),
              const SizedBox(height: 12),
              Center(
                child: TextButton(
                  onPressed: _busy
                      ? null
                      : () => context.pushReplacement(
                            _isSignIn
                                ? '/account${returnTo == null ? '' : '?returnTo=${Uri.encodeComponent(returnTo)}'}'
                                : '/account?mode=signin$returnSuffix',
                          ),
                  child: Text(
                    _isSignIn
                        ? 'New to AUREL? Create an account'
                        : 'Already have an account? Sign in',
                    style: AurType.sansStyle(context, size: 11, color: aur.brassText),
                  ),
                ),
              ),
              const SizedBox(height: 8),
              InkWell(
                onTap: () {
                  showAurSheet<void>(
                    context: context,
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text('Guest mode', style: AurType.display(context, size: 30)),
                        const SizedBox(height: 10),
                        Text(
                          'Guest data stays on this device and is metered against this device. Create an account to sign in on other devices later. Cloud sync is not enabled yet, so local notes and memories stay local.',
                          style: AurType.sansStyle(
                            context,
                            size: 13,
                            color: aur.inkMuted,
                            height: 1.6,
                          ),
                        ),
                        const SizedBox(height: 18),
                        AurButton(
                          label: 'Got it',
                          onTap: () => Navigator.of(context).pop(),
                          expand: true,
                        ),
                      ],
                    ),
                  );
                },
                child: Padding(
                  padding: const EdgeInsets.symmetric(vertical: 8),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Icon(Icons.lock_outline_rounded, size: 13, color: aur.inkFaint),
                      const SizedBox(width: 6),
                      Text(
                        'Why guest mode?',
                        style: AurType.sansStyle(context, size: 11, color: aur.inkMuted),
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 20),
              const AurInfoNote(
                text:
                    'Microphone access is requested only when you start speaking — never during account setup.',
                icon: Icons.mic_none_rounded,
              ),
              const SizedBox(height: 22),
              Text(
                'By continuing you agree to the prototype terms and privacy notes. You can delete local data at any time from Settings.',
                textAlign: TextAlign.center,
                style: AurType.sansStyle(context, size: 10, color: aur.inkFaint, height: 1.5),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
