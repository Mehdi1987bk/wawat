import 'package:flutter/material.dart';
import 'package:phosphor_flutter/phosphor_flutter.dart';

import '../../../presentation/resourses/theme_colors.dart';
import '../../flight/ui/flight_states.dart';
import '../../flight/ui/flight_tokens.dart';
import '../../flight/ui/flight_widgets.dart';
import '../../payments/card_checkout_screen.dart';
import '../data/esim_models.dart';
import '../esim_api.dart';
import '../esim_device.dart';
import '../esim_format.dart';
import '../esim_nav.dart';
import '../esim_text.dart';
import '../ui/esim_widgets.dart';
import 'esim_processing_screen.dart';
import 'esim_terms_screen.dart';

/// Экран 7 — заказ и оплата (и лист ошибки оплаты).
class EsimOrderScreen extends StatefulWidget {
  const EsimOrderScreen({
    super.key,
    required this.packageId,
    required this.destinationCode,
    required this.destinationName,
    required this.destType,
    this.flagEmoji,
    this.days,
  });

  final String packageId;
  final int? days;
  final String destinationCode;
  final String destinationName;
  final EsimDestType destType;
  final String? flagEmoji;

  @override
  State<EsimOrderScreen> createState() => _EsimOrderScreenState();
}

class _EsimOrderScreenState extends State<EsimOrderScreen> {
  final _api = EsimApi();

  bool _loading = true;
  EsimApiError? _error;
  EsimQuote? _quote;
  String? _promoCode;
  bool _paying = false;

  String? _deviceName;
  bool _deviceOk = false;

  @override
  void initState() {
    super.initState();
    _quoteNow();
    EsimDevice.supportsEsim().then((v) async {
      final name = await EsimDevice.marketingName();
      if (mounted) {
        setState(() {
          _deviceOk = v == true;
          _deviceName = name;
        });
      }
    });
  }

  Future<void> _quoteNow() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final q = await _api.quote(
        packageId: widget.packageId,
        days: widget.days,
        promoCode: _promoCode,
      );
      if (!mounted) return;
      setState(() {
        _quote = q;
        _loading = false;
      });
    } on EsimApiError catch (e) {
      if (!mounted) return;
      setState(() {
        _loading = false;
        _error = e;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final d = fDark(context);
    return Scaffold(
      backgroundColor: cScreen(d),
      appBar: AppBar(
        backgroundColor: cBar(d),
        elevation: 0,
        scrolledUnderElevation: 0,
        leading: IconButton(
          icon: Icon(PhosphorIconsBold.arrowLeft, color: cText(d)),
          onPressed: () => Navigator.of(context).maybePop(),
        ),
        title: Text(
          et('esim.order.title', 'Sifariş'),
          style: TextStyle(
            fontSize: 16,
            fontWeight: FontWeight.w700,
            color: cText(d),
          ),
        ),
      ),
      body: _loading
          ? const Padding(
              padding: EdgeInsets.all(16),
              child: FCardSkeleton(rows: 5),
            )
          : _error != null
              ? Center(child: EsimErrorView(error: _error!, onRetry: _quoteNow))
              : _content(d, _quote!),
      bottomNavigationBar:
          (!_loading && _error == null && _quote != null) ? _bottom(d, _quote!) : null,
    );
  }

  Widget _content(bool d, EsimQuote q) {
    final p = q.package;
    final op = p.operators.isNotEmpty ? p.operators.first : null;
    final sub = p.isDaily
        ? et('esim.daily.summary', ':volume / gün × :days gün',
            {'volume': p.dataLabel, 'days': '${q.days ?? widget.days ?? 1}'})
        : '${et('esim.package.days', ':count gün', {'count': '${p.durationDays}'})}'
            ' · ${op?.name ?? ''} ${p.network ?? ''}';
    final starts = p.validityStarts == 'installation'
        ? et('esim.info.installation', 'quraşdırılanda')
        : et('esim.info.first_connection', 'ilk qoşulmada');

    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 16, 16, 24),
      children: [
        _summaryCard(d, q, sub),
        const SizedBox(height: 14),
        FCard(
          child: Column(
            children: [
              FRow(et('esim.info.validity_starts', 'Müddət başlayır'),
                  value: starts),
              FRow(
                et('esim.order.install_within', 'Quraşdırmaq lazımdır'),
                value: et('esim.order.install_within_value', ':days gün ərzində',
                    {'days': '${p.installWithinDays}'}),
              ),
              FRow(
                et('esim.order.hotspot', 'Hotspot'),
                value: p.hotspot
                    ? et('esim.order.hotspot_yes', 'var')
                    : et('esim.order.hotspot_no', 'yoxdur'),
                last: true,
              ),
            ],
          ),
        ),
        if (_deviceOk && _deviceName != null) ...[
          const SizedBox(height: 12),
          _deviceLine(d),
        ],
        const SizedBox(height: 14),
        _paymentMethod(d),
        // Промокод скрыт — на eSIM промокодов не будет (2026-12-10).
        // const SizedBox(height: 14),
        // _promo(d, q),
        const SizedBox(height: 14),
        _terms(d),
      ],
    );
  }

  Widget _summaryCard(bool d, EsimQuote q, String sub) => FCard(
        child: Row(
          children: [
            EsimFlag(type: widget.destType, flagEmoji: widget.flagEmoji, size: 44),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    '${widget.destinationName} · ${q.package.dataLabel}',
                    style: TextStyle(
                      fontSize: 15,
                      fontWeight: FontWeight.w700,
                      color: cText(d),
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    sub,
                    style: TextStyle(
                      fontSize: 11.5,
                      fontWeight: FontWeight.w600,
                      color: cText3(d),
                    ),
                  ),
                ],
              ),
            ),
            Text(
              EsimFmt.money(q.amount.list, currency: q.amount.currency),
              style: TextStyle(
                fontSize: 15,
                fontWeight: FontWeight.w700,
                color: cText(d),
              ),
            ),
          ],
        ),
      );

  Widget _deviceLine(bool d) => Container(
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
          color: FT.okBg(d),
          borderRadius: FT.rCard,
          border: Border.all(color: FT.ok(d).withValues(alpha: .18)),
        ),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Icon(PhosphorIconsFill.checkCircle, size: 20, color: FT.ok(d)),
            const SizedBox(width: 10),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    et('esim.order.device_ok', ':device eSIM dəstəkləyir',
                        {'device': _deviceName ?? ''}),
                    style: TextStyle(
                      fontSize: 13,
                      fontWeight: FontWeight.w700,
                      color: cText(d),
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    et('esim.order.unlocked_note',
                        'Telefon operator tərəfindən kilidlənməməlidir'),
                    style: TextStyle(
                      fontSize: 11.5,
                      fontWeight: FontWeight.w600,
                      color: cText2(d),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      );

  Widget _paymentMethod(bool d) => Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          FSectionTitle(et('esim.order.payment_method', 'Ödəniş üsulu')),
          Container(
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              color: FT.brand50(d),
              borderRadius: FT.rField,
              border: Border.all(color: FT.brand),
            ),
            child: Row(
              children: [
                Icon(PhosphorIconsFill.creditCard,
                    size: 22, color: FT.brand600(d)),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        et('esim.order.card', 'Bank kartı'),
                        style: TextStyle(
                          fontSize: 13.5,
                          fontWeight: FontWeight.w700,
                          color: cText(d),
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        et('esim.order.card_brands', 'Visa · Mastercard'),
                        style: TextStyle(
                          fontSize: 11.5,
                          fontWeight: FontWeight.w600,
                          color: cText3(d),
                        ),
                      ),
                    ],
                  ),
                ),
                const FPickMark(selected: true),
              ],
            ),
          ),
        ],
      );

  // Пока не используется: блок промокода скрыт на экране заказа (2026-12-10).
  // ignore: unused_element
  Widget _promo(bool d, EsimQuote q) {
    final promo = q.promo;
    final applied = promo != null && promo.applicable;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Expanded(
              child: Text(
                et('esim.order.promo', 'Promokod'),
                style: TextStyle(
                  fontSize: 14,
                  fontWeight: FontWeight.w700,
                  color: cText(d),
                ),
              ),
            ),
            if (!applied)
              InkWell(
                onTap: _openPromo,
                child: Text(
                  et('esim.order.promo_add', 'Əlavə et'),
                  style: TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w700,
                    color: FT.brand600(d),
                  ),
                ),
              ),
          ],
        ),
        if (applied) ...[
          const SizedBox(height: 8),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
            decoration: BoxDecoration(
              color: FT.okBg(d),
              borderRadius: FT.rField,
              border: Border.all(color: FT.ok(d).withValues(alpha: .25)),
            ),
            child: Row(
              children: [
                Icon(PhosphorIconsFill.tag, size: 16, color: FT.ok(d)),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    '${promo.code} · ${et('esim.order.promo_applied', 'Endirim: −:amount', {
                          'amount':
                              EsimFmt.money(promo.discount, currency: q.amount.currency)
                        })}',
                    style: TextStyle(
                      fontSize: 12.5,
                      fontWeight: FontWeight.w700,
                      color: cText(d),
                    ),
                  ),
                ),
                InkWell(
                  onTap: () {
                    setState(() => _promoCode = null);
                    _quoteNow();
                  },
                  child: Text(
                    et('esim.order.promo_remove', 'Sil'),
                    style: TextStyle(
                      fontSize: 12.5,
                      fontWeight: FontWeight.w700,
                      color: FT.bad(d),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ],
      ],
    );
  }

  void _openPromo() {
    final controller = TextEditingController();
    String? reason;
    bool busy = false;
    showEsimSheet(
      context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setSheet) {
          final d = fDark(ctx);
          return Padding(
            padding: EdgeInsets.fromLTRB(20, 18, 20, 20),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  et('esim.order.promo', 'Promokod'),
                  style: TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.w700,
                    color: cText(d),
                  ),
                ),
                const SizedBox(height: 12),
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 14),
                  decoration: BoxDecoration(
                    color: cFill(d),
                    borderRadius: FT.rField,
                    border: Border.all(
                        color: reason != null ? FT.bad(d) : cLine(d)),
                  ),
                  child: TextField(
                    controller: controller,
                    autofocus: true,
                    textCapitalization: TextCapitalization.characters,
                    style: TextStyle(
                      fontSize: 15,
                      fontWeight: FontWeight.w700,
                      letterSpacing: .5,
                      color: cText(d),
                    ),
                    decoration: InputDecoration(
                      isDense: true,
                      border: InputBorder.none,
                      contentPadding: const EdgeInsets.symmetric(vertical: 14),
                      hintText:
                          et('esim.order.promo_placeholder', 'Promokodu yaz'),
                      hintStyle: TextStyle(
                        fontSize: 14,
                        fontWeight: FontWeight.w500,
                        color: cMuted(d),
                      ),
                    ),
                  ),
                ),
                if (reason != null) ...[
                  const SizedBox(height: 8),
                  Text(
                    _promoReasonText(reason!),
                    style: TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w600,
                      color: FT.bad(d),
                    ),
                  ),
                ],
                const SizedBox(height: 14),
                FPrimaryButton(
                  label: et('esim.order.promo_apply', 'Tətbiq et'),
                  loading: busy,
                  onTap: () async {
                    final code = controller.text.trim();
                    if (code.isEmpty) return;
                    setSheet(() {
                      busy = true;
                      reason = null;
                    });
                    try {
                      final q = await _api.quote(
                        packageId: widget.packageId,
                        days: widget.days,
                        promoCode: code,
                      );
                      final promo = q.promo;
                      if (promo != null && promo.applicable) {
                        if (!ctx.mounted) return;
                        Navigator.of(ctx).pop();
                        setState(() {
                          _promoCode = code;
                          _quote = q;
                        });
                      } else {
                        setSheet(() {
                          busy = false;
                          reason = promo?.reason ?? 'invalid';
                        });
                      }
                    } on EsimApiError catch (e) {
                      setSheet(() {
                        busy = false;
                        reason = e.isValidation ? 'invalid' : 'invalid';
                      });
                    }
                  },
                ),
              ],
            ),
          );
        },
      ),
    );
  }

  String _promoReasonText(String reason) => switch (reason) {
        'below_min_order' => et('esim.order.promo_reason.below_min_order',
            'Bu promokod üçün sifariş məbləği azdır.'),
        'currency_mismatch' => et('esim.order.promo_reason.currency_mismatch',
            'Bu promokod bu sifarişə uyğun deyil.'),
        'feature_disabled' => et('esim.order.promo_reason.feature_disabled',
            'Promokodlar hazırda qəbul olunmur.'),
        _ => et('esim.order.promo_reason.invalid',
            'Bu promokod etibarsızdır və ya vaxtı bitib.'),
      };

  Widget _terms(bool d) => Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            et('esim.order.no_refund_after_install',
                'eSIM-i quraşdırdıqdan sonra pul qaytarılmır.'),
            style: TextStyle(
              fontSize: 11.5,
              fontWeight: FontWeight.w600,
              height: 1.4,
              color: cMuted(d),
            ),
          ),
          const SizedBox(height: 4),
          InkWell(
            onTap: () => EsimNav.push(context, const EsimTermsScreen()),
            child: Text(
              et('esim.order.terms', 'eSIM satış şərtləri'),
              style: TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.w700,
                color: FT.brand600(d),
              ),
            ),
          ),
        ],
      );

  Widget _bottom(bool d, EsimQuote q) {
    final promo = q.promo;
    final discount = promo != null && promo.applicable;
    return EsimBottomBar(
      above: Column(
        children: [
          if (discount)
            Padding(
              padding: const EdgeInsets.only(bottom: 6),
              child: Row(
                children: [
                  Text(
                    et('esim.order.discount', 'Endirim'),
                    style: TextStyle(
                      fontSize: 12.5,
                      fontWeight: FontWeight.w600,
                      color: cText3(d),
                    ),
                  ),
                  const Spacer(),
                  Text(
                    '−${EsimFmt.money(q.amount.discount, currency: q.amount.currency)}',
                    style: TextStyle(
                      fontSize: 13,
                      fontWeight: FontWeight.w700,
                      color: FT.ok(d),
                    ),
                  ),
                ],
              ),
            ),
          Row(
            children: [
              Text(
                et('esim.order.total', 'Cəmi'),
                style: TextStyle(
                  fontSize: 14,
                  fontWeight: FontWeight.w700,
                  color: cText(d),
                ),
              ),
              const Spacer(),
              Text(
                EsimFmt.money(q.amount.total, currency: q.amount.currency),
                style: TextStyle(
                  fontSize: 18,
                  fontWeight: FontWeight.w700,
                  color: cText(d),
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          EsimBottomNote(
            et('esim.order.pay_note',
                'Ödəniş manatla, Kapital Bank səhifəsində · ≈ :azn ₼',
                {'azn': q.amount.azn.toStringAsFixed(2)}),
          ),
        ],
      ),
      child: FPrimaryButton(
        label: et('esim.order.pay_card', 'Kartla ödə'),
        icon: PhosphorIconsBold.creditCard,
        loading: _paying,
        onTap: _pay,
      ),
    );
  }

  Future<void> _pay() async {
    setState(() => _paying = true);
    try {
      final order = await _api.createOrder(
        packageId: widget.packageId,
        days: widget.days,
        promoCode: _promoCode,
      );
      if (!mounted) return;
      await _handleOrder(order);
    } on EsimApiError catch (e) {
      if (!mounted) return;
      _showError(e);
    } finally {
      if (mounted) setState(() => _paying = false);
    }
  }

  Future<void> _handleOrder(EsimOrder order) async {
    final url = order.payment.checkoutUrl;
    // Бесплатный заказ (промокод 100 %) WebView не открывает (§9, п.2).
    if (order.status == 'pending_payment' && url != null && url.isNotEmpty) {
      final payResult = await Navigator.of(context).push<CardCheckoutResult>(
        MaterialPageRoute(
          builder: (_) => CardCheckoutScreen(
            checkoutUrl: url,
            title: et('esim.order.title', 'Sifariş'),
          ),
        ),
      );
      if (!mounted) return;
      // Закрыл окно оплаты, не заплатив (назад/крестик → abandoned) —
      // просто остаёмся на заказе, без экрана «готовится».
      if (payResult == null || payResult == CardCheckoutResult.abandoned) {
        return;
      }
      // Оплата отклонена — показываем ошибку оплаты, без «готовится».
      if (payResult == CardCheckoutResult.failed) {
        _showPaymentFailed(order.id);
        return;
      }
      // success / pending — оплата отправлена, идём на экран «готовится».
    }
    if (!mounted) return;
    // Решение об успехе — только по GET /esim/orders/{id} на экране 9.
    final result = await EsimNav.push<String>(
      context,
      EsimProcessingScreen(orderId: order.id),
    );
    if (!mounted) return;
    if (result == kEsimPaymentFailed) _showPaymentFailed(order.id);
  }

  void _showError(EsimApiError e) {
    final d = fDark(context);
    showEsimSheet(
      context,
      builder: (ctx) => Padding(
        padding: const EdgeInsets.fromLTRB(20, 20, 20, 20),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(PhosphorIconsFill.warningCircle, size: 40, color: FT.bad(d)),
            const SizedBox(height: 12),
            Text(
              e.message.isNotEmpty
                  ? e.message
                  : et('esim.provider_unavailable',
                      'Ödəniş hazırda mümkün deyil. Bir azdan yenidən cəhd et.'),
              textAlign: TextAlign.center,
              style: TextStyle(
                fontSize: 14,
                fontWeight: FontWeight.w600,
                height: 1.4,
                color: cText(d),
              ),
            ),
            const SizedBox(height: 16),
            SizedBox(
              width: double.infinity,
              child: FGhostButton(
                label: et('esim.close', 'Bağla'),
                onTap: () => Navigator.of(ctx).pop(),
              ),
            ),
          ],
        ),
      ),
    );
  }

  /// Лист ошибки оплаты (экран 11, последний пункт) + повторная оплата через
  /// `POST /esim/orders/{id}/pay`.
  void _showPaymentFailed(String orderId) {
    final d = fDark(context);
    bool busy = false;
    showEsimSheet(
      context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setSheet) => Padding(
          padding: const EdgeInsets.fromLTRB(20, 18, 20, 20),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(PhosphorIconsFill.warningCircle, size: 44, color: FT.bad(d)),
              const SizedBox(height: 12),
              Text(
                et('esim.payment_failed.title', 'Ödəniş alınmadı'),
                style: TextStyle(
                  fontSize: 16,
                  fontWeight: FontWeight.w700,
                  color: cText(d),
                ),
              ),
              const SizedBox(height: 6),
              Text(
                et('esim.payment_failed.body',
                    'Kartdan pul çıxılmadı. Yenidən cəhd et və ya başqa kart işlət.'),
                textAlign: TextAlign.center,
                style: TextStyle(
                  fontSize: 13,
                  fontWeight: FontWeight.w600,
                  height: 1.45,
                  color: cText2(d),
                ),
              ),
              const SizedBox(height: 16),
              SizedBox(
                width: double.infinity,
                child: FPrimaryButton(
                  label: et('esim.payment_failed.retry', 'Yenidən ödə'),
                  loading: busy,
                  onTap: () async {
                    setSheet(() => busy = true);
                    try {
                      final order = await _api.pay(orderId);
                      if (!ctx.mounted) return;
                      Navigator.of(ctx).pop();
                      await _handleOrder(order);
                    } on EsimApiError catch (e) {
                      setSheet(() => busy = false);
                      if (ctx.mounted) {
                        Navigator.of(ctx).pop();
                        _showError(e);
                      }
                    }
                  },
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
