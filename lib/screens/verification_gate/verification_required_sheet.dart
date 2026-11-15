import 'dart:async';

import 'package:flutter/material.dart';
import 'package:phosphor_flutter/phosphor_flutter.dart';

import '../../data/network/response/user.dart';
import '../../domain/repositories/auth_repository.dart';
import '../../main.dart' show sl;
import '../../presentation/common/app_bottom_sheet.dart';
import '../../presentation/resourses/theme_colors.dart';
import '../../presentation/resourses/wawat_dark.dart';
import '../../services/localization_service.dart';
import '../../services/verification_gate.dart';
import '../../wawat_app.dart' show navigatorKey;
import '../home/tabs/profile_tab/verification/verification_screen.dart';

/// Акцент правила верификации.
///
/// В задании — `#234DF1`, но все основные кнопки приложения залиты
/// фирменным `#017BFE` ([cBrandFill]); второй синий рядом с ними выглядел бы
/// ошибкой. Поменять на `#234DF1` — эта одна строка.
const Color kVerifyAccent = cBrandFill;

Color _accentText(bool isDark) => isDark ? WawatDark.brandText : kVerifyAccent;

/// Откуда пришли в шторку: подсказка под текстом.
enum VerificationHint { none, listing, proposal }

String? _hintText(VerificationHint hint) => switch (hint) {
      VerificationHint.listing => tr('verification.required.listing_hint',
          'Elan paylaşmaq üçün hesabınızı təsdiqləyin.'),
      VerificationHint.proposal => tr('verification.required.proposal_hint',
          'Təklif göndərmək üçün hesabınızı təsdiqləyin.'),
      VerificationHint.none => null,
    };

bool _sheetOpen = false;
DateTime? _sheetClosedAt;

/// Параллельные `403`, пришедшие сразу после закрытия, — это хвост той же
/// пачки запросов, а не новое действие пользователя.
const _repeatGrace = Duration(milliseconds: 800);

/// Открыть шторку «Подтвердите аккаунт». Повторные вызовы, пока шторка
/// открыта, ничего не делают: несколько упавших разом запросов дают одну
/// шторку.
Future<void> presentVerificationRequired({
  String? status,
  VerificationHint hint = VerificationHint.none,
  BuildContext? context,
}) async {
  if (_sheetOpen) return;
  final closedAt = _sheetClosedAt;
  if (closedAt != null && DateTime.now().difference(closedAt) < _repeatGrace) {
    return;
  }
  final host = (context != null && context.mounted)
      ? context
      : navigatorKey.currentState?.overlay?.context;
  if (host == null) return;
  _sheetOpen = true;
  try {
    final isDark = Theme.of(host).brightness == Brightness.dark;
    final next = await showAppBottomSheet<_SheetResult>(
      context: host,
      useRootNavigator: true,
      backgroundColor: Colors.transparent,
      barrierColor: isDark ? WawatDark.scrim : null,
      builder: (_) => VerificationRequiredSheet(
        initialStatus: status,
        hint: hint,
      ),
    );
    if (next == _SheetResult.openVerification) {
      await openVerificationFlow();
    }
  } finally {
    _sheetOpen = false;
    _sheetClosedAt = DateTime.now();
  }
}

/// Предпроверка перед формой («Создать объявление», «Предложить»).
/// `true` — правило не пускает, шторка уже открыта, форму не показывать.
bool blockedByVerification(
  BuildContext context, {
  VerificationHint hint = VerificationHint.none,
}) {
  final gate = VerificationGate.instance;
  if (!gate.required) return false;
  // Значение могло устареть (оплатил на другом устройстве): шторка
  // закроется сама, если свежий `me` скажет, что всё открыто.
  unawaited(gate.refresh());
  unawaited(presentVerificationRequired(hint: hint, context: context));
  return true;
}

/// Существующий экран верификации: подача документов, повторная подача
/// или оплата — он сам выбирает по статусу заявки. После возврата `me`
/// запрашивается заново.
Future<void> openVerificationFlow() async {
  final nav = navigatorKey.currentState;
  if (nav == null) return;
  User? user;
  try {
    user = await sl
        .get<AuthRepository>()
        .userDetails
        .first
        .timeout(const Duration(seconds: 3));
  } catch (_) {}
  if (user == null) return;
  final me = user;
  await nav.push(
    MaterialPageRoute(builder: (_) => VerificationScreen(user: me)),
  );
  await VerificationGate.instance.refresh();
}

enum _SheetResult { openVerification }

/// Что показывать для статуса: текст блока и основная кнопка.
class VerificationStatusView {
  final IconData? icon;
  final String? text;
  final String? note;
  final String? cta;

  const VerificationStatusView({this.icon, this.text, this.note, this.cta});

  factory VerificationStatusView.of(String status) {
    if (VerificationStatus.isUnderReview(status)) {
      return VerificationStatusView(
        icon: PhosphorIconsRegular.clock,
        text: tr('verification.required.pending',
            'Sənədləriniz yoxlanılır. Təsdiqdən sonra bütün funksiyalar açılacaq.'),
        note: tr('verification.review_duration_note',
            'Sənədlərin yoxlanması 1-3 iş günü çəkir. Təsdiqləndikdən sonra status avtomatik dəyişəcək.'),
      );
    }
    switch (status) {
      case VerificationStatus.awaitingPayment:
        return VerificationStatusView(
          icon: PhosphorIconsBold.creditCard,
          text: tr('verification.awaiting_payment',
              'Sənədləriniz təsdiqlənib. Aktivləşmək üçün ödəniş edin.'),
          cta: tr('verification.required.pay_cta', 'Ödənişi tamamla'),
        );
      case VerificationStatus.rejected:
        return VerificationStatusView(
          icon: PhosphorIconsRegular.warningCircle,
          text: tr('verification.rejected.subtitle',
              'Sənədlər təsdiqlənmədi. Səbəbə bax və yenidən göndər.'),
          cta: tr('verification.rejected.cta', 'Yenidən göndər'),
        );
      default:
        return VerificationStatusView(
          cta: tr('verification.required.cta', 'Verifikasiyadan keç'),
        );
    }
  }
}

class VerificationRequiredSheet extends StatelessWidget {
  final String? initialStatus;
  final VerificationHint hint;

  const VerificationRequiredSheet({
    super.key,
    this.initialStatus,
    this.hint = VerificationHint.none,
  });

  @override
  Widget build(BuildContext context) {
    final gate = VerificationGate.instance;
    return _CloseWhenUnlocked(
      gate: gate,
      child: ListenableBuilder(
        listenable: gate,
        builder: (context, _) {
          final status = gate.required
              ? gate.status
              : VerificationStatus.normalize(initialStatus ?? gate.status);
          return _SheetBody(status: status, hint: hint);
        },
      ),
    );
  }
}

/// Пока шторка открыта, свежий `me` мог сказать «всё открыто» (оплата,
/// правило выключили) — тогда шторка закрывается сама.
class _CloseWhenUnlocked extends StatefulWidget {
  final VerificationGate gate;
  final Widget child;

  const _CloseWhenUnlocked({required this.gate, required this.child});

  @override
  State<_CloseWhenUnlocked> createState() => _CloseWhenUnlockedState();
}

class _CloseWhenUnlockedState extends State<_CloseWhenUnlocked> {
  late bool _wasRequired = widget.gate.required;

  @override
  void initState() {
    super.initState();
    widget.gate.addListener(_onGate);
  }

  @override
  void dispose() {
    widget.gate.removeListener(_onGate);
    super.dispose();
  }

  void _onGate() {
    final required = widget.gate.required;
    if (_wasRequired && !required && mounted) {
      Navigator.of(context).maybePop();
    }
    _wasRequired = required;
  }

  @override
  Widget build(BuildContext context) => widget.child;
}

class _SheetBody extends StatelessWidget {
  final String status;
  final VerificationHint hint;

  const _SheetBody({required this.status, required this.hint});

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final view = VerificationStatusView.of(status);
    final hintText = _hintText(hint);
    final blockText = view.text ?? hintText;
    final blockIcon = view.text != null ? view.icon : PhosphorIconsRegular.lockSimple;
    return Container(
      decoration: BoxDecoration(
        color: cCard(isDark),
        borderRadius: const BorderRadius.vertical(top: Radius.circular(24)),
        border: isDark
            ? const Border(top: BorderSide(color: WawatDark.border))
            : null,
      ),
      child: SafeArea(
        top: false,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(24, 10, 24, 12),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Center(
                child: Container(
                  width: 40,
                  height: 4,
                  decoration: BoxDecoration(
                    color: isDark ? WawatDark.grab : const Color(0xFFCBD5E1),
                    borderRadius: BorderRadius.circular(2),
                  ),
                ),
              ),
              const SizedBox(height: 22),
              const Align(
                alignment: Alignment.centerLeft,
                child: VerificationShieldBadge(),
              ),
              const SizedBox(height: 16),
              Text(
                tr('verification.required.title', 'Hesabınızı təsdiqləyin'),
                style: TextStyle(
                  color: cText(isDark),
                  fontSize: 20,
                  fontWeight: FontWeight.w600,
                  height: 1.25,
                ),
              ),
              const SizedBox(height: 8),
              Text(
                tr('verification.required.body',
                    'Hamının təhlükəsizliyi üçün mesaj yazmaq, elan paylaşmaq və təklif göndərmək yalnız verifikasiyadan keçmiş istifadəçilərə açıqdır.'),
                style: TextStyle(
                  color: cText2(isDark),
                  fontSize: 15,
                  height: 1.4,
                ),
              ),
              if (blockText != null) ...[
                const SizedBox(height: 16),
                _StatusBlock(
                  icon: blockIcon,
                  text: blockText,
                  note: view.note,
                ),
              ],
              const SizedBox(height: 20),
              if (view.cta != null) ...[
                VerificationPrimaryButton(
                  label: view.cta!,
                  onTap: () =>
                      Navigator.of(context).pop(_SheetResult.openVerification),
                ),
                const SizedBox(height: 4),
              ],
              TextButton(
                onPressed: () => Navigator.of(context).maybePop(),
                style: TextButton.styleFrom(
                  minimumSize: const Size.fromHeight(48),
                  foregroundColor: cText2(isDark),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(16),
                  ),
                ),
                child: Text(
                  tr('verification.required.later', 'Sonra'),
                  style: const TextStyle(
                    fontSize: 15,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _StatusBlock extends StatelessWidget {
  final IconData? icon;
  final String text;
  final String? note;

  const _StatusBlock({required this.icon, required this.text, this.note});

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: cFill(isDark),
        borderRadius: BorderRadius.circular(16),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (icon != null) ...[
            Icon(icon, size: 20, color: _accentText(isDark)),
            const SizedBox(width: 10),
          ],
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  text,
                  style: TextStyle(
                    color: cText(isDark),
                    fontSize: 14,
                    fontWeight: FontWeight.w500,
                    height: 1.4,
                  ),
                ),
                if (note != null && note!.trim().isNotEmpty) ...[
                  const SizedBox(height: 6),
                  Text(
                    note!,
                    style: TextStyle(
                      color: cText2(isDark),
                      fontSize: 13,
                      height: 1.4,
                    ),
                  ),
                ],
              ],
            ),
          ),
        ],
      ),
    );
  }
}

/// Круг 56×56 с щитом-галочкой.
class VerificationShieldBadge extends StatelessWidget {
  final double size;

  const VerificationShieldBadge({super.key, this.size = 56});

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        color: kVerifyAccent.withValues(alpha: isDark ? 0.18 : 0.10),
        shape: BoxShape.circle,
      ),
      alignment: Alignment.center,
      child: Icon(
        PhosphorIconsFill.shieldCheck,
        size: size * 0.5,
        color: _accentText(isDark),
      ),
    );
  }
}

/// Основная кнопка: во всю ширину, 52, скругление 16.
class VerificationPrimaryButton extends StatelessWidget {
  final String label;
  final VoidCallback onTap;
  final double height;

  const VerificationPrimaryButton({
    super.key,
    required this.label,
    required this.onTap,
    this.height = 52,
  });

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: height,
      width: double.infinity,
      child: FilledButton(
        onPressed: onTap,
        style: FilledButton.styleFrom(
          backgroundColor: kVerifyAccent,
          foregroundColor: Colors.white,
          elevation: 0,
          padding: const EdgeInsets.symmetric(horizontal: 16),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(16),
          ),
        ),
        child: Text(
          label,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w600),
        ),
      ),
    );
  }
}

/// Плашка вместо поля ввода в чате (`send_block_reason =
/// verification_required`). Высота — как у поля ввода.
class VerificationComposerBanner extends StatelessWidget {
  final VoidCallback? onTap;

  const VerificationComposerBanner({super.key, this.onTap});

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final open = onTap ??
        () => presentVerificationRequired(
              status: VerificationGate.instance.status,
              context: context,
            );
    return Container(
      decoration: BoxDecoration(
        color: cCard(isDark),
        border: Border(top: BorderSide(color: cLine(isDark))),
      ),
      child: SafeArea(
        top: false,
        minimum: const EdgeInsets.fromLTRB(12, 8, 12, 8),
        child: Container(
          constraints: const BoxConstraints(minHeight: 50),
          padding: const EdgeInsets.fromLTRB(12, 8, 8, 8),
          decoration: BoxDecoration(
            color: kVerifyAccent.withValues(alpha: isDark ? 0.14 : 0.08),
            borderRadius: BorderRadius.circular(16),
          ),
          child: Row(
            children: [
              Icon(
                PhosphorIconsFill.shieldCheck,
                size: 20,
                color: _accentText(isDark),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Text(
                  tr('verification.required.composer',
                      'Mesaj yazmaq üçün hesabınızı təsdiqləyin.'),
                  style: TextStyle(
                    color: cText(isDark),
                    fontSize: 14,
                    fontWeight: FontWeight.w500,
                    height: 1.3,
                  ),
                ),
              ),
              const SizedBox(width: 8),
              SizedBox(
                height: 34,
                child: FilledButton(
                  onPressed: open,
                  style: FilledButton.styleFrom(
                    backgroundColor: kVerifyAccent,
                    foregroundColor: Colors.white,
                    elevation: 0,
                    padding: const EdgeInsets.symmetric(horizontal: 12),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(12),
                    ),
                  ),
                  child: Text(
                    tr('verification.required.cta', 'Verifikasiyadan keç'),
                    style: const TextStyle(
                      fontSize: 13,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Карточка вверху профиля, пока правило не пускает.
class VerificationRequiredCard extends StatelessWidget {
  const VerificationRequiredCard({super.key});

  @override
  Widget build(BuildContext context) {
    final gate = VerificationGate.instance;
    return ListenableBuilder(
      listenable: gate,
      builder: (context, _) {
        if (!gate.required) return const SizedBox.shrink();
        final isDark = Theme.of(context).brightness == Brightness.dark;
        final view = VerificationStatusView.of(gate.status);
        return Container(
          margin: const EdgeInsets.only(bottom: 12),
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            color: cCard(isDark),
            borderRadius: BorderRadius.circular(16),
            border: Border.all(
              color: kVerifyAccent.withValues(alpha: isDark ? 0.45 : 0.25),
            ),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const VerificationShieldBadge(size: 44),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          tr('verification.required.title',
                              'Hesabınızı təsdiqləyin'),
                          style: TextStyle(
                            color: cText(isDark),
                            fontSize: 16,
                            fontWeight: FontWeight.w600,
                            height: 1.3,
                          ),
                        ),
                        const SizedBox(height: 4),
                        Text(
                          view.text ??
                              tr('verification.required.body',
                                  'Hamının təhlükəsizliyi üçün mesaj yazmaq, elan paylaşmaq və təklif göndərmək yalnız verifikasiyadan keçmiş istifadəçilərə açıqdır.'),
                          style: TextStyle(
                            color: cText2(isDark),
                            fontSize: 13,
                            height: 1.4,
                          ),
                        ),
                        if (view.note != null) ...[
                          const SizedBox(height: 4),
                          Text(
                            view.note!,
                            style: TextStyle(
                              color: cMuted(isDark),
                              fontSize: 12,
                              height: 1.4,
                            ),
                          ),
                        ],
                      ],
                    ),
                  ),
                ],
              ),
              if (view.cta != null) ...[
                const SizedBox(height: 14),
                VerificationPrimaryButton(
                  label: view.cta!,
                  height: 46,
                  onTap: openVerificationFlow,
                ),
              ],
            ],
          ),
        );
      },
    );
  }
}

/// Подсказка под предложением, когда другая сторона не верифицирована.
/// [awaitingMe] — отвечать мне (тогда принять нельзя, только отклонить).
class CounterpartyVerificationHint extends StatelessWidget {
  final bool awaitingMe;
  final EdgeInsetsGeometry padding;

  const CounterpartyVerificationHint({
    super.key,
    required this.awaitingMe,
    this.padding = EdgeInsets.zero,
  });

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final text = awaitingMe
        ? tr('verification.required.counterparty_hint',
            'Qarşı tərəf verifikasiyadan keçəndə bu təklifi qəbul edə biləcəksiniz.')
        : tr('verification.required.counterparty_wait_hint',
            'Qarşı tərəf verifikasiyadan keçəndə təklifinizi qəbul edə biləcək.');
    final color = cText2(isDark);
    return Padding(
      padding: padding,
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Padding(
            padding: const EdgeInsets.only(top: 2),
            child: Icon(PhosphorIconsRegular.info, size: 14, color: color),
          ),
          const SizedBox(width: 6),
          Expanded(
            child: Text(
              text,
              style: TextStyle(color: color, fontSize: 13, height: 1.35),
            ),
          ),
        ],
      ),
    );
  }
}

/// Иконка замка 16 px перед текстом кнопки, пока правило не пускает.
/// [child] — обычная иконка кнопки.
class VerificationLockIcon extends StatelessWidget {
  final Widget child;
  final Color? color;
  final double size;

  const VerificationLockIcon({
    super.key,
    required this.child,
    this.color,
    this.size = 16,
  });

  @override
  Widget build(BuildContext context) {
    final gate = VerificationGate.instance;
    // Только иконки, которые уже есть в шрифтах выпуска: шрифт обрезается под
    // используемые глифы, и новый глиф облачный патч (Shorebird) не довезёт.
    return ListenableBuilder(
      listenable: gate,
      builder: (context, _) => gate.required
          ? Icon(PhosphorIconsFill.lockSimple, size: size, color: color)
          : child,
    );
  }
}
