import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/foundation.dart' show kDebugMode;
import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:in_app_purchase/in_app_purchase.dart';
import 'package:provider/provider.dart';

import '../../app/theme/aur_colors.dart';
import '../../app/theme/aur_type.dart';
import '../../core/app_controller.dart';
import '../../core/aurel_api_client.dart';
import '../../core/billing_service.dart';
import '../../core/models.dart';
import '../../shared/widgets/aur_background.dart';
import '../../shared/widgets/aur_buttons.dart';
import '../../shared/widgets/aur_common.dart';

class SubscriptionScreen extends StatefulWidget {
  const SubscriptionScreen({super.key});

  @override
  State<SubscriptionScreen> createState() => _SubscriptionScreenState();
}

class _SubscriptionScreenState extends State<SubscriptionScreen> {
  bool _yearly = false;
  late final AppController _app;
  late final BillingService _billing;
  StreamSubscription<List<PurchaseDetails>>? _purchaseSub;
  List<ProductDetails> _products = const [];
  final Set<String> _verifying = {};
  bool _loadingBilling = true;
  bool _billingAvailable = false;
  bool _purchasing = false;
  String? _billingError;

  @override
  void initState() {
    super.initState();
    _app = context.read<AppController>();
    _billing = BillingService();
    _purchaseSub = _billing.purchaseStream.listen(_handlePurchases);
    WidgetsBinding.instance.addPostFrameCallback((_) => _loadBilling());
  }

  @override
  void dispose() {
    _purchaseSub?.cancel();
    super.dispose();
  }

  Future<void> _loadBilling() async {
    try {
      final api = await _app.apiForRequest();
      final config = await api.billingProducts();
      final ids = (config['products'] as List?)
              ?.map((value) => value.toString())
              .where((value) => value.isNotEmpty)
              .toList() ??
          const <String>[];
      if (ids.isNotEmpty) _billing.productIds = ids;
      if (config['ready'] != true) {
        if (!mounted) return;
        setState(() {
          _loadingBilling = false;
          _billingAvailable = false;
          _billingError =
              'Google Play verification is not configured on the backend yet. The debug activation below does not charge.';
        });
        return;
      }
      final available = await _billing.isAvailable();
      if (!mounted) return;
      if (!available) {
        setState(() {
          _loadingBilling = false;
          _billingAvailable = false;
          _billingError = 'Google Play Billing is not available on this build or device.';
        });
        return;
      }
      final products = await _billing.loadProducts();
      if (!mounted) return;
      setState(() {
        _loadingBilling = false;
        _products = products;
        _billingAvailable = products.isNotEmpty;
        _billingError = products.isEmpty
            ? 'No AI Plus products were found in Google Play. Check the Play Console product IDs.'
            : null;
      });
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _loadingBilling = false;
        _billingAvailable = false;
        _billingError = error is BillingException
            ? error.message
            : 'Could not load Google Play billing. Check the backend and Play Console setup.';
      });
    }
  }

  Future<void> _buy(bool yearly) async {
    if (_purchasing || !_billingAvailable) return;
    if (!_app.isSignedIn) {
      final go = await showAurConfirm(
        context: context,
        title: 'Sign in to subscribe',
        message:
            'AI Plus is tied to your AUREL account so it can be restored on another device. Sign in first, then return here.',
        confirmLabel: 'Sign in',
      );
      if (go && mounted) {
        context.push('/account?mode=signin&returnTo=/subscription');
      }
      return;
    }
    final productId = yearly ? 'aurel_plus_yearly' : 'aurel_plus_monthly';
    ProductDetails? product;
    for (final item in _products) {
      if (item.id == productId) {
        product = item;
        break;
      }
    }
    if (product == null) {
      showAurToast(
        context,
        'That Google Play product is not available yet.',
        icon: Icons.info_outline_rounded,
      );
      return;
    }
    setState(() {
      _purchasing = true;
      _billingError = null;
    });
    try {
      await _billing.buy(product);
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _purchasing = false;
        _billingError = error is BillingException
            ? error.message
            : 'The purchase could not be started.';
      });
    }
  }

  Future<void> _restore() async {
    if (_purchasing) return;
    if (!_app.isSignedIn) {
      final go = await showAurConfirm(
        context: context,
        title: 'Sign in to restore',
        message: 'Sign in to the account that bought AI Plus, then restore purchases.',
        confirmLabel: 'Sign in',
      );
      if (go && mounted) {
        context.push('/account?mode=signin&returnTo=/subscription');
      }
      return;
    }
    setState(() {
      _purchasing = true;
      _billingError = null;
    });
    try {
      await _billing.restore();
      if (mounted) {
        setState(() => _purchasing = false);
        showAurToast(
          context,
          'Checking Google Play for purchases…',
          icon: Icons.restore_rounded,
        );
      }
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _purchasing = false;
        _billingError = 'Could not restore purchases.';
      });
    }
  }

  Future<void> _handlePurchases(List<PurchaseDetails> purchases) async {
    for (final purchase in purchases) {
      if (purchase.status == PurchaseStatus.pending) {
        if (mounted) setState(() => _purchasing = true);
        continue;
      }
      if (purchase.status == PurchaseStatus.error) {
        if (mounted) {
          setState(() {
            _purchasing = false;
            _billingError = purchase.error?.message ?? 'Google Play returned an error.';
          });
        }
        continue;
      }
      if (purchase.status == PurchaseStatus.canceled) {
        if (mounted) setState(() => _purchasing = false);
        continue;
      }
      if (purchase.status == PurchaseStatus.purchased ||
          purchase.status == PurchaseStatus.restored) {
        await _verifyPurchase(purchase);
      }
    }
  }

  Future<void> _verifyPurchase(PurchaseDetails purchase) async {
    final token = purchase.verificationData.serverVerificationData;
    if (token.isEmpty || _verifying.contains(token)) return;
    _verifying.add(token);
    try {
      final api = await _app.apiForRequest();
      final usage = await api.verifyBilling(
        productId: purchase.productID,
        purchaseToken: token,
      );
      _app.applyAurelUsage(usage);
      await _billing.complete(purchase);
      if (mounted) {
        setState(() {
          _purchasing = false;
          _billingError = null;
        });
        showAurToast(
          context,
          'AI Plus is active',
          icon: Icons.auto_awesome_rounded,
        );
      }
    } catch (error) {
      if (mounted) {
        setState(() {
          _purchasing = false;
          _billingError = error is AurelApiException
              ? error.message
              : 'Google Play purchase could not be verified by the backend.';
        });
        showAurToast(
          context,
          _billingError!,
          icon: Icons.error_outline_rounded,
        );
      }
    } finally {
      _verifying.remove(token);
    }
  }

  Future<void> _activateDemo(AppController app) async {
    final confirmed = await showAurConfirm(
      context: context,
      title: 'Activate AI Plus for development?',
      message:
          'This is a local debug entitlement. No payment is taken. Use it only to test the higher allowance before Google Play billing is configured.',
      confirmLabel: 'Activate debug plan',
    );
    if (!confirmed || !mounted) return;
    app.activatePlus();
    await showAurSheet<void>(
      context: context,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                width: 38,
                height: 38,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: context.aur.brass.withValues(alpha: 0.13),
                ),
                child: Icon(Icons.auto_awesome_rounded, size: 18, color: context.aur.brass),
              ),
              const SizedBox(width: 11),
              Text('Debug AI Plus active', style: AurType.display(context, size: 28)),
            ],
          ),
          const SizedBox(height: 12),
          Text(
            'This is a local development entitlement only. It does not change your Google Play subscription. Basic earbud use never depends on this.',
            style: AurType.sansStyle(
              context,
              size: 12,
              color: context.aur.inkMuted,
              height: 1.6,
            ),
          ),
          const SizedBox(height: 18),
          AurButton(
            label: 'Explore AI Plus',
            onTap: () => Navigator.of(context).pop(),
            expand: true,
          ),
        ],
      ),
    );
  }

  Future<void> _manage(AppController app) async {
    await showAurSheet<void>(
      context: context,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text('Manage AI Plus', style: AurType.display(context, size: 30)),
          const SizedBox(height: 8),
          Text(
            'AI Plus is a Google Play subscription. Change or cancel it in the Play Store under Payments & subscriptions. AUREL keeps the plan active until the store confirms it has expired.',
            style: AurType.sansStyle(context, size: 12, color: context.aur.inkMuted, height: 1.6),
          ),
          const SizedBox(height: 18),
          AurButton(
            label: 'Refresh plan from backend',
            icon: Icons.refresh_rounded,
            onTap: () async {
              Navigator.of(context).pop();
              await app.syncUsage();
              if (!mounted) return;
              showAurToast(context, 'Plan refreshed', icon: Icons.check_rounded);
            },
            expand: true,
          ),
          if (kDebugMode) ...[
            const SizedBox(height: 10),
            AurButton(
              label: 'Cancel local debug plan',
              icon: Icons.cancel_outlined,
              style: AurButtonStyle.danger,
              onTap: () async {
                Navigator.of(context).pop();
                app.cancelPlus();
                showAurToast(
                  context,
                  'Local debug plan removed',
                  icon: Icons.check_rounded,
                );
              },
              expand: true,
            ),
          ],
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final app = context.watch<AppController>();
    final aur = context.aur;
    final isPlus = app.isPlus;
    final monthly = 199;
    final yearly = 1499;

    return AurelScaffold(
      child: Column(
        children: [
          AurTopBar(
            showBack: true,
            title: 'AI Plus',
            padding: const EdgeInsets.fromLTRB(20, 6, 20, 6),
            actions: [
              AurChip(
                label: _billingAvailable ? 'PLAY BILLING' : 'BILLING SETUP',
                compact: true,
                color: aur.inkMuted,
              ),
            ],
          ),
          Expanded(
            child: ListView(
              padding: const EdgeInsets.fromLTRB(20, 18, 20, 30),
              physics: const BouncingScrollPhysics(),
              children: [
                Text(
                  isPlus ? 'YOUR PLAN, ACTIVE' : 'MORE ROOM TO THINK',
                  style: AurType.label(context, letterSpacing: 1.8),
                ),
                const SizedBox(height: 12),
                Text(
                  isPlus ? 'AI Plus,\nwithout the leash.' : 'Go further,\nhear more.',
                  style: AurType.display(context, size: 43, height: 0.95),
                ),
                const SizedBox(height: 13),
                Text(
                  'A bigger voice allowance for the days you think out loud. Basic audio, pairing, calls and your saved memories stay free.',
                  style: AurType.sansStyle(context, size: 11.5, color: aur.inkMuted, height: 1.55),
                ),
                const SizedBox(height: 22),
                _PlusHero(
                  isPlus: isPlus,
                  yearly: _yearly,
                  monthlyPrice: monthly,
                  yearlyPrice: yearly,
                  onToggle: (value) => setState(() => _yearly = value),
                  onActivate: () => _buy(_yearly),
                  onManage: () => _manage(app),
                  purchasing: _purchasing,
                  billingAvailable: _billingAvailable,
                ),
                if (_loadingBilling) ...[
                  const SizedBox(height: 12),
                  const LinearProgressIndicator(minHeight: 2),
                ],
                if (_billingError != null) ...[
                  const SizedBox(height: 12),
                  AurInfoNote(
                    text: _billingError!,
                    icon: Icons.error_outline_rounded,
                    color: aur.danger,
                  ),
                ],
                if (kDebugMode && !_billingAvailable && !isPlus) ...[
                  const SizedBox(height: 10),
                  Center(
                    child: AurTextAction(
                      label: 'Development activation (no charge)',
                      icon: Icons.science_outlined,
                      onTap: () => _activateDemo(app),
                    ),
                  ),
                ],
                const SizedBox(height: 26),
                AurSectionLabel(
                  label: 'What changes',
                  trailing: Text(
                    'METERED, NOT UNLIMITED',
                    style: AurType.label(context, size: 6.7, letterSpacing: 1, color: aur.inkFaint),
                  ),
                ),
                _PlanComparison(plan: app.usage.plan),
                const SizedBox(height: 9),
                Center(
                  child: Text(
                    'Voice, text and transcription limits are enforced by the AUREL backend. AI Plus is sold through Google Play.',
                    textAlign: TextAlign.center,
                    style: AurType.sansStyle(context, size: 9, color: aur.inkFaint),
                  ),
                ),
                const SizedBox(height: 20),
                AurCard(
                  padding: const EdgeInsets.all(15),
                  color: aur.brass.withValues(alpha: 0.04),
                  borderColor: aur.brass.withValues(alpha: 0.16),
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Icon(Icons.headphones_rounded, size: 19, color: aur.brass),
                      const SizedBox(width: 11),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              'Your earbuds are never subscription-locked.',
                              style: AurType.sansStyle(context, size: 12, weight: FontWeight.w600),
                            ),
                            const SizedBox(height: 4),
                            Text(
                              'Pairing, music, calls and basic app screens keep working if AI Plus expires. Only AI allowances and premium AI workflows change.',
                              style: AurType.sansStyle(context, size: 10, color: aur.inkMuted, height: 1.5),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 18),
                if (isPlus) ...[
                  AurButton(
                    label: 'Manage plan',
                    icon: Icons.settings_outlined,
                    style: AurButtonStyle.secondary,
                    onTap: () => _manage(app),
                    expand: true,
                  ),
                  const SizedBox(height: 10),
                  AurButton(
                    label: 'View usage',
                    icon: Icons.insights_rounded,
                    onTap: () => context.push('/usage'),
                    expand: true,
                  ),
                ] else
                  AurButton(
                    label: _purchasing ? 'Checking Google Play…' : 'Restore purchases',
                    icon: Icons.restore_rounded,
                    style: AurButtonStyle.ghost,
                    onTap: _purchasing ? null : _restore,
                    expand: true,
                  ),
                const SizedBox(height: 18),
                Center(
                  child: Text(
                    'No countdowns. No fake scarcity. No “unlimited” promise.',
                    style: AurType.sansStyle(context, size: 9.5, color: aur.inkFaint),
                  ),
                ),
                const SizedBox(height: 8),
                Center(
                  child: GestureDetector(
                    onTap: () {
                      showAurSheet<void>(
                        context: context,
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text('How billing works', style: AurType.display(context, size: 30)),
                            const SizedBox(height: 10),
                            Text(
                              'AUREL sells AI Plus as a Google Play subscription. Google Play charges the account; the backend verifies the purchase token and expiry with the Android Publisher API before granting the higher allowance. Cancellation happens in the Play Store. Usage is metered server-side, and failed provider requests are not charged.',
                              style: AurType.sansStyle(
                                context,
                                size: 12.5,
                                color: context.aur.inkMuted,
                                height: 1.65,
                              ),
                            ),
                            const SizedBox(height: 18),
                            AurButton(
                              label: 'Close',
                              onTap: () => Navigator.of(context).pop(),
                              expand: true,
                            ),
                          ],
                        ),
                      );
                    },
                    child: Text(
                      'Read the billing notes',
                      style: AurType.sansStyle(
                        context,
                        size: 10.5,
                        color: aur.brassText,
                      ).copyWith(
                        decoration: TextDecoration.underline,
                        decorationColor: aur.brassText.withValues(alpha: 0.4),
                      ),
                    ),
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

class _PlusHero extends StatelessWidget {
  const _PlusHero({
    required this.isPlus,
    required this.yearly,
    required this.monthlyPrice,
    required this.yearlyPrice,
    required this.onToggle,
    required this.onActivate,
    required this.onManage,
    required this.purchasing,
    required this.billingAvailable,
  });

  final bool isPlus;
  final bool yearly;
  final int monthlyPrice;
  final int yearlyPrice;
  final ValueChanged<bool> onToggle;
  final VoidCallback onActivate;
  final VoidCallback onManage;
  final bool purchasing;
  final bool billingAvailable;

  @override
  Widget build(BuildContext context) {
    const ivory = Color(0xFFF3EFE6);
    const brass = Color(0xFFD9B873);
    const muted = Color(0xFF9C9688);
    return ClipRRect(
      borderRadius: BorderRadius.circular(26),
      child: Container(
        decoration: BoxDecoration(
          gradient: const LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: [Color(0xFF1A1710), Color(0xFF0C0B09)],
          ),
          border: Border.all(color: brass.withValues(alpha: 0.26)),
        ),
        child: Stack(
          children: [
            Positioned(
              right: -60,
              top: -80,
              child: CustomPaint(
                size: const Size(260, 260),
                painter: _PlusAuraPainter(color: brass),
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 20, 20, 20),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Text(
                        'AUREL  ·  AI PLUS',
                        style: AurType.label(context, size: 7.5, letterSpacing: 1.5, color: brass),
                      ),
                      const Spacer(),
                      if (isPlus)
                        Container(
                          padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 5),
                          decoration: BoxDecoration(
                            color: brass.withValues(alpha: 0.14),
                            borderRadius: BorderRadius.circular(999),
                            border: Border.all(color: brass.withValues(alpha: 0.24)),
                          ),
                          child: const Text(
                            'ACTIVE',
                            style: TextStyle(
                              fontFamily: 'PlexMono',
                              fontSize: 7,
                              letterSpacing: 1,
                              color: brass,
                            ),
                          ),
                        ),
                    ],
                  ),
                  const SizedBox(height: 18),
                  Text(
                    isPlus ? 'The longer\nconversation.' : 'More voice.\nMore room.',
                    style: const TextStyle(
                      fontFamily: 'InstrumentSerif',
                      fontSize: 38,
                      height: 0.98,
                      color: ivory,
                      letterSpacing: -0.3,
                    ),
                  ),
                  const SizedBox(height: 12),
                  const Text(
                    'Higher voice and text allowances, daily briefing previews, premium voices and deeper summaries.',
                    style: TextStyle(
                      fontFamily: 'PlexSans',
                      fontSize: 11.5,
                      height: 1.55,
                      color: muted,
                    ),
                  ),
                  const SizedBox(height: 20),
                  Container(
                    padding: const EdgeInsets.all(4),
                    decoration: BoxDecoration(
                      color: Colors.white.withValues(alpha: 0.055),
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(color: Colors.white.withValues(alpha: 0.07)),
                    ),
                    child: Row(
                      children: [
                        Expanded(
                          child: _BillingTab(
                            label: 'Monthly',
                            active: !yearly,
                            onTap: () => onToggle(false),
                          ),
                        ),
                        Expanded(
                          child: _BillingTab(
                            label: 'Yearly · save 37%',
                            active: yearly,
                            onTap: () => onToggle(true),
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 16),
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.end,
                    children: [
                      Text(
                        '₹${yearly ? yearlyPrice : monthlyPrice}',
                        style: const TextStyle(
                          fontFamily: 'InstrumentSerif',
                          fontSize: 48,
                          height: 0.9,
                          color: ivory,
                        ),
                      ),
                      const SizedBox(width: 5),
                      Padding(
                        padding: const EdgeInsets.only(bottom: 6),
                        child: Text(
                          yearly ? '/ year' : '/ month',
                          style: const TextStyle(
                            fontFamily: 'PlexSans',
                            fontSize: 11,
                            color: muted,
                          ),
                        ),
                      ),
                      const Spacer(),
                      if (yearly)
                        Text(
                          '₹${(yearlyPrice / 12).round()} / mo',
                          style: const TextStyle(
                            fontFamily: 'PlexMono',
                            fontSize: 9,
                            color: brass,
                          ),
                        ),
                    ],
                  ),
                  const SizedBox(height: 16),
                  AurButton(
                    label: isPlus
                        ? 'Manage plan'
                        : (billingAvailable ? 'Subscribe with Google Play' : 'Billing setup required'),
                    icon: isPlus ? Icons.settings_outlined : Icons.auto_awesome_rounded,
                    style: AurButtonStyle.accent,
                    loading: purchasing,
                    onTap: isPlus
                        ? onManage
                        : (billingAvailable ? onActivate : null),
                    expand: true,
                  ),
                  const SizedBox(height: 9),
                  Center(
                    child: Text(
                      billingAvailable
                          ? 'Google Play subscription · cancel anytime'
                          : 'Create the Play Console products and add the service account to enable purchases',
                      textAlign: TextAlign.center,
                      style: const TextStyle(
                        fontFamily: 'PlexSans',
                        fontSize: 8.5,
                        color: muted,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _BillingTab extends StatelessWidget {
  const _BillingTab({required this.label, required this.active, required this.onTap});
  final String label;
  final bool active;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 220),
        padding: const EdgeInsets.symmetric(vertical: 8),
        decoration: BoxDecoration(
          color: active ? const Color(0xFFD9B873) : Colors.transparent,
          borderRadius: BorderRadius.circular(9),
        ),
        child: Text(
          label,
          textAlign: TextAlign.center,
          style: TextStyle(
            fontFamily: 'PlexSans',
            fontSize: 10,
            fontWeight: active ? FontWeight.w600 : FontWeight.w400,
            color: active ? const Color(0xFF171208) : const Color(0xFF9C9688),
          ),
        ),
      ),
    );
  }
}

class _PlanComparison extends StatelessWidget {
  const _PlanComparison({required this.plan});
  final Plan plan;

  @override
  Widget build(BuildContext context) {
    final aur = context.aur;
    final rows = [
      ('Voice AI', '30 min / mo', '10 hours / mo'),
      ('Text messages', '50 / mo', '1,000 / mo'),
      ('Core memory', 'Included', 'Included'),
      ('Voice notes', 'Included', 'Included'),
      ('Premium voices', '—', 'Included'),
      ('Daily briefing', 'Preview', 'Phase 2 access'),
      ('Deeper summaries', '—', 'Included'),
    ];
    return AurCard(
      padding: EdgeInsets.zero,
      child: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(15, 12, 15, 10),
            child: Row(
              children: [
                Expanded(
                  child: Text('FEATURE', style: AurType.label(context, size: 6.7)),
                ),
                SizedBox(
                  width: 78,
                  child: Text(
                    'FREE',
                    textAlign: TextAlign.center,
                    style: AurType.label(context, size: 6.7, color: aur.inkMuted),
                  ),
                ),
                SizedBox(
                  width: 92,
                  child: Text(
                    'AI PLUS',
                    textAlign: TextAlign.center,
                    style: AurType.label(context, size: 6.7, color: aur.brass),
                  ),
                ),
              ],
            ),
          ),
          Divider(color: aur.hairline.withValues(alpha: 0.55), height: 1),
          ...rows.expand((row) {
            return [
              Padding(
                padding: const EdgeInsets.fromLTRB(15, 10, 15, 10),
                child: Row(
                  children: [
                    Expanded(
                      child: Text(
                        row.$1,
                        style: AurType.sansStyle(context, size: 10.5, color: aur.inkMuted),
                      ),
                    ),
                    SizedBox(
                      width: 78,
                      child: Text(
                        row.$2,
                        textAlign: TextAlign.center,
                        style: AurType.sansStyle(context, size: 9.5, color: aur.inkFaint),
                      ),
                    ),
                    SizedBox(
                      width: 92,
                      child: Text(
                        row.$3,
                        textAlign: TextAlign.center,
                        style: AurType.sansStyle(
                          context,
                          size: 9.5,
                          weight: FontWeight.w500,
                          color: aur.brassText,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              Divider(color: aur.hairline.withValues(alpha: 0.4), height: 1),
            ];
          }),
          Padding(
            padding: const EdgeInsets.fromLTRB(15, 10, 15, 12),
            child: Row(
              children: [
                Icon(
                  plan == Plan.plus ? Icons.check_circle_rounded : Icons.radio_button_unchecked_rounded,
                  size: 12,
                  color: plan == Plan.plus ? aur.brass : aur.inkFaint,
                ),
                const SizedBox(width: 6),
                Text(
                  plan == Plan.plus ? 'AI Plus active · verified by the backend' : 'You are on the free plan',
                  style: AurType.sansStyle(context, size: 9, color: aur.inkFaint),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _PlusAuraPainter extends CustomPainter {
  const _PlusAuraPainter({required this.color});
  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final center = Offset(size.width * 0.72, size.height * 0.24);
    for (var i = 0; i < 7; i++) {
      final paint = Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 0.8
        ..color = color.withValues(alpha: 0.09 - i * 0.008);
      canvas.drawCircle(center, 26.0 + i * 22, paint);
    }
    final glow = Paint()
      ..shader = RadialGradient(
        colors: [color.withValues(alpha: 0.14), color.withValues(alpha: 0)],
      ).createShader(Rect.fromCircle(center: center, radius: 120));
    canvas.drawCircle(center, 120, glow);
    for (var i = 0; i < 3; i++) {
      final angle = math.pi * 0.22 + i * math.pi * 0.18;
      final start = Offset(
        center.dx + math.cos(angle) * 72,
        center.dy + math.sin(angle) * 72,
      );
      final end = Offset(
        center.dx + math.cos(angle) * 82,
        center.dy + math.sin(angle) * 82,
      );
      canvas.drawLine(
        start,
        end,
        Paint()
          ..color = color.withValues(alpha: 0.5)
          ..strokeWidth = 1.2
          ..strokeCap = StrokeCap.round,
      );
    }
  }

  @override
  bool shouldRepaint(covariant _PlusAuraPainter oldDelegate) => oldDelegate.color != color;
}
