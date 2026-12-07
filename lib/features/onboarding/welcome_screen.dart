import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../../app/theme/aur_colors.dart';
import '../../app/theme/aur_type.dart';
import '../../shared/widgets/aur_background.dart';
import '../../shared/widgets/aur_buttons.dart';
import '../../shared/widgets/aur_common.dart';
import '../../shared/widgets/aur_orb.dart';
import '../../shared/widgets/aur_waveform.dart';

class WelcomeScreen extends StatefulWidget {
  const WelcomeScreen({super.key});

  @override
  State<WelcomeScreen> createState() => _WelcomeScreenState();
}

class _WelcomeScreenState extends State<WelcomeScreen> {
  final PageController _pageController = PageController();
  int _page = 0;

  @override
  void dispose() {
    _pageController.dispose();
    super.dispose();
  }

  void _advance() {
    if (_page == 2) {
      context.go('/account');
      return;
    }
    _pageController.nextPage(
      duration: const Duration(milliseconds: 420),
      curve: Curves.easeOutCubic,
    );
  }

  @override
  Widget build(BuildContext context) {
    final aur = context.aur;
    return AurelScaffold(
      child: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 10, 12, 0),
            child: Row(
              children: [
                const AurelLogo(size: 15),
                const Spacer(),
                TextButton(
                  onPressed: () => context.go('/account?mode=signin'),
                  style: TextButton.styleFrom(
                    foregroundColor: aur.inkMuted,
                    padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                  ),
                  child: Text(
                    'Sign in',
                    style: AurType.sansStyle(context, size: 12.5, color: aur.inkMuted),
                  ),
                ),
              ],
            ),
          ),
          Expanded(
            child: PageView(
              controller: _pageController,
              onPageChanged: (value) => setState(() => _page = value),
              children: const [
                _WelcomePage(
                  eyebrow: 'YOUR VOICE, FIRST',
                  title: 'Your AI,\nthrough your earbuds.',
                  description:
                      'Talk naturally. Hear answers. Stay in the moment — with the Bluetooth earbuds you already own.',
                  visual: _EarbudVisual(),
                ),
                _WelcomePage(
                  eyebrow: 'A REAL CONVERSATION',
                  title: 'Interrupt.\nRethink. Continue.',
                  description:
                      'Stop AUREL mid-sentence, ask a follow-up, and keep your hands free. It listens when you speak, and stops when you do.',
                  visual: _ConversationVisual(),
                ),
                _WelcomePage(
                  eyebrow: 'MEMORY, ON YOUR TERMS',
                  title: 'A memory\nyou control.',
                  description:
                      'Save what matters — and only what matters. Review, edit or delete every memory. AUREL never writes your life down without asking.',
                  visual: _MemoryVisual(),
                ),
              ],
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(24, 4, 24, 18),
            child: Column(
              children: [
                Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: List.generate(3, (i) {
                    return AnimatedContainer(
                      duration: const Duration(milliseconds: 260),
                      curve: Curves.easeOutCubic,
                      width: i == _page ? 24 : 6,
                      height: 6,
                      margin: const EdgeInsets.symmetric(horizontal: 3),
                      decoration: BoxDecoration(
                        color: i == _page ? aur.brass : aur.hairline,
                        borderRadius: BorderRadius.circular(4),
                      ),
                    );
                  }),
                ),
                const SizedBox(height: 20),
                AurButton(
                  label: _page == 2 ? 'Get started' : 'Continue',
                  trailingIcon: Icons.arrow_forward_rounded,
                  onTap: _advance,
                  expand: true,
                ),
                const SizedBox(height: 13),
                Text(
                  'Works with ordinary Bluetooth audio. No new earbuds required.',
                  textAlign: TextAlign.center,
                  style: AurType.sansStyle(context, size: 10.5, color: aur.inkFaint),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _WelcomePage extends StatelessWidget {
  const _WelcomePage({
    required this.eyebrow,
    required this.title,
    required this.description,
    required this.visual,
  });

  final String eyebrow;
  final String title;
  final String description;
  final Widget visual;

  @override
  Widget build(BuildContext context) {
    final aur = context.aur;
    return LayoutBuilder(
      builder: (context, constraints) {
        final visualHeight = (constraints.maxHeight * 0.46).clamp(210.0, 330.0);
        return SingleChildScrollView(
          physics: const ClampingScrollPhysics(),
          padding: const EdgeInsets.symmetric(horizontal: 26),
          child: ConstrainedBox(
            constraints: BoxConstraints(minHeight: constraints.maxHeight),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                SizedBox(
                  height: visualHeight,
                  child: Center(
                    child: FittedBox(
                      fit: BoxFit.scaleDown,
                      child: visual,
                    ),
                  ),
                ),
                const SizedBox(height: 18),
                Text(eyebrow, style: AurType.label(context, letterSpacing: 2.1)),
                const SizedBox(height: 14),
                Text(
                  title,
                  style: AurType.display(context, size: 46, height: 0.96),
                ),
                const SizedBox(height: 18),
                ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 340),
                  child: Text(
                    description,
                    style: AurType.sansStyle(
                      context,
                      size: 13.5,
                      color: aur.inkMuted,
                      height: 1.62,
                    ),
                  ),
                ),
                const SizedBox(height: 12),
              ],
            ),
          ),
        );
      },
    );
  }
}

class _EarbudVisual extends StatelessWidget {
  const _EarbudVisual();

  @override
  Widget build(BuildContext context) {
    final aur = context.aur;
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        const AurOrb(state: OrbState.idle, size: 194, label: 'Voice first'),
        const SizedBox(height: 14),
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 13, vertical: 8),
          decoration: BoxDecoration(
            color: aur.surface.withValues(alpha: 0.78),
            borderRadius: BorderRadius.circular(999),
            border: Border.all(color: aur.hairline),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(Icons.headphones_rounded, size: 13, color: aur.brass),
              const SizedBox(width: 7),
              Text(
                'AURA TWS',
                style: AurType.label(context, size: 8.5, color: aur.ink),
              ),
              const SizedBox(width: 8),
              Container(width: 1, height: 10, color: aur.hairline),
              const SizedBox(width: 8),
              Text(
                'CONNECTED',
                style: AurType.label(context, size: 8, color: aur.success),
              ),
            ],
          ),
        ),
      ],
    );
  }
}

class _ConversationVisual extends StatelessWidget {
  const _ConversationVisual();

  @override
  Widget build(BuildContext context) {
    final aur = context.aur;
    return SizedBox(
      width: 330,
      child: Stack(
        clipBehavior: Clip.none,
        children: [
          AurCard(
            padding: const EdgeInsets.all(15),
            color: aur.surface.withValues(alpha: 0.9),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Text('AUREL LIVE', style: AurType.label(context, size: 8.5, color: aur.brass)),
                    const Spacer(),
                    Container(
                      width: 7,
                      height: 7,
                      decoration: const BoxDecoration(color: Color(0xFFE37C6B), shape: BoxShape.circle),
                    ),
                    const SizedBox(width: 6),
                    Text('02:14', style: AurType.monoStyle(context, size: 9.5, color: aur.inkMuted)),
                  ],
                ),
                const SizedBox(height: 16),
                Align(
                  alignment: Alignment.centerRight,
                  child: _Bubble(
                    text: 'What should I focus on today?',
                    isUser: true,
                  ),
                ),
                const SizedBox(height: 9),
                const _Bubble(
                  text: 'One thing: finish the voice flow. Then stop and test it with someone.',
                  isUser: false,
                ),
                const SizedBox(height: 13),
                Row(
                  children: [
                    Container(
                      width: 26,
                      height: 26,
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        color: aur.brass.withValues(alpha: 0.12),
                        border: Border.all(color: aur.brass.withValues(alpha: 0.25)),
                      ),
                      child: Icon(Icons.mic_rounded, size: 13, color: aur.brass),
                    ),
                    const SizedBox(width: 9),
                    SizedBox(
                      width: 90,
                      child: AurWaveform(
                        height: 19,
                        barCount: 13,
                        barWidth: 2,
                        gap: 2.2,
                        color: aur.brass,
                        animate: true,
                        minHeightFactor: 0.2,
                        maxHeightFactor: 0.9,
                      ),
                    ),
                    const Spacer(),
                    Text(
                      'TAP TO INTERRUPT',
                      style: AurType.label(context, size: 7.4, color: aur.inkFaint, letterSpacing: 1.2),
                    ),
                  ],
                ),
              ],
            ),
          ),
          Positioned(
            right: -6,
            top: -13,
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
              decoration: BoxDecoration(
                color: aur.brass,
                borderRadius: BorderRadius.circular(999),
                boxShadow: [
                  BoxShadow(color: aur.brass.withValues(alpha: 0.25), blurRadius: 18),
                ],
              ),
              child: Text(
                'BARGE-IN READY',
                style: AurType.label(
                  context,
                  size: 7.2,
                  color: const Color(0xFF171208),
                  letterSpacing: 1.3,
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _Bubble extends StatelessWidget {
  const _Bubble({required this.text, required this.isUser});
  final String text;
  final bool isUser;

  @override
  Widget build(BuildContext context) {
    final aur = context.aur;
    return Container(
      constraints: const BoxConstraints(maxWidth: 240),
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 9),
      decoration: BoxDecoration(
        color: isUser ? aur.brass.withValues(alpha: 0.14) : aur.surfaceHigh.withValues(alpha: 0.72),
        borderRadius: BorderRadius.only(
          topLeft: const Radius.circular(13),
          topRight: const Radius.circular(13),
          bottomLeft: Radius.circular(isUser ? 13 : 4),
          bottomRight: Radius.circular(isUser ? 4 : 13),
        ),
        border: Border.all(
          color: isUser
              ? aur.brass.withValues(alpha: 0.18)
              : aur.hairline.withValues(alpha: 0.7),
        ),
      ),
      child: Text(
        text,
        style: AurType.sansStyle(
          context,
          size: 11.5,
          height: 1.45,
          color: isUser ? aur.brassText : aur.ink,
        ),
      ),
    );
  }
}

class _MemoryVisual extends StatelessWidget {
  const _MemoryVisual();

  @override
  Widget build(BuildContext context) {
    final aur = context.aur;
    return SizedBox(
      width: 326,
      child: Stack(
        alignment: Alignment.center,
        children: [
          Transform.rotate(
            angle: -0.045,
            child: Container(
              width: 300,
              height: 208,
              decoration: BoxDecoration(
                color: aur.surface.withValues(alpha: 0.4),
                borderRadius: BorderRadius.circular(22),
                border: Border.all(color: aur.hairline.withValues(alpha: 0.6)),
              ),
            ),
          ),
          Transform.rotate(
            angle: 0.025,
            child: AurCard(
              padding: const EdgeInsets.fromLTRB(18, 16, 18, 15),
              color: aur.surface.withValues(alpha: 0.96),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Container(
                        width: 29,
                        height: 29,
                        decoration: BoxDecoration(
                          color: aur.brass.withValues(alpha: 0.12),
                          borderRadius: BorderRadius.circular(9),
                        ),
                        child: Icon(Icons.lightbulb_outline_rounded, size: 15, color: aur.brass),
                      ),
                      const SizedBox(width: 10),
                      Text('IDEA  ·  SAVED BY YOU', style: AurType.label(context, size: 7.6)),
                      const Spacer(),
                      Icon(Icons.more_horiz_rounded, size: 17, color: aur.inkFaint),
                    ],
                  ),
                  const SizedBox(height: 15),
                  Text(
                    '“AUREL should feel like a quiet room you can talk in, not a chatbot with earbuds.”',
                    style: AurType.serifText(context, size: 22, height: 1.17),
                  ),
                  const SizedBox(height: 16),
                  Row(
                    children: [
                      Icon(Icons.lock_outline_rounded, size: 11, color: aur.inkFaint),
                      const SizedBox(width: 5),
                      Text('Editable. Deletable. Never inferred.',
                          style: AurType.sansStyle(context, size: 9, color: aur.inkFaint)),
                      const Spacer(),
                      Text('TODAY', style: AurType.label(context, size: 7.4, color: aur.inkFaint)),
                    ],
                  ),
                ],
              ),
            ),
          ),
          Positioned(
            bottom: -15,
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
              decoration: BoxDecoration(
                color: aur.bgSoft,
                borderRadius: BorderRadius.circular(999),
                border: Border.all(color: aur.hairline),
                boxShadow: [
                  BoxShadow(color: Colors.black.withValues(alpha: 0.25), blurRadius: 20, offset: const Offset(0, 8)),
                ],
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(Icons.verified_user_outlined, size: 12, color: aur.success),
                  const SizedBox(width: 7),
                  Text(
                    'MEMORY ON  ·  REVIEW BEFORE SAVING',
                    style: AurType.label(context, size: 7.6, color: aur.inkMuted),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}
