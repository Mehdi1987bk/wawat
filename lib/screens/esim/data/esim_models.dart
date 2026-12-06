import '../esim_format.dart';

// Безопасный разбор: сервер может прислать int там, где ждём double, и наоборот.
int _int(Object? v) => v is num ? v.toInt() : int.tryParse('$v') ?? 0;
int? _intN(Object? v) =>
    v == null ? null : (v is num ? v.toInt() : int.tryParse('$v'));
double _dbl(Object? v) => v is num ? v.toDouble() : double.tryParse('$v') ?? 0;
double? _dblN(Object? v) =>
    v == null ? null : (v is num ? v.toDouble() : double.tryParse('$v'));
String _str(Object? v) => v?.toString() ?? '';
String? _strN(Object? v) {
  final s = v?.toString();
  return (s == null || s.isEmpty) ? null : s;
}

bool _bool(Object? v) => v == true || v == 1 || v == '1' || v == 'true';

List<T> _list<T>(Object? v, T Function(Map<String, dynamic>) f) =>
    v is List
        ? v.whereType<Map>().map((e) => f(e.cast<String, dynamic>())).toList()
        : const [];

/// Тип направления: страна, регион или весь мир.
enum EsimDestType { country, region, global }

EsimDestType _destType(Object? v) => switch (_str(v)) {
      'region' => EsimDestType.region,
      'global' => EsimDestType.global,
      _ => EsimDestType.country,
    };

/// §3 — включён ли магазин и его параметры.
class EsimConfig {
  const EsimConfig({
    required this.enabled,
    required this.currency,
    required this.aznRate,
    required this.dailyMin,
    required this.dailyMax,
    required this.lowDataPercent,
    required this.mockPayments,
    required this.iosOneTapMinVersion,
    required this.termsPage,
    required this.supportEmail,
  });

  final bool enabled;
  final String currency;
  final double aznRate;
  final int dailyMin;
  final int dailyMax;
  final int lowDataPercent;
  final bool mockPayments;
  final String iosOneTapMinVersion;
  final String? termsPage;
  final String? supportEmail;

  factory EsimConfig.fromJson(Map<String, dynamic> j) {
    final days = (j['daily_days'] as Map?)?.cast<String, dynamic>() ?? const {};
    return EsimConfig(
      enabled: _bool(j['enabled']),
      currency: _str(j['currency']).isEmpty ? 'USD' : _str(j['currency']),
      aznRate: _dbl(j['azn_rate']),
      dailyMin: _int(days['min']),
      dailyMax: _int(days['max']) == 0 ? 30 : _int(days['max']),
      lowDataPercent: _int(j['low_data_percent']) == 0
          ? 90
          : _int(j['low_data_percent']),
      mockPayments: _bool(j['mock_payments']),
      iosOneTapMinVersion: _str(j['ios_one_tap_min_version']).isEmpty
          ? '17.4'
          : _str(j['ios_one_tap_min_version']),
      termsPage: _strN(j['terms_page']),
      supportEmail: _strN(j['support_email']),
    );
  }
}

/// Оператор сети: имя и поколение (`5G`).
class EsimOperator {
  const EsimOperator({required this.name, required this.network});
  final String name;
  final String? network;
  factory EsimOperator.fromJson(Map<String, dynamic> j) =>
      EsimOperator(name: _str(j['name']), network: _strN(j['network']));
}

/// §7.1 — строка списка направлений.
class EsimDestination {
  const EsimDestination({
    required this.code,
    required this.type,
    required this.name,
    required this.flagEmoji,
    required this.countryCount,
    required this.available,
    required this.minPrice,
    required this.currency,
    required this.packageCount,
    required this.dailyPackageCount,
    required this.network,
    required this.operators,
    required this.popular,
  });

  final String code;
  final EsimDestType type;
  final String name;
  final String? flagEmoji;
  final int countryCount;
  final bool available;
  final double? minPrice;
  final String currency;
  final int packageCount;
  final int dailyPackageCount;
  final String? network;
  final String? operators;
  final bool popular;

  factory EsimDestination.fromJson(Map<String, dynamic> j) => EsimDestination(
        code: _str(j['code']),
        type: _destType(j['type']),
        name: _str(j['name']),
        flagEmoji: _strN(j['flag_emoji']),
        countryCount: _int(j['country_count']),
        available: j['available'] == null ? true : _bool(j['available']),
        minPrice: _dblN(j['min_price']),
        currency: _str(j['currency']).isEmpty ? 'USD' : _str(j['currency']),
        packageCount: _int(j['package_count']),
        dailyPackageCount: _int(j['daily_package_count']),
        network: _strN(j['network']),
        operators: _strN(j['operators']),
        popular: _bool(j['popular']),
      );
}

/// Суточный лимит посуточного пакета.
class EsimDailyLimit {
  const EsimDailyLimit({required this.limit, required this.throttleSpeed});
  final String limit; // throttle | cutoff | unlimited
  final String? throttleSpeed;
  factory EsimDailyLimit.fromJson(Map<String, dynamic> j) => EsimDailyLimit(
        limit: _str(j['limit']),
        throttleSpeed: _strN(j['throttle_speed']),
      );
}

/// §7.2 — пакет страны/региона.
class EsimPackage {
  const EsimPackage({
    required this.id,
    required this.type,
    required this.dataBytes,
    required this.dataLabel,
    required this.durationDays,
    required this.price,
    required this.currency,
    required this.pricePerGb,
    required this.badge,
    required this.daily,
    required this.network,
    required this.speed,
    required this.operators,
    required this.topUp,
    required this.validityStarts,
    required this.installWithinDays,
    required this.hotspot,
  });

  final String id;
  final String type; // standard | daily
  final int dataBytes;
  final String dataLabel;
  final int durationDays;
  final double price;
  final String currency;
  final double? pricePerGb;
  final String? badge; // popular | best_value | null
  final EsimDailyLimit? daily;
  final String? network;
  final String? speed;
  final List<EsimOperator> operators;
  final bool topUp;
  final String validityStarts; // first_connection | installation
  final int installWithinDays;
  final bool hotspot;

  bool get isDaily => type == 'daily';

  factory EsimPackage.fromJson(Map<String, dynamic> j) => EsimPackage(
        id: _str(j['id']),
        type: _str(j['type']).isEmpty ? 'standard' : _str(j['type']),
        dataBytes: _int(j['data_bytes']),
        dataLabel: _str(j['data_label']),
        durationDays: _int(j['duration_days']),
        price: _dbl(j['price']),
        currency: _str(j['currency']).isEmpty ? 'USD' : _str(j['currency']),
        pricePerGb: _dblN(j['price_per_gb']),
        badge: _strN(j['badge']),
        daily: j['daily'] is Map
            ? EsimDailyLimit.fromJson((j['daily'] as Map).cast())
            : null,
        network: _strN(j['network']),
        speed: _strN(j['speed']),
        operators: _list(j['operators'], EsimOperator.fromJson),
        topUp: _bool(j['top_up']),
        validityStarts: _str(j['validity_starts']).isEmpty
            ? 'first_connection'
            : _str(j['validity_starts']),
        installWithinDays: _int(j['install_within_days']),
        hotspot: _bool(j['hotspot']),
      );
}

/// Страна охвата региона.
class EsimCoverage {
  const EsimCoverage({
    required this.code,
    required this.name,
    required this.flagEmoji,
    required this.operators,
  });
  final String code;
  final String name;
  final String? flagEmoji;
  final List<EsimOperator> operators;
  factory EsimCoverage.fromJson(Map<String, dynamic> j) => EsimCoverage(
        code: _str(j['code']),
        name: _str(j['name']),
        flagEmoji: _strN(j['flag_emoji']),
        operators: _list(j['operators'], EsimOperator.fromJson),
      );
}

/// §7.2 — деталь направления с пакетами.
class EsimDestinationDetail {
  const EsimDestinationDetail({
    required this.code,
    required this.type,
    required this.name,
    required this.flagEmoji,
    required this.countryCount,
    required this.minPrice,
    required this.currency,
    required this.network,
    required this.operators,
    required this.hotspot,
    required this.ipNote,
    required this.ipCountryNames,
    required this.coverage,
    required this.dailyMin,
    required this.dailyMax,
    required this.standard,
    required this.daily,
  });

  final String code;
  final EsimDestType type;
  final String name;
  final String? flagEmoji;
  final int countryCount;
  final double? minPrice;
  final String currency;
  final String? network;
  final String? operators;
  final bool hotspot;
  final bool ipNote;
  final List<String> ipCountryNames;
  final List<EsimCoverage> coverage;
  final int dailyMin;
  final int dailyMax;
  final List<EsimPackage> standard;
  final List<EsimPackage> daily;

  bool get isCountry => type == EsimDestType.country;

  factory EsimDestinationDetail.fromJson(Map<String, dynamic> j) {
    final packages =
        (j['packages'] as Map?)?.cast<String, dynamic>() ?? const {};
    final days = (j['daily_days'] as Map?)?.cast<String, dynamic>() ?? const {};
    return EsimDestinationDetail(
      code: _str(j['code']),
      type: _destType(j['type']),
      name: _str(j['name']),
      flagEmoji: _strN(j['flag_emoji']),
      countryCount: _int(j['country_count']),
      minPrice: _dblN(j['min_price']),
      currency: _str(j['currency']).isEmpty ? 'USD' : _str(j['currency']),
      network: _strN(j['network']),
      operators: _strN(j['operators']),
      hotspot: _bool(j['hotspot']),
      ipNote: _bool(j['ip_note']),
      ipCountryNames:
          (j['ip_country_names'] as List?)?.map((e) => _str(e)).toList() ??
              const [],
      coverage: _list(j['coverage'], EsimCoverage.fromJson),
      dailyMin: _int(days['min']),
      dailyMax: _int(days['max']) == 0 ? 30 : _int(days['max']),
      standard: _list(packages['standard'], EsimPackage.fromJson),
      daily: _list(packages['daily'], EsimPackage.fromJson),
    );
  }
}

/// §7.3 — суммы заказа.
class EsimAmount {
  const EsimAmount({
    required this.list,
    required this.discount,
    required this.total,
    required this.currency,
    required this.azn,
    required this.aznRate,
  });
  final double list;
  final double discount;
  final double total;
  final String currency;
  final double azn;
  final double aznRate;
  factory EsimAmount.fromJson(Map<String, dynamic> j) => EsimAmount(
        list: _dbl(j['list']),
        discount: _dbl(j['discount']),
        total: _dbl(j['total']),
        currency: _str(j['currency']).isEmpty ? 'USD' : _str(j['currency']),
        azn: _dbl(j['azn']),
        aznRate: _dbl(j['azn_rate']),
      );
}

/// Промокод в quote.
class EsimPromo {
  const EsimPromo({
    required this.code,
    required this.applicable,
    required this.reason,
    required this.discount,
  });
  final String code;
  final bool applicable;
  final String? reason; // invalid | below_min_order | currency_mismatch | feature_disabled
  final double discount;
  factory EsimPromo.fromJson(Map<String, dynamic> j) => EsimPromo(
        code: _str(j['code']),
        applicable: _bool(j['applicable']),
        reason: _strN(j['reason']),
        discount: _dbl(j['discount']),
      );
}

/// §7.3 — ответ quote.
class EsimQuote {
  const EsimQuote({
    required this.package,
    required this.days,
    required this.unitPrice,
    required this.amount,
    required this.promo,
  });
  final EsimPackage package;
  final int? days;
  final double unitPrice;
  final EsimAmount amount;
  final EsimPromo? promo;
  factory EsimQuote.fromJson(Map<String, dynamic> j) => EsimQuote(
        package: EsimPackage.fromJson(
            (j['package'] as Map?)?.cast<String, dynamic>() ?? const {}),
        days: _intN(j['days']),
        unitPrice: _dbl(j['unit_price']),
        amount: EsimAmount.fromJson(
            (j['amount'] as Map?)?.cast<String, dynamic>() ?? const {}),
        promo: j['promo'] is Map
            ? EsimPromo.fromJson((j['promo'] as Map).cast())
            : null,
      );
}

/// Короткое направление (в заказе и eSIM).
class EsimDestMini {
  const EsimDestMini({
    required this.code,
    required this.type,
    required this.name,
    required this.flagEmoji,
  });
  final String code;
  final EsimDestType type;
  final String name;
  final String? flagEmoji;
  factory EsimDestMini.fromJson(Map<String, dynamic> j) => EsimDestMini(
        code: _str(j['code']),
        type: _destType(j['type']),
        name: _str(j['name']),
        flagEmoji: _strN(j['flag_emoji']),
      );
}

/// Оплата заказа.
class EsimPayment {
  const EsimPayment({
    required this.method,
    required this.status,
    required this.checkoutUrl,
    required this.mock,
  });
  final String method;
  final String status;
  final String? checkoutUrl;
  final bool mock;
  factory EsimPayment.fromJson(Map<String, dynamic> j) => EsimPayment(
        method: _str(j['method']),
        status: _str(j['status']),
        checkoutUrl: _strN(j['checkout_url']),
        mock: _bool(j['mock']),
      );
}

/// Шаги выдачи eSIM.
class EsimProgress {
  const EsimProgress({
    required this.paid,
    required this.provisioning,
    required this.ready,
  });
  final bool paid;
  final bool provisioning;
  final bool ready;
  factory EsimProgress.fromJson(Map<String, dynamic>? j) => EsimProgress(
        paid: _bool(j?['paid']),
        provisioning: _bool(j?['provisioning']),
        ready: _bool(j?['ready']),
      );
}

class EsimFailure {
  const EsimFailure({required this.reason});
  final String reason;
  factory EsimFailure.fromJson(Map<String, dynamic> j) =>
      EsimFailure(reason: _str(j['reason']));
}

class EsimRefund {
  const EsimRefund({
    required this.status,
    required this.amount,
    required this.currency,
    required this.amountAzn,
    required this.cardDays,
  });
  final String status; // started | done
  final double amount;
  final String currency;
  final double? amountAzn;
  final String? cardDays;
  factory EsimRefund.fromJson(Map<String, dynamic> j) => EsimRefund(
        status: _str(j['status']),
        amount: _dbl(j['amount']),
        currency: _str(j['currency']).isEmpty ? 'USD' : _str(j['currency']),
        amountAzn: _dblN(j['amount_azn']),
        cardDays: _strN(j['card_days']),
      );
}

/// §7.6 — чек.
class EsimReceipt {
  const EsimReceipt({
    required this.number,
    required this.title,
    required this.amount,
    required this.currency,
    required this.isPaid,
    required this.pdfUrl,
    required this.items,
  });
  final String number;
  final String title;
  final double amount;
  final String currency;
  final bool isPaid;
  final String? pdfUrl;
  final List<(String, String)> items;
  factory EsimReceipt.fromJson(Map<String, dynamic> j) => EsimReceipt(
        number: _str(j['number']),
        title: _str(j['title']),
        amount: _dbl(j['amount']),
        currency: _str(j['currency']).isEmpty ? 'USD' : _str(j['currency']),
        isPaid: _bool(j['is_paid']),
        pdfUrl: _strN(j['pdf_url']),
        items: (j['items'] as List?)
                ?.whereType<Map>()
                .map((e) => (_str(e['label']), _str(e['value'])))
                .toList() ??
            const [],
      );
}

/// §7.4 — заказ (покупка или пополнение).
class EsimOrder {
  const EsimOrder({
    required this.id,
    required this.kind,
    required this.status,
    required this.statusLabel,
    required this.destination,
    required this.amount,
    required this.days,
    required this.payment,
    required this.progress,
    required this.failure,
    required this.refund,
    required this.esimId,
    required this.esim,
    required this.receipt,
  });

  final String id;
  final String kind; // purchase | topup
  final String status;
  final String statusLabel;
  final EsimDestMini? destination;
  final EsimAmount amount;
  final int? days;
  final EsimPayment payment;
  final EsimProgress progress;
  final EsimFailure? failure;
  final EsimRefund? refund;
  final String? esimId;
  final Esim? esim;
  final EsimReceipt? receipt;

  factory EsimOrder.fromJson(Map<String, dynamic> j) => EsimOrder(
        id: _str(j['id']),
        kind: _str(j['kind']).isEmpty ? 'purchase' : _str(j['kind']),
        status: _str(j['status']),
        statusLabel: _str(j['status_label']),
        destination: j['destination'] is Map
            ? EsimDestMini.fromJson((j['destination'] as Map).cast())
            : null,
        amount: EsimAmount.fromJson(
            (j['amount'] as Map?)?.cast<String, dynamic>() ?? const {}),
        days: _intN(j['days']),
        payment: EsimPayment.fromJson(
            (j['payment'] as Map?)?.cast<String, dynamic>() ?? const {}),
        progress:
            EsimProgress.fromJson((j['progress'] as Map?)?.cast<String, dynamic>()),
        failure: j['failure'] is Map
            ? EsimFailure.fromJson((j['failure'] as Map).cast())
            : null,
        refund: j['refund'] is Map
            ? EsimRefund.fromJson((j['refund'] as Map).cast())
            : null,
        esimId: _strN(j['esim_id']),
        esim: j['esim'] is Map
            ? Esim.fromJson((j['esim'] as Map).cast())
            : null,
        receipt: j['receipt'] is Map
            ? EsimReceipt.fromJson((j['receipt'] as Map).cast())
            : null,
      );
}

/// План купленной eSIM.
class EsimPlan {
  const EsimPlan({
    required this.type,
    required this.dataBytes,
    required this.dataLabel,
    required this.durationDays,
    required this.days,
  });
  final String type; // standard | daily
  final int dataBytes;
  final String dataLabel;
  final int durationDays;
  final int? days;
  bool get isDaily => type == 'daily';
  factory EsimPlan.fromJson(Map<String, dynamic> j) => EsimPlan(
        type: _str(j['type']).isEmpty ? 'standard' : _str(j['type']),
        dataBytes: _int(j['data_bytes']),
        dataLabel: _str(j['data_label']),
        durationDays: _int(j['duration_days']),
        days: _intN(j['days']),
      );
}

class EsimUsage {
  const EsimUsage({
    required this.totalBytes,
    required this.usedBytes,
    required this.remainingBytes,
    required this.usedPercent,
    required this.updatedAt,
    required this.low,
    required this.lowThresholdPercent,
  });
  final int totalBytes;
  final int usedBytes;
  final int remainingBytes;
  final int usedPercent;
  final DateTime? updatedAt;
  final bool low;
  final int lowThresholdPercent;

  /// Для прогресс-бара: доля остатка 0..1 (= 100 − used_percent).
  double get remainingFraction => ((100 - usedPercent).clamp(0, 100)) / 100;

  factory EsimUsage.fromJson(Map<String, dynamic> j) => EsimUsage(
        totalBytes: _int(j['total_bytes']),
        usedBytes: _int(j['used_bytes']),
        remainingBytes: _int(j['remaining_bytes']),
        usedPercent: _int(j['used_percent']),
        updatedAt: EsimFmt.parse(j['updated_at']),
        low: _bool(j['low']),
        lowThresholdPercent: _int(j['low_threshold_percent']) == 0
            ? 90
            : _int(j['low_threshold_percent']),
      );
}

class EsimDailyUsage {
  const EsimDailyUsage({
    required this.limitBytes,
    required this.usedTodayBytes,
    required this.remainingTodayBytes,
    required this.day,
    required this.days,
    required this.limit,
    required this.throttleSpeed,
  });
  final int limitBytes;
  final int usedTodayBytes;
  final int remainingTodayBytes;
  final int? day;
  final int days;
  final String limit;
  final String? throttleSpeed;
  double get usedTodayFraction =>
      limitBytes == 0 ? 0 : (usedTodayBytes / limitBytes).clamp(0, 1);
  factory EsimDailyUsage.fromJson(Map<String, dynamic> j) => EsimDailyUsage(
        limitBytes: _int(j['limit_bytes']),
        usedTodayBytes: _int(j['used_today_bytes']),
        remainingTodayBytes: _int(j['remaining_today_bytes']),
        day: _intN(j['day']),
        days: _int(j['days']),
        limit: _str(j['limit']),
        throttleSpeed: _strN(j['throttle_speed']),
      );
}

class EsimValidity {
  const EsimValidity({
    required this.starts,
    required this.activatedAt,
    required this.expiresAt,
    required this.daysLeft,
    required this.installDaysLeft,
    required this.endedAt,
  });
  final String starts;
  final DateTime? activatedAt;
  final DateTime? expiresAt;
  final int? daysLeft;
  final int? installDaysLeft;
  final DateTime? endedAt;
  factory EsimValidity.fromJson(Map<String, dynamic> j) => EsimValidity(
        starts: _str(j['starts']),
        activatedAt: EsimFmt.parse(j['activated_at']),
        expiresAt: EsimFmt.parse(j['expires_at']),
        daysLeft: _intN(j['days_left']),
        installDaysLeft: _intN(j['install_days_left']),
        endedAt: EsimFmt.parse(j['ended_at']),
      );
}

class EsimNetwork {
  const EsimNetwork({required this.network, required this.operators});
  final String? network;
  final List<EsimOperator> operators;
  factory EsimNetwork.fromJson(Map<String, dynamic>? j) => EsimNetwork(
        network: _strN(j?['network']),
        operators: _list(j?['operators'], EsimOperator.fromJson),
      );
}

/// §7.5 — данные установки. Секретны: не логировать, не слать в аналитику.
class EsimInstall {
  const EsimInstall({
    required this.lpa,
    required this.smdpAddress,
    required this.activationCode,
    required this.qrUrl,
    required this.qrPayload,
    required this.iosInstallUrl,
    required this.apn,
  });
  final String lpa;
  final String smdpAddress;
  final String activationCode;
  final String? qrUrl;
  final String qrPayload;
  final String? iosInstallUrl;
  final String? apn;
  factory EsimInstall.fromJson(Map<String, dynamic> j) => EsimInstall(
        lpa: _str(j['lpa']),
        smdpAddress: _str(j['smdp_address']),
        activationCode: _str(j['activation_code']),
        qrUrl: _strN(j['qr_url']),
        qrPayload: _str(j['qr_payload']),
        iosInstallUrl: _strN(j['ios_install_url']),
        apn: _strN(j['apn']),
      );
}

class EsimUsageDay {
  const EsimUsageDay({required this.date, required this.bytes});
  final DateTime date;
  final int bytes;
  factory EsimUsageDay.fromJson(Map<String, dynamic> j) => EsimUsageDay(
        date: DateTime.tryParse(_str(j['date'])) ?? DateTime.now(),
        bytes: _int(j['bytes']),
      );
}

/// §7.5 — купленная eSIM.
class Esim {
  const Esim({
    required this.id,
    required this.status,
    required this.statusLabel,
    required this.tab,
    required this.destination,
    required this.plan,
    required this.usage,
    required this.daily,
    required this.validity,
    required this.installed,
    required this.removedFromDevice,
    required this.network,
    required this.iccid,
    required this.canTopUp,
    required this.install,
    required this.usageDays,
  });

  final String id;
  final String status; // not_installed|active|depleted|suspended|expired|canceled
  final String statusLabel;
  final String tab; // active | not_installed | expired
  final EsimDestMini destination;
  final EsimPlan plan;
  final EsimUsage usage;
  final EsimDailyUsage? daily;
  final EsimValidity validity;
  final bool installed;
  final bool removedFromDevice;
  final EsimNetwork network;
  final String iccid;
  final bool canTopUp;
  final EsimInstall? install;
  final List<EsimUsageDay> usageDays;

  factory Esim.fromJson(Map<String, dynamic> j) => Esim(
        id: _str(j['id']),
        status: _str(j['status']),
        statusLabel: _str(j['status_label']),
        tab: _str(j['tab']).isEmpty ? 'active' : _str(j['tab']),
        destination: EsimDestMini.fromJson(
            (j['destination'] as Map?)?.cast<String, dynamic>() ?? const {}),
        plan: EsimPlan.fromJson(
            (j['plan'] as Map?)?.cast<String, dynamic>() ?? const {}),
        usage: EsimUsage.fromJson(
            (j['usage'] as Map?)?.cast<String, dynamic>() ?? const {}),
        daily: j['daily'] is Map
            ? EsimDailyUsage.fromJson((j['daily'] as Map).cast())
            : null,
        validity: EsimValidity.fromJson(
            (j['validity'] as Map?)?.cast<String, dynamic>() ?? const {}),
        installed: _bool(j['installed']),
        removedFromDevice: _bool(j['removed_from_device']),
        network:
            EsimNetwork.fromJson((j['network'] as Map?)?.cast<String, dynamic>()),
        iccid: _str(j['iccid']),
        canTopUp: _bool(j['can_top_up']),
        install: j['install'] is Map
            ? EsimInstall.fromJson((j['install'] as Map).cast())
            : null,
        usageDays: _list(j['usage_days'], EsimUsageDay.fromJson),
      );
}

/// §7.6 — ответ `/esim/my/{id}/topups`.
class EsimTopups {
  const EsimTopups({
    required this.esim,
    required this.canTopUp,
    required this.dailyMin,
    required this.dailyMax,
    required this.packages,
  });
  final Esim esim;
  final bool canTopUp;
  final int dailyMin;
  final int dailyMax;
  final List<EsimPackage> packages;
  factory EsimTopups.fromJson(Map<String, dynamic> j) {
    final days = (j['daily_days'] as Map?)?.cast<String, dynamic>() ?? const {};
    return EsimTopups(
      esim: Esim.fromJson(
          (j['esim'] as Map?)?.cast<String, dynamic>() ?? const {}),
      canTopUp: _bool(j['can_top_up']),
      dailyMin: _int(days['min']),
      dailyMax: _int(days['max']) == 0 ? 30 : _int(days['max']),
      packages: _list(j['packages'], EsimPackage.fromJson),
    );
  }
}

/// §7.7 — бренд в списке устройств.
class EsimDeviceBrand {
  const EsimDeviceBrand({
    required this.brand,
    required this.models,
    required this.note,
  });
  final String brand;
  final List<String> models;
  final String? note;
  factory EsimDeviceBrand.fromJson(Map<String, dynamic> j) => EsimDeviceBrand(
        brand: _str(j['brand']),
        models:
            (j['models'] as List?)?.map((e) => _str(e)).toList() ?? const [],
        note: _strN(j['note']),
      );
}

/// §7.7 — список поддерживаемых устройств.
class EsimDevices {
  const EsimDevices({
    required this.brands,
    required this.checkHint,
    required this.disclaimer,
  });
  final List<EsimDeviceBrand> brands;
  final String? checkHint;
  final String? disclaimer;
  factory EsimDevices.fromJson(Map<String, dynamic> j) => EsimDevices(
        brands: _list(j['brands'], EsimDeviceBrand.fromJson),
        checkHint: _strN(j['check_hint']),
        disclaimer: _strN(j['disclaimer']),
      );
}

/// §3 — страница условий (markdown).
class EsimTermsPage {
  const EsimTermsPage({required this.title, required this.body});
  final String title;
  final String body;
  factory EsimTermsPage.fromJson(Map<String, dynamic> j) => EsimTermsPage(
        title: _str(j['title']),
        body: _str(j['body']),
      );
}

/// Counts для вкладок «Мои eSIM».
class EsimCounts {
  const EsimCounts({
    required this.active,
    required this.notInstalled,
    required this.expired,
  });
  final int active;
  final int notInstalled;
  final int expired;
  int get total => active + notInstalled + expired;
  factory EsimCounts.fromJson(Map<String, dynamic>? j) => EsimCounts(
        active: _int(j?['active']),
        notInstalled: _int(j?['not_installed']),
        expired: _int(j?['expired']),
      );
}
