import 'package:flutter/material.dart';
import 'package:phosphor_flutter/phosphor_flutter.dart';

import '../../../presentation/resourses/theme_colors.dart';
import '../../flight/ui/flight_states.dart';
import '../../flight/ui/flight_tokens.dart';
import '../../flight/ui/flight_widgets.dart';
import '../../payments/card_checkout_screen.dart';
import '../data/esim_models.dart';
import '../esim_api.dart';
import '../esim_format.dart';
import '../esim_nav.dart';
import '../esim_text.dart';
import '../ui/esim_widgets.dart';
import 'esim_detail_screen.dart';
import 'esim_failed_screen.dart';

/// Экран 17 — пополнение eSIM. Пакеты как на экране 4; оплата как в §9, при
/// `ready` — тост и возврат на карточку eSIM.
class EsimTopupScreen extends StatefulWidget {
  const EsimTopupScreen({super.key, required this.esimId});

  final String esimId;

  @override
  State<EsimTopupScreen> createState() => _EsimTopupScreenState();
}

class _EsimTopupScreenState extends State<EsimTopupScreen> {
  final _api = EsimApi();

  bool _loading = true;
  EsimApiError? _error;
  EsimTopups? _data;

  String? _selectedId;
  int _days = 5;
  bool _paying = false;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final data = await _api.topups(widget.esimId);
      if (!mounted) return;
      setState(() {
        _data = data;
        _loading = false;
        _selectedId = data.packages.isNotEmpty ? data.packages.first.id : null;
        final mx = data.dailyMax > 0 ? data.dailyMax : 30;
        _days = mx < 5 ? mx : 5;
        if (_days < data.dailyMin) _days = data.dailyMin;
      });
    } on EsimApiError catch (e) {
      if (!mounted) return;
      setState(() {
        _loading = false;
        _error = e;
      });
    }
  }

  EsimPackage? get _selected {
    final list = _data?.packages ?? const [];
    for (final p in list) {
      if (p.id == _selectedId) return p;
    }
    return list.isEmpty ? null : list.first;
  }

  @override
  Widget build(BuildContext context) {
    final d = fDark(context);
    final data = _data;
    final title = data == null
        ? et('esim.topup.title', 'Paketi artır')
        : '${data.esim.destination.name} · ${data.esim.plan.dataLabel}';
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
          title,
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
              child: FListSkeleton(rows: 4),
            )
          : _error != null
              ? Center(child: EsimErrorView(error: _error!, onRetry: _load))
              : _content(d, data!),
      bottomNavigationBar:
          (!_loading && _error == null && _canPay) ? _bottom(d) : null,
    );
  }

  bool get _canPay =>
      (_data?.canTopUp ?? false) && (_data?.packages.isNotEmpty ?? false);

  Widget _content(bool d, EsimTopups data) {
    if (!data.canTopUp || data.packages.isEmpty) {
      return Center(
        child: FEmptyResult(
          icon: PhosphorIconsFill.simCard,
          title: et('esim.topup.empty',
              'Bu eSIM üçün hazırda əlavə paket yoxdur.'),
        ),
      );
    }
    final selected = _selected!;
    final daily = selected.isDaily;
    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 16, 16, 24),
      children: [
        Text(
          et('esim.topup.title', 'Paketi artır'),
          style: TextStyle(
            fontSize: 18,
            fontWeight: FontWeight.w700,
            color: cText(d),
          ),
        ),
        const SizedBox(height: 6),
        Text(
          et('esim.topup.body',
              'Bu eSIM-ə əlavə olunur. Yeni müddət ödənişdən sonra başlayır.'),
          style: TextStyle(
            fontSize: 12.5,
            fontWeight: FontWeight.w600,
            height: 1.45,
            color: cText2(d),
          ),
        ),
        const SizedBox(height: 16),
        for (final p in data.packages) ...[
          _packageRow(d, p, p.id == _selectedId,
              () => setState(() => _selectedId = p.id)),
          const SizedBox(height: 10),
        ],
        if (daily) ...[
          const SizedBox(height: 6),
          _daysCard(d, data, selected),
        ],
      ],
    );
  }

  Widget _packageRow(bool d, EsimPackage p, bool selected, VoidCallback onTap) =>
      FPickRow(
        selected: selected,
        onTap: onTap,
        child: Row(
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    p.isDaily
                        ? et('esim.daily.per_day', ':volume / gün',
                            {'volume': p.dataLabel})
                        : et('esim.topup.prefix', '+:volume',
                            {'volume': p.dataLabel}),
                    style: TextStyle(
                      fontSize: 17,
                      fontWeight: FontWeight.w700,
                      color: cText(d),
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    et('esim.package.days', ':count gün',
                        {'count': '${p.durationDays}'}),
                    style: TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w600,
                      color: cText3(d),
                    ),
                  ),
                ],
              ),
            ),
            Text(
              EsimFmt.money(p.price, currency: p.currency),
              style: TextStyle(
                fontSize: 16,
                fontWeight: FontWeight.w700,
                color: cText(d),
              ),
            ),
            const SizedBox(width: 12),
          ],
        ),
      );

  Widget _daysCard(bool d, EsimTopups data, EsimPackage p) {
    final min = data.dailyMin > 0 ? data.dailyMin : 1;
    final max = data.dailyMax > 0 ? data.dailyMax : 30;
    return FCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          FCardTitle(et('esim.topup.daily_extend', 'Gün əlavə et')),
          const SizedBox(height: 12),
          EsimStepper(
            value: _days.clamp(min, max),
            min: min,
            max: max,
            onChanged: (v) => setState(() => _days = v),
          ),
          const SizedBox(height: 12),
          Center(
            child: Text(
              et('esim.daily.summary', ':volume / gün × :days gün',
                  {'volume': p.dataLabel, 'days': '$_days'}),
              style: TextStyle(
                fontSize: 12.5,
                fontWeight: FontWeight.w600,
                color: cText3(d),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _bottom(bool d) {
    final p = _selected!;
    final daily = p.isDaily;
    final total = daily ? p.price * _days : p.price;
    return EsimBottomBar(
      child: FPrimaryButton(
        label: et('esim.topup.pay', ':price ödə',
            {'price': EsimFmt.money(total, currency: p.currency)}),
        icon: PhosphorIconsBold.creditCard,
        loading: _paying,
        onTap: _pay,
      ),
    );
  }

  Future<void> _pay() async {
    final p = _selected;
    if (p == null) return;
    setState(() => _paying = true);
    try {
      final order = await _api.createTopup(
        widget.esimId,
        packageId: p.id,
        days: p.isDaily ? _days : null,
      );
      if (!mounted) return;
      await _runPayment(order);
    } on EsimApiError catch (e) {
      if (!mounted) return;
      _toastError(e);
    } finally {
      if (mounted) setState(() => _paying = false);
    }
  }

  Future<void> _runPayment(EsimOrder order) async {
    final url = order.payment.checkoutUrl;
    if (order.status == 'pending_payment' && url != null && url.isNotEmpty) {
      final payResult = await Navigator.of(context).push<CardCheckoutResult>(
        MaterialPageRoute(
          builder: (_) => CardCheckoutScreen(
            checkoutUrl: url,
            title: et('esim.topup.title', 'Paketi artır'),
          ),
        ),
      );
      if (!mounted) return;
      // Закрыл окно оплаты, не заплатив (назад/крестик → abandoned) —
      // просто остаёмся на экране пополнения, без опроса/«готовится».
      if (payResult == null || payResult == CardCheckoutResult.abandoned) {
        return;
      }
      // Оплата отклонена — тост об ошибке, без опроса.
      if (payResult == CardCheckoutResult.failed) {
        _toastError(EsimApiError(
          status: null,
          code: null,
          message: et('esim.payment_failed.title', 'Ödəniş alınmadı'),
        ));
        return;
      }
      // success / pending — оплата отправлена, опрашиваем заказ.
    }
    if (!mounted) return;
    await _pollTopup(order.id);
  }

  /// Опрос заказа пополнения: при `ready` — тост и возврат на карточку eSIM.
  Future<void> _pollTopup(String orderId) async {
    _showProcessingDialog();
    final started = DateTime.now();
    while (mounted) {
      await Future<void>.delayed(const Duration(seconds: 2));
      if (!mounted) return;
      EsimOrder order;
      try {
        order = await _api.order(orderId);
      } on EsimApiError {
        if (DateTime.now().difference(started).inMinutes >= 5) break;
        continue;
      }
      if (!mounted) return;
      if (order.status == 'ready') {
        await _onTopupReady();
        return;
      }
      if (order.status == 'failed' ||
          (order.status == 'refunded' && order.failure != null)) {
        _dismissDialog();
        EsimNav.replace(context, EsimFailedScreen(order: order));
        return;
      }
      if (order.status == 'payment_failed') {
        _dismissDialog();
        _toastError(EsimApiError(
          status: null,
          code: null,
          message: et('esim.payment_failed.title', 'Ödəniş alınmadı'),
        ));
        return;
      }
      if (DateTime.now().difference(started).inMinutes >= 5) break;
    }
    _dismissDialog();
  }

  Future<void> _onTopupReady() async {
    String remaining = '';
    try {
      final fresh = await _api.myEsim(widget.esimId);
      remaining = EsimFmt.data(fresh.usage.remainingBytes);
    } on EsimApiError {
      // ignore
    }
    if (!mounted) return;
    _dismissDialog();
    fToast(
      context,
      '${et('esim.topup.done_title', 'Paket əlavə olundu')} · '
      '${et('esim.topup.done_body', 'İnternet yeniləndi: indi :remaining qalıb.', {
            'remaining': remaining
          })}',
    );
    EsimNav.replace(context, EsimDetailScreen(esimId: widget.esimId));
  }

  bool _dialogOpen = false;

  void _showProcessingDialog() {
    if (_dialogOpen) return;
    _dialogOpen = true;
    final d = fDark(context);
    showDialog<void>(
      context: context,
      barrierDismissible: false,
      builder: (_) => Dialog(
        backgroundColor: cCard(d),
        shape: RoundedRectangleBorder(borderRadius: FT.rCard),
        child: Padding(
          padding: const EdgeInsets.all(22),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const SizedBox(
                height: 34,
                width: 34,
                child: CircularProgressIndicator(
                  strokeWidth: 3,
                  valueColor: AlwaysStoppedAnimation(FT.brand),
                ),
              ),
              const SizedBox(height: 16),
              Text(
                et('esim.topup.processing', 'Paket əlavə olunur…'),
                style: TextStyle(
                  fontSize: 14,
                  fontWeight: FontWeight.w700,
                  color: cText(d),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  void _dismissDialog() {
    if (_dialogOpen && mounted) {
      Navigator.of(context, rootNavigator: true).pop();
      _dialogOpen = false;
    }
  }

  void _toastError(EsimApiError e) {
    fToast(
      context,
      e.message.isNotEmpty
          ? e.message
          : et('esim.provider_unavailable',
              'Ödəniş hazırda mümkün deyil. Bir azdan yenidən cəhd et.'),
    );
  }
}
