import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:phosphor_flutter/phosphor_flutter.dart';

import '../../../presentation/resourses/theme_colors.dart';
import '../../flight/ui/flight_states.dart';
import '../../flight/ui/flight_tokens.dart';
import '../../flight/ui/flight_widgets.dart';
import '../data/esim_models.dart';
import '../esim_api.dart';
import '../esim_text.dart';

/// Круг 40×40 с флагом страны; для региона — глобус-полушарие, для global —
/// глобус, оба фирменного цвета на мягкой подложке (§6, компонент `dest`).
class EsimFlag extends StatelessWidget {
  const EsimFlag({
    super.key,
    required this.type,
    this.flagEmoji,
    this.size = 40,
  });

  final EsimDestType type;
  final String? flagEmoji;
  final double size;

  @override
  Widget build(BuildContext context) {
    final d = fDark(context);
    final flag = flagEmoji;
    if (type == EsimDestType.country && flag != null && flag.isNotEmpty) {
      return Container(
        height: size,
        width: size,
        alignment: Alignment.center,
        decoration: BoxDecoration(
          color: cFill(d),
          shape: BoxShape.circle,
          border: Border.all(color: cLine(d)),
        ),
        child: Text(flag, style: TextStyle(fontSize: size * .5)),
      );
    }
    final icon = type == EsimDestType.global
        ? PhosphorIconsFill.globe
        : PhosphorIconsFill.globeHemisphereEast;
    return Container(
      height: size,
      width: size,
      alignment: Alignment.center,
      decoration: BoxDecoration(
        color: FT.brand50(d),
        shape: BoxShape.circle,
      ),
      child: Icon(icon, size: size * .5, color: FT.brand600(d)),
    );
  }
}

/// Нижняя закреплённая панель с кнопкой и, по желанию, строкой над ней.
/// Инсет ОС резервируется через `SafeArea` — правило приложения для Android 15
/// edge-to-edge, хардкодить нельзя.
class EsimBottomBar extends StatelessWidget {
  const EsimBottomBar({super.key, required this.child, this.above});

  final Widget child;
  final Widget? above;

  @override
  Widget build(BuildContext context) {
    final d = fDark(context);
    return Container(
      decoration: BoxDecoration(
        color: cBar(d),
        border: Border(top: BorderSide(color: cLine(d))),
      ),
      child: SafeArea(
        top: false,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 12),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              if (above != null) ...[above!, const SizedBox(height: 10)],
              child,
            ],
          ),
        ),
      ),
    );
  }
}

/// Подпись под нижней кнопкой: мелкий приглушённый текст по центру.
class EsimBottomNote extends StatelessWidget {
  const EsimBottomNote(this.text, {super.key, this.center = true});
  final String text;
  final bool center;
  @override
  Widget build(BuildContext context) {
    final d = fDark(context);
    return Text(
      text,
      textAlign: center ? TextAlign.center : TextAlign.start,
      style: TextStyle(
        fontSize: 11.5,
        fontWeight: FontWeight.w600,
        height: 1.35,
        color: cMuted(d),
      ),
    );
  }
}

/// Цветной блок-подсказка: иконка в квадрате слева, текст справа. Используется
/// для IP-заметки (жёлтый), «не удаляй eSIM» (красный), «мало осталось» и т.п.
class EsimNoteBlock extends StatelessWidget {
  const EsimNoteBlock({
    super.key,
    required this.icon,
    required this.text,
    this.title,
    this.tone = FTone.warn,
    this.action,
  });

  final IconData icon;
  final String text;
  final String? title;
  final FTone tone;
  final Widget? action;

  @override
  Widget build(BuildContext context) {
    final d = fDark(context);
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: tone.bg(d),
        borderRadius: FT.rCard,
        border: Border.all(color: tone.fg(d).withValues(alpha: .18)),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            height: 34,
            width: 34,
            alignment: Alignment.center,
            decoration: BoxDecoration(
              color: tone.fg(d).withValues(alpha: .16),
              borderRadius: FT.rIcon,
            ),
            child: Icon(icon, size: 18, color: tone.fg(d)),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                if (title != null) ...[
                  Text(
                    title!,
                    style: TextStyle(
                      fontSize: 13,
                      fontWeight: FontWeight.w700,
                      color: cText(d),
                    ),
                  ),
                  const SizedBox(height: 3),
                ],
                Text(
                  text,
                  style: TextStyle(
                    fontSize: 12.5,
                    fontWeight: FontWeight.w600,
                    height: 1.4,
                    color: cText2(d),
                  ),
                ),
                if (action != null) ...[const SizedBox(height: 10), action!],
              ],
            ),
          ),
        ],
      ),
    );
  }
}

/// Нумерованный шаг: синий кружок с номером слева, текст справа.
class EsimStepRow extends StatelessWidget {
  const EsimStepRow({
    super.key,
    required this.number,
    required this.text,
    this.done = false,
    this.active = false,
  });

  final int number;
  final String text;
  final bool done;
  final bool active;

  @override
  Widget build(BuildContext context) {
    final d = fDark(context);
    final Color circleBg;
    final Color circleFg;
    if (done) {
      circleBg = FT.ok(d);
      circleFg = Colors.white;
    } else if (active) {
      circleBg = FT.brand;
      circleFg = Colors.white;
    } else {
      circleBg = FT.chip(d);
      circleFg = cText3(d);
    }
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 7),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            height: 26,
            width: 26,
            alignment: Alignment.center,
            decoration: BoxDecoration(color: circleBg, shape: BoxShape.circle),
            child: done
                ? const Icon(PhosphorIconsBold.check,
                    size: 13, color: Colors.white)
                : active
                    ? const SizedBox(
                        height: 13,
                        width: 13,
                        child: CircularProgressIndicator(
                          strokeWidth: 2,
                          valueColor:
                              AlwaysStoppedAnimation(Colors.white),
                        ),
                      )
                    : Text(
                        '$number',
                        style: TextStyle(
                          fontSize: 12.5,
                          fontWeight: FontWeight.w700,
                          color: circleFg,
                        ),
                      ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Padding(
              padding: const EdgeInsets.only(top: 3),
              child: Text(
                text,
                style: TextStyle(
                  fontSize: 13,
                  fontWeight: FontWeight.w600,
                  height: 1.4,
                  color: (done || active) ? cText(d) : cText2(d),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// Строка «значение + кнопка копирования» для ручного ввода (экран 13) и
/// ICCID (экран 15).
class EsimCopyRow extends StatelessWidget {
  const EsimCopyRow({
    super.key,
    required this.label,
    required this.shown,
    required this.copyValue,
    this.last = false,
  });

  final String label;
  final String shown;
  final String copyValue;
  final bool last;

  @override
  Widget build(BuildContext context) {
    final d = fDark(context);
    return Container(
      padding: const EdgeInsets.symmetric(vertical: 11),
      decoration: last
          ? null
          : BoxDecoration(
              border: Border(bottom: BorderSide(color: cLine(d))),
            ),
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  label,
                  style: TextStyle(
                    fontSize: 11,
                    fontWeight: FontWeight.w600,
                    color: cText3(d),
                  ),
                ),
                const SizedBox(height: 3),
                Text(
                  shown,
                  style: TextStyle(
                    fontSize: 13.5,
                    fontWeight: FontWeight.w700,
                    color: cText(d),
                    fontFamily: 'monospace',
                    fontFamilyFallback: const ['Menlo', 'Courier'],
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(width: 10),
          InkWell(
            onTap: () {
              Clipboard.setData(ClipboardData(text: copyValue));
              fToast(context, et('esim.install.copied', 'Kopyalandı'));
            },
            borderRadius: FT.rIcon,
            child: Container(
              height: 34,
              width: 34,
              alignment: Alignment.center,
              decoration: BoxDecoration(
                color: FT.brand50(d),
                borderRadius: FT.rIcon,
              ),
              child: Icon(PhosphorIconsBold.copy, size: 16, color: FT.brand600(d)),
            ),
          ),
        ],
      ),
    );
  }
}

/// Степпер «− N +» с пределами, для выбора числа дней посуточного пакета.
class EsimStepper extends StatelessWidget {
  const EsimStepper({
    super.key,
    required this.value,
    required this.min,
    required this.max,
    required this.onChanged,
  });

  final int value;
  final int min;
  final int max;
  final ValueChanged<int> onChanged;

  @override
  Widget build(BuildContext context) {
    final d = fDark(context);
    return Row(
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        _btn(d, PhosphorIconsBold.minus,
            value > min ? () => onChanged(value - 1) : null),
        SizedBox(
          width: 64,
          child: Text(
            '$value',
            textAlign: TextAlign.center,
            style: TextStyle(
              fontSize: 24,
              fontWeight: FontWeight.w700,
              color: cText(d),
            ),
          ),
        ),
        _btn(d, PhosphorIconsBold.plus,
            value < max ? () => onChanged(value + 1) : null),
      ],
    );
  }

  Widget _btn(bool d, IconData icon, VoidCallback? onTap) => Opacity(
        opacity: onTap == null ? .4 : 1,
        child: InkWell(
          onTap: onTap,
          borderRadius: FT.rField,
          child: Container(
            height: 44,
            width: 44,
            alignment: Alignment.center,
            decoration: BoxDecoration(
              color: FT.brand50(d),
              borderRadius: FT.rField,
              border: Border.all(color: FT.brand100(d)),
            ),
            child: Icon(icon, size: 18, color: FT.brand600(d)),
          ),
        ),
      );
}

/// Кольцевая диаграмма остатка (экран 15): крупное число в центре, подпись под
/// ним. Цвет кольца — brand / amber (мало) / red (пусто).
class EsimRing extends StatelessWidget {
  const EsimRing({
    super.key,
    required this.fraction,
    required this.color,
    required this.centerValue,
    required this.centerUnit,
    required this.caption,
    this.size = 188,
  });

  final double fraction; // 0..1 — заполненная (остаток) доля
  final Color color;
  final String centerValue;
  final String centerUnit;
  final String caption;
  final double size;

  @override
  Widget build(BuildContext context) {
    final d = fDark(context);
    return SizedBox(
      height: size,
      width: size,
      child: Stack(
        alignment: Alignment.center,
        children: [
          CustomPaint(
            size: Size.square(size),
            painter: _RingPainter(
              fraction: fraction.clamp(0, 1),
              color: color,
              track: cLine(d),
            ),
          ),
          Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              RichText(
                text: TextSpan(
                  children: [
                    TextSpan(
                      text: centerValue,
                      style: TextStyle(
                        fontSize: 40,
                        height: 1,
                        fontWeight: FontWeight.w700,
                        color: cText(d),
                      ),
                    ),
                    TextSpan(
                      text: ' $centerUnit',
                      style: TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.w700,
                        color: cText3(d),
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 4),
              Text(
                caption,
                textAlign: TextAlign.center,
                style: TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w600,
                  color: cText3(d),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _RingPainter extends CustomPainter {
  _RingPainter({
    required this.fraction,
    required this.color,
    required this.track,
  });

  final double fraction;
  final Color color;
  final Color track;

  @override
  void paint(Canvas canvas, Size size) {
    const stroke = 14.0;
    final rect = Offset.zero & size;
    final center = rect.center;
    final radius = (size.width - stroke) / 2;
    final base = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = stroke
      ..strokeCap = StrokeCap.round
      ..color = track;
    canvas.drawCircle(center, radius, base);
    final arc = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = stroke
      ..strokeCap = StrokeCap.round
      ..color = color;
    canvas.drawArc(
      Rect.fromCircle(center: center, radius: radius),
      -math.pi / 2,
      2 * math.pi * fraction,
      false,
      arc,
    );
  }

  @override
  bool shouldRepaint(_RingPainter old) =>
      old.fraction != fraction || old.color != color || old.track != track;
}

/// Тонкий прогресс-бар остатка (brand/amber/red) для карточек.
class EsimBar extends StatelessWidget {
  const EsimBar({super.key, required this.fraction, required this.color});
  final double fraction;
  final Color color;
  @override
  Widget build(BuildContext context) {
    final d = fDark(context);
    return ClipRRect(
      borderRadius: FT.rPill,
      child: LinearProgressIndicator(
        value: fraction.clamp(0, 1),
        minHeight: 7,
        backgroundColor: cLine(d),
        valueColor: AlwaysStoppedAnimation(color),
      ),
    );
  }
}

/// Плитка статистики (экран 15): крупное значение, подпись под ним.
class EsimStatTile extends StatelessWidget {
  const EsimStatTile({super.key, required this.value, required this.label});
  final String value;
  final String label;
  @override
  Widget build(BuildContext context) {
    final d = fDark(context);
    return Container(
      padding: const EdgeInsets.symmetric(vertical: 12, horizontal: 8),
      decoration: BoxDecoration(
        color: cCard(d),
        borderRadius: FT.rTile,
        border: Border.all(color: cLine(d)),
        boxShadow: FT.cardShadow(d),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(
            value,
            textAlign: TextAlign.center,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              fontSize: 15,
              fontWeight: FontWeight.w700,
              color: cText(d),
            ),
          ),
          const SizedBox(height: 3),
          Text(
            label,
            textAlign: TextAlign.center,
            style: TextStyle(
              fontSize: 11,
              fontWeight: FontWeight.w600,
              color: cText3(d),
            ),
          ),
        ],
      ),
    );
  }
}

/// Единый вид ошибки eSIM по [EsimApiError] (§2): нет сети — предупреждение,
/// 404 — «не найдено», 503 — сервис недоступен, остальное — сообщение сервера.
class EsimErrorView extends StatelessWidget {
  const EsimErrorView({
    super.key,
    required this.error,
    this.onRetry,
    this.notFoundTitle,
  });

  final EsimApiError error;
  final VoidCallback? onRetry;
  final String? notFoundTitle;

  @override
  Widget build(BuildContext context) {
    if (error.network) {
      return FStateBlock(
        icon: PhosphorIconsFill.wifiSlash,
        tone: FTone.warn,
        title: et('esim.error.load_title', 'Paketləri yükləmək olmadı'),
        message: et('esim.error.load_body',
            'İnternet bağlantını yoxla və yenidən cəhd et.'),
        actions: [if (onRetry != null) _retry()],
      );
    }
    if (error.isNotFound) {
      return FStateBlock(
        icon: PhosphorIconsFill.magnifyingGlassMinus,
        title: notFoundTitle ??
            (error.message.isNotEmpty
                ? error.message
                : et('esim.destination_not_found',
                    'Bu istiqamət üçün hazırda paket yoxdur.')),
      );
    }
    if (error.isServiceUnavailable) {
      return FStateBlock(
        icon: PhosphorIconsFill.cloudWarning,
        tone: FTone.bad,
        title: error.message.isNotEmpty
            ? error.message
            : et('esim.provider_unavailable',
                'Ödəniş hazırda mümkün deyil. Bir azdan yenidən cəhd et.'),
        actions: [if (onRetry != null) _retry()],
      );
    }
    return FStateBlock(
      icon: PhosphorIconsFill.warningCircle,
      tone: FTone.bad,
      title: et('esim.error.load_title', 'Paketləri yükləmək olmadı'),
      message: error.message.isNotEmpty ? error.message : null,
      actions: [if (onRetry != null) _retry()],
    );
  }

  Widget _retry() => FPrimaryButton(
        label: et('esim.error.retry', 'Yenidən cəhd et'),
        icon: PhosphorIconsBold.arrowsClockwise,
        onTap: onRetry,
      );
}

/// Лист-шторка в стиле приложения: ручка сверху, скруглённый верх, скролл.
Future<T?> showEsimSheet<T>(
  BuildContext context, {
  required WidgetBuilder builder,
  bool expand = false,
}) {
  final d = fDark(context);
  return showModalBottomSheet<T>(
    context: context,
    isScrollControlled: true,
    backgroundColor: cCard(d),
    barrierColor: d ? const Color(0x9E000000) : const Color(0x66000000),
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
    ),
    builder: (ctx) => Padding(
      padding: EdgeInsets.only(bottom: MediaQuery.of(ctx).viewInsets.bottom),
      child: SafeArea(
        top: false,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const SizedBox(height: 10),
            Container(
              height: 4,
              width: 40,
              decoration: BoxDecoration(
                color: cBorder(d),
                borderRadius: FT.rPill,
              ),
            ),
            Flexible(
              child: expand
                  ? builder(ctx)
                  : SingleChildScrollView(child: builder(ctx)),
            ),
          ],
        ),
      ),
    ),
  );
}
