import '../../services/localization_service.dart';

/// Запасные переводы вкладки билетов, пока бэкенд не добавил ключи в CMS
/// (заявка — docs/i18n-new-keys.json). Как только ключ появится в `/content`,
/// `tr()` отдаст текст из CMS.
const Map<String, String> _navFallbacks = {
  'az': 'Bilet',
  'en': 'Tickets',
  'ru': 'Билеты',
  'tr': 'Bilet',
  'ua': 'Квитки',
  'es': 'Billetes',
};

const Map<String, String> _titleFallbacks = {
  'az': 'Biletlər tezliklə',
  'en': 'Tickets coming soon',
  'ru': 'Билеты скоро',
  'tr': 'Biletler çok yakında',
  'ua': 'Квитки незабаром',
  'es': 'Billetes próximamente',
};

const Map<String, String> _bodyFallbacks = {
  'az': 'Bu bölmə hazırlanır.',
  'en': "We're working on this section.",
  'ru': 'Этот раздел готовится.',
  'tr': 'Bu bölüm hazırlanıyor.',
  'ua': 'Цей розділ готується.',
  'es': 'Estamos preparando esta sección.',
};

String _localized(String key, Map<String, String> fallbacks) {
  final locale = LocalizationService.instance.locale;
  return tr(key, fallbacks[locale] ?? fallbacks['az']!);
}

String ticketsNavLabel() => _localized('menu.nav_tickets', _navFallbacks);

String ticketsSoonTitle() => _localized('tickets.soon_title', _titleFallbacks);

String ticketsSoonBody() => _localized('tickets.soon_body', _bodyFallbacks);
