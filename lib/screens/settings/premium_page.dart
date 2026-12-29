import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:intl/intl.dart';

import 'package:bagan_pilgrimage/l10n/l10n.dart';
import 'package:bagan_pilgrimage/models/premium.dart';
import 'package:bagan_pilgrimage/screens/auth/signup_page.dart';
import 'package:bagan_pilgrimage/services/api_client.dart';
import 'package:bagan_pilgrimage/services/premium_service.dart';
import 'package:bagan_pilgrimage/theme/brand.dart';

/// Premium page: server-priced plan (admin can change the price and
/// free limits anytime — nothing here is hardcoded; the last fetched
/// config/status is cached for offline), Free vs Premium comparison,
/// the user's own status, and how manual/admin activation works
/// until a payment gateway exists.
class PremiumPage extends StatefulWidget {
  const PremiumPage({super.key});

  @override
  State<PremiumPage> createState() => _PremiumPageState();
}

class _PremiumPageState extends State<PremiumPage> {
  bool _loading = true;
  bool _stale = false;
  bool _redeeming = false;
  bool _sendingRequest = false;
  int _selectedMonths = 1;
  String _paymentMethod = 'KPAY';
  final _codeController = TextEditingController();
  final _payerPhoneController = TextEditingController();
  final _txnRefController = TextEditingController();

  @override
  void dispose() {
    _codeController.dispose();
    _payerPhoneController.dispose();
    _txnRefController.dispose();
    super.dispose();
  }

  Future<void> _redeem() async {
    final code = _codeController.text.trim();
    if (code.isEmpty || _redeeming) return;
    final l10n = context.l10n;
    setState(() => _redeeming = true);
    try {
      final status = await PremiumService.redeemCode(code);
      if (!mounted) return;
      _codeController.clear();
      setState(() {
        _redeeming = false;
        _stale = false;
      });
      final until = status.premiumUntil;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            until == null
                ? l10n.premiumStatusPremium
                : l10n.premiumRedeemSuccess(_formatDate(until)),
          ),
        ),
      );
    } on ApiException catch (error) {
      if (!mounted) return;
      setState(() => _redeeming = false);
      final message = switch (error.code) {
        'PACKAGE_CODE_USED' || 'PACKAGE_CODE_REVOKED' =>
          l10n.premiumRedeemUsed,
        'PACKAGE_CODE_INVALID' => l10n.premiumRedeemInvalid,
        _ => l10n.premiumRedeemError,
      };
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text(message)));
    } catch (_) {
      if (!mounted) return;
      setState(() => _redeeming = false);
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text(l10n.premiumRedeemError)));
    }
  }

  Future<void> _sendPurchaseRequest() async {
    if (_sendingRequest) return;
    final l10n = context.l10n;
    setState(() => _sendingRequest = true);
    try {
      await PremiumService.sendPurchaseRequest(
        months: _selectedMonths,
        paymentMethod: _paymentMethod,
        payerPhone: _payerPhoneController.text,
        transactionRef: _txnRefController.text,
      );
      if (!mounted) return;
      setState(() => _sendingRequest = false);
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text(l10n.premiumRequestSent)));
    } on ApiException catch (error) {
      if (!mounted) return;
      setState(() => _sendingRequest = false);
      // Already pending: refresh so the pending status + cancel
      // button show, and tell the user why nothing was sent.
      await PremiumService.refresh(force: true);
      if (!mounted) return;
      setState(() {});
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            error.code == 'PURCHASE_REQUEST_PENDING'
                ? l10n.premiumRequestPendingExists
                : l10n.premiumRequestError,
          ),
        ),
      );
    } catch (_) {
      if (!mounted) return;
      setState(() => _sendingRequest = false);
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text(l10n.premiumRequestError)));
    }
  }

  Future<void> _cancelPurchaseRequest(String id) async {
    if (_sendingRequest) return;
    setState(() => _sendingRequest = true);
    try {
      await PremiumService.cancelPurchaseRequest(id);
    } catch (_) {
      // Refresh below shows the real server state either way.
      await PremiumService.refresh(force: true);
    }
    if (!mounted) return;
    setState(() => _sendingRequest = false);
  }

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    // Cached price/status first so the page is useful offline and
    // never flashes a hardcoded price, then refresh from the server.
    await PremiumService.loadCached();
    if (mounted) setState(() => _loading = false);
    final fresh = await PremiumService.refresh(force: true);
    if (!mounted) return;
    setState(() {
      _loading = false;
      _stale = !fresh;
    });
  }

  String _formatDate(DateTime date) {
    final languageCode = Localizations.localeOf(context).languageCode;
    try {
      return DateFormat.yMMMd(languageCode).format(date);
    } catch (_) {
      return DateFormat('yyyy-MM-dd').format(date);
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final languageCode = Localizations.localeOf(context).languageCode;
    final config = PremiumService.config;
    final status = PremiumService.status;
    final loggedIn = ApiClient.instance.isLoggedIn;
    final isPremium = loggedIn && (status?.isActive ?? false);

    return Scaffold(
      backgroundColor: Brand.cream,
      appBar: AppBar(
        title: Text(l10n.premiumTitle),
        backgroundColor: Brand.cream,
      ),
      body: RefreshIndicator(
        onRefresh: _load,
        child: ListView(
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 32),
          children: [
            _HeroCard(
              priceLabel: config.formattedPrice(languageCode),
              body: l10n.premiumHeroBody,
              loading: _loading,
            ),
            const SizedBox(height: 16),
            if (!loggedIn)
              _InfoCard(
                icon: Icons.lock_outline,
                title: l10n.premiumTitle,
                body: l10n.premiumLoginPrompt,
                actionLabel: l10n.signIn,
                onAction: () => Navigator.of(context).push(
                  MaterialPageRoute(builder: (_) => const SignupPage()),
                ),
              )
            else
              _StatusCard(
                isPremium: isPremium,
                statusLabel: isPremium
                    ? l10n.premiumStatusPremium
                    : l10n.premiumStatusFree,
                untilLabel: isPremium && status?.premiumUntil != null
                    ? l10n.premiumUntil(_formatDate(status!.premiumUntil!))
                    : null,
                currentPlanLabel: l10n.premiumCurrentPlan,
              ),
            if (_stale) ...[
              const SizedBox(height: 12),
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Icon(
                    Icons.cloud_off_outlined,
                    size: 18,
                    color: Brand.terracotta,
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      l10n.premiumOfflineNote,
                      style: Theme.of(context).textTheme.bodySmall,
                    ),
                  ),
                ],
              ),
            ],
            const SizedBox(height: 20),
            _ComparisonCard(config: config, isPremium: isPremium),
            const SizedBox(height: 16),
            _PackagesCard(config: config, languageCode: languageCode),
            if (loggedIn) ...[
              const SizedBox(height: 16),
              _BuyCard(
                config: config,
                languageCode: languageCode,
                selectedMonths: _selectedMonths,
                paymentMethod: _paymentMethod,
                payerPhoneController: _payerPhoneController,
                txnRefController: _txnRefController,
                sending: _sendingRequest,
                request: status?.purchaseRequest,
                formatDate: _formatDate,
                onMonthsChanged: (months) =>
                    setState(() => _selectedMonths = months),
                onMethodChanged: (method) =>
                    setState(() => _paymentMethod = method),
                onSend: _sendPurchaseRequest,
                onCancel: _cancelPurchaseRequest,
              ),
            ],
            if (loggedIn) ...[
              const SizedBox(height: 16),
              _RedeemCard(
                controller: _codeController,
                redeeming: _redeeming,
                onRedeem: _redeem,
              ),
            ],
            const SizedBox(height: 12),
            Text(
              l10n.premiumPriceNote,
              style: Theme.of(context).textTheme.bodySmall?.copyWith(
                color: Theme.of(context).colorScheme.onSurfaceVariant,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _HeroCard extends StatelessWidget {
  const _HeroCard({
    required this.priceLabel,
    required this.body,
    required this.loading,
  });

  final String priceLabel;
  final String body;
  final bool loading;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(20),
        gradient: const LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [Brand.terracotta, Color(0xFF6E2A16)],
        ),
        boxShadow: [
          BoxShadow(
            color: Brand.terracotta.withValues(alpha: 0.28),
            blurRadius: 18,
            offset: const Offset(0, 8),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                padding: const EdgeInsets.all(10),
                decoration: BoxDecoration(
                  color: Brand.gold.withValues(alpha: 0.22),
                  shape: BoxShape.circle,
                ),
                child: const Icon(
                  Icons.workspace_premium,
                  color: Brand.gold,
                  size: 28,
                ),
              ),
              const SizedBox(width: 12),
              Text(
                context.l10n.premiumTitle,
                style: theme.textTheme.headlineSmall?.copyWith(
                  color: Colors.white,
                  fontWeight: FontWeight.w700,
                ),
              ),
              if (loading) ...[
                const Spacer(),
                const SizedBox(
                  width: 18,
                  height: 18,
                  child: CircularProgressIndicator(
                    strokeWidth: 2,
                    color: Brand.gold,
                  ),
                ),
              ],
            ],
          ),
          const SizedBox(height: 16),
          Text(
            priceLabel,
            style: theme.textTheme.headlineMedium?.copyWith(
              color: Brand.gold,
              fontWeight: FontWeight.w800,
            ),
          ),
          const SizedBox(height: 8),
          Text(
            body,
            style: theme.textTheme.bodyMedium?.copyWith(
              color: Colors.white.withValues(alpha: 0.92),
              height: 1.45,
            ),
          ),
        ],
      ),
    );
  }
}

class _StatusCard extends StatelessWidget {
  const _StatusCard({
    required this.isPremium,
    required this.statusLabel,
    required this.untilLabel,
    required this.currentPlanLabel,
  });

  final bool isPremium;
  final String statusLabel;
  final String? untilLabel;
  final String currentPlanLabel;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Card(
      elevation: 0,
      color: Colors.white,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(16),
        side: BorderSide(
          color: isPremium
              ? Brand.gold
              : theme.colorScheme.outlineVariant,
          width: isPremium ? 1.6 : 1,
        ),
      ),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Row(
          children: [
            Icon(
              isPremium
                  ? Icons.workspace_premium
                  : Icons.person_outline,
              color: Brand.terracotta,
              size: 28,
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    currentPlanLabel,
                    style: theme.textTheme.bodySmall?.copyWith(
                      color: theme.colorScheme.onSurfaceVariant,
                    ),
                  ),
                  Text(
                    statusLabel,
                    style: theme.textTheme.titleMedium?.copyWith(
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  if (untilLabel != null)
                    Text(untilLabel!, style: theme.textTheme.bodyMedium),
                ],
              ),
            ),
            if (isPremium)
              const Icon(Icons.check_circle, color: Brand.terracotta),
          ],
        ),
      ),
    );
  }
}

class _ComparisonCard extends StatelessWidget {
  const _ComparisonCard({required this.config, required this.isPremium});

  final PremiumConfig config;
  final bool isPremium;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final theme = Theme.of(context);
    final rows = <(String, String)>[
      (
        l10n.premiumFreePhotos(config.freePhotosPerTrip),
        l10n.premiumUnlimitedPhotos(config.premiumPhotosPerTrip),
      ),
      (
        l10n.premiumFreeVideos(config.freeVideosPerTrip),
        l10n.premiumUnlimitedVideos(config.premiumVideosPerTrip),
      ),
      (l10n.premiumStandardQuality, l10n.premiumHigherQuality),
    ];
    return Card(
      elevation: 0,
      color: Colors.white,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          children: [
            Row(
              children: [
                const SizedBox(width: 28),
                Expanded(
                  child: Text(
                    l10n.premiumFreePlan,
                    style: theme.textTheme.titleSmall?.copyWith(
                      fontWeight: FontWeight.w700,
                      color: theme.colorScheme.onSurfaceVariant,
                    ),
                  ),
                ),
                Expanded(
                  child: Row(
                    children: [
                      const Icon(
                        Icons.workspace_premium,
                        size: 18,
                        color: Brand.terracotta,
                      ),
                      const SizedBox(width: 4),
                      Flexible(
                        child: Text(
                          l10n.premiumPremiumPlan,
                          style: theme.textTheme.titleSmall?.copyWith(
                            fontWeight: FontWeight.w800,
                            color: Brand.terracotta,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
            const Divider(height: 24),
            for (var i = 0; i < rows.length; i++) ...[
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Icon(
                    isPremium
                        ? Icons.check_circle_outline
                        : Icons.remove_circle_outline,
                    size: 20,
                    color: Brand.terracotta,
                  ),
                  const SizedBox(width: 8),
                  Expanded(child: Text(rows[i].$1)),
                  Expanded(
                    child: Text(
                      rows[i].$2,
                      style: const TextStyle(fontWeight: FontWeight.w600),
                    ),
                  ),
                ],
              ),
              if (i != rows.length - 1) const SizedBox(height: 14),
            ],
          ],
        ),
      ),
    );
  }
}

class _PackagesCard extends StatelessWidget {
  const _PackagesCard({required this.config, required this.languageCode});

  final PremiumConfig config;
  final String languageCode;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final theme = Theme.of(context);
    return Card(
      elevation: 0,
      color: Colors.white,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              l10n.premiumPackagesTitle,
              style: theme.textTheme.titleMedium?.copyWith(
                fontWeight: FontWeight.w700,
              ),
            ),
            const SizedBox(height: 12),
            for (final months in const [1, 2, 3]) ...[
              Row(
                children: [
                  const Icon(
                    Icons.workspace_premium,
                    size: 20,
                    color: Brand.terracotta,
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Text(
                      months == 1
                          ? l10n.premiumPackageMonths(months)
                          : l10n.premiumPackageMonthsPlural(months),
                    ),
                  ),
                  Text(
                    config.formattedPackagePrice(months, languageCode),
                    style: const TextStyle(fontWeight: FontWeight.w800),
                  ),
                ],
              ),
              if (months != 3) const SizedBox(height: 12),
            ],
          ],
        ),
      ),
    );
  }
}


class _BuyCard extends StatelessWidget {
  const _BuyCard({
    required this.config,
    required this.languageCode,
    required this.selectedMonths,
    required this.paymentMethod,
    required this.payerPhoneController,
    required this.txnRefController,
    required this.sending,
    required this.request,
    required this.formatDate,
    required this.onMonthsChanged,
    required this.onMethodChanged,
    required this.onSend,
    required this.onCancel,
  });

  final PremiumConfig config;
  final String languageCode;
  final int selectedMonths;
  final String paymentMethod;
  final TextEditingController payerPhoneController;
  final TextEditingController txnRefController;
  final bool sending;
  final PremiumPurchaseRequest? request;
  final String Function(DateTime) formatDate;
  final ValueChanged<int> onMonthsChanged;
  final ValueChanged<String> onMethodChanged;
  final VoidCallback onSend;
  final ValueChanged<String> onCancel;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final theme = Theme.of(context);
    final phone = config.paymentPhone(paymentMethod);
    final methodLabel = paymentMethod == 'WAVEPAY' ? 'WavePay' : 'KPay';
    final pending = request?.isPending ?? false;
    String summary(PremiumPurchaseRequest r) =>
        '${r.months == 1 ? l10n.premiumPackageMonths(r.months) : l10n.premiumPackageMonthsPlural(r.months)}'
        ' · ${PremiumConfig.formatGrouped(r.priceMmk)} MMK · ${r.methodLabel}';
    return Card(
      elevation: 0,
      color: Colors.white,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              l10n.premiumBuyTitle,
              style: theme.textTheme.titleMedium?.copyWith(
                fontWeight: FontWeight.w700,
              ),
            ),
            const SizedBox(height: 8),
            Text(
              l10n.premiumBuyBody,
              style: theme.textTheme.bodyMedium?.copyWith(height: 1.5),
            ),
            if (request != null &&
                (request!.isPending ||
                    request!.isApproved ||
                    request!.isRejected)) ...[
              const SizedBox(height: 12),
              Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: Brand.cream,
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Icon(
                          request!.isApproved
                              ? Icons.check_circle
                              : request!.isRejected
                              ? Icons.cancel_outlined
                              : Icons.hourglass_top,
                          size: 20,
                          color: Brand.terracotta,
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Text(
                            request!.isApproved
                                ? l10n.premiumRequestApproved(
                                    request!.premiumUntil == null
                                        ? ''
                                        : formatDate(request!.premiumUntil!),
                                  )
                                : request!.isRejected
                                ? l10n.premiumRequestRejected
                                : l10n.premiumRequestPending(
                                    summary(request!),
                                  ),
                          ),
                        ),
                      ],
                    ),
                    if (pending) ...[
                      const SizedBox(height: 8),
                      TextButton(
                        onPressed: sending
                            ? null
                            : () => onCancel(request!.id),
                        child: Text(l10n.premiumCancelRequest),
                      ),
                    ],
                  ],
                ),
              ),
            ],
            const SizedBox(height: 16),
            Wrap(
              spacing: 8,
              children: [
                for (final months in const [1, 2, 3])
                  ChoiceChip(
                    label: Text(
                      '${months == 1 ? l10n.premiumPackageMonths(months) : l10n.premiumPackageMonthsPlural(months)}'
                      ' · ${config.formattedPackagePrice(months, languageCode)}',
                    ),
                    selected: selectedMonths == months,
                    onSelected: pending
                        ? null
                        : (_) => onMonthsChanged(months),
                  ),
              ],
            ),
            const SizedBox(height: 12),
            Wrap(
              spacing: 8,
              children: [
                for (final method in const ['KPAY', 'WAVEPAY'])
                  ChoiceChip(
                    label: Text(method == 'WAVEPAY' ? 'WavePay' : 'KPay'),
                    selected: paymentMethod == method,
                    onSelected: pending
                        ? null
                        : (_) => onMethodChanged(method),
                  ),
              ],
            ),
            const SizedBox(height: 12),
            Row(
              children: [
                const Icon(
                  Icons.phone_iphone,
                  size: 20,
                  color: Brand.terracotta,
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    l10n.premiumPayTo(methodLabel, phone),
                    style: const TextStyle(fontWeight: FontWeight.w700),
                  ),
                ),
                IconButton(
                  icon: const Icon(Icons.copy_outlined),
                  onPressed: () async {
                    await Clipboard.setData(ClipboardData(text: phone));
                    if (!context.mounted) return;
                    ScaffoldMessenger.of(context).showSnackBar(
                      SnackBar(content: Text(l10n.premiumPhoneCopied)),
                    );
                  },
                ),
              ],
            ),
            const SizedBox(height: 8),
            TextField(
              controller: payerPhoneController,
              enabled: !pending,
              keyboardType: TextInputType.phone,
              decoration: InputDecoration(
                labelText: l10n.premiumPayerPhone,
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(12),
                ),
              ),
            ),
            const SizedBox(height: 12),
            TextField(
              controller: txnRefController,
              enabled: !pending,
              decoration: InputDecoration(
                labelText: l10n.premiumTxnRef,
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(12),
                ),
              ),
            ),
            const SizedBox(height: 12),
            FilledButton.icon(
              onPressed: sending || pending ? null : onSend,
              style: FilledButton.styleFrom(
                backgroundColor: Brand.terracotta,
                foregroundColor: Colors.white,
              ),
              icon: sending
                  ? const SizedBox(
                      width: 18,
                      height: 18,
                      child: CircularProgressIndicator(
                        strokeWidth: 2,
                        color: Colors.white,
                      ),
                    )
                  : const Icon(Icons.send_outlined),
              label: Text(l10n.premiumSendRequest),
            ),
          ],
        ),
      ),
    );
  }
}

class _RedeemCard extends StatelessWidget {
  const _RedeemCard({
    required this.controller,
    required this.redeeming,
    required this.onRedeem,
  });

  final TextEditingController controller;
  final bool redeeming;
  final VoidCallback onRedeem;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final theme = Theme.of(context);
    return Card(
      elevation: 0,
      color: Colors.white,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              l10n.premiumRedeemTitle,
              style: theme.textTheme.titleMedium?.copyWith(
                fontWeight: FontWeight.w700,
              ),
            ),
            const SizedBox(height: 12),
            TextField(
              controller: controller,
              textCapitalization: TextCapitalization.characters,
              autocorrect: false,
              decoration: InputDecoration(
                hintText: l10n.premiumRedeemHint,
                prefixIcon: const Icon(Icons.confirmation_number_outlined),
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(12),
                ),
              ),
              onSubmitted: (_) => onRedeem(),
            ),
            const SizedBox(height: 12),
            FilledButton.icon(
              onPressed: redeeming ? null : onRedeem,
              style: FilledButton.styleFrom(
                backgroundColor: Brand.terracotta,
                foregroundColor: Colors.white,
              ),
              icon: redeeming
                  ? const SizedBox(
                      width: 18,
                      height: 18,
                      child: CircularProgressIndicator(
                        strokeWidth: 2,
                        color: Colors.white,
                      ),
                    )
                  : const Icon(Icons.workspace_premium),
              label: Text(l10n.premiumRedeemButton),
            ),
          ],
        ),
      ),
    );
  }
}

class _InfoCard extends StatelessWidget {
  const _InfoCard({
    required this.icon,
    required this.title,
    required this.body,
    this.actionLabel,
    this.onAction,
  });

  final IconData icon;
  final String title;
  final String body;
  final String? actionLabel;
  final VoidCallback? onAction;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Card(
      elevation: 0,
      color: Colors.white,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Icon(icon, color: Brand.terracotta),
                const SizedBox(width: 10),
                Expanded(
                  child: Text(
                    title,
                    style: theme.textTheme.titleMedium?.copyWith(
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 10),
            Text(body, style: theme.textTheme.bodyMedium?.copyWith(height: 1.5)),
            if (actionLabel != null && onAction != null) ...[
              const SizedBox(height: 14),
              FilledButton(
                onPressed: onAction,
                style: FilledButton.styleFrom(
                  backgroundColor: Brand.terracotta,
                  foregroundColor: Colors.white,
                ),
                child: Text(actionLabel!),
              ),
            ],
          ],
        ),
      ),
    );
  }
}
