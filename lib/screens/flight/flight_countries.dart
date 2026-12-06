import '../../services/localization_service.dart';

/// Страна на языке приложения.
///
/// Сервер радара отдаёт страну по-английски («Turkey»), а приложение — на
/// языке интерфейса. Ключи CMS те же, что уже есть в приложении
/// (`country.turkey`): заведёт бэкенд перевод — возьмётся он. Пока ключа нет,
/// название берётся отсюда на языке приложения, а не одним азербайджанским:
/// иначе в одном списке шли бы «Турция» из CMS и «Qazaxıstan» из запаса.
/// Страны, которой нет в списке, показываются как прислал сервер.
String? fCountry(String? code, String? serverName) {
  final entry = _countries[code?.trim().toUpperCase()];
  if (entry == null) return serverName;
  final lang = _langs.indexOf(LocalizationService.instance.locale);
  final names = entry.$2;
  return tr('country.${entry.$1}', names[lang < 0 ? 0 : lang]);
}

/// Порядок языков в таблице ниже.
const _langs = ['az', 'en', 'ru', 'tr', 'ua', 'es'];

/// Код ISO → (ключ CMS, названия по [_langs]). Те же переводы для бэкенда —
/// в `docs/i18n-new-keys.json`.
const _countries = <String, (String, List<String>)>{
  'AZ': (
    'azerbaijan',
    ['Azərbaycan', 'Azerbaijan', 'Азербайджан', 'Azerbaycan', 'Азербайджан', 'Azerbaiyán'],
  ),
  'TR': (
    'turkey',
    ['Türkiyə', 'Türkiye', 'Турция', 'Türkiye', 'Туреччина', 'Turquía'],
  ),
  'RU': (
    'russia',
    ['Rusiya', 'Russia', 'Россия', 'Rusya', 'Росія', 'Rusia'],
  ),
  'UA': (
    'ukraine',
    ['Ukrayna', 'Ukraine', 'Украина', 'Ukrayna', 'Україна', 'Ucrania'],
  ),
  'GE': (
    'georgia',
    ['Gürcüstan', 'Georgia', 'Грузия', 'Gürcistan', 'Грузія', 'Georgia'],
  ),
  'KZ': (
    'kazakhstan',
    ['Qazaxıstan', 'Kazakhstan', 'Казахстан', 'Kazakistan', 'Казахстан', 'Kazajistán'],
  ),
  'UZ': (
    'uzbekistan',
    ['Özbəkistan', 'Uzbekistan', 'Узбекистан', 'Özbekistan', 'Узбекистан', 'Uzbekistán'],
  ),
  'TM': (
    'turkmenistan',
    ['Türkmənistan', 'Turkmenistan', 'Туркменистан', 'Türkmenistan', 'Туркменістан', 'Turkmenistán'],
  ),
  'KG': (
    'kyrgyzstan',
    ['Qırğızıstan', 'Kyrgyzstan', 'Киргизия', 'Kırgızistan', 'Киргизстан', 'Kirguistán'],
  ),
  'TJ': (
    'tajikistan',
    ['Tacikistan', 'Tajikistan', 'Таджикистан', 'Tacikistan', 'Таджикистан', 'Tayikistán'],
  ),
  'BY': (
    'belarus',
    ['Belarus', 'Belarus', 'Беларусь', 'Belarus', 'Білорусь', 'Bielorrusia'],
  ),
  'MD': (
    'moldova',
    ['Moldova', 'Moldova', 'Молдова', 'Moldova', 'Молдова', 'Moldavia'],
  ),
  'AM': (
    'armenia',
    ['Ermənistan', 'Armenia', 'Армения', 'Ermenistan', 'Вірменія', 'Armenia'],
  ),
  'MN': (
    'mongolia',
    ['Monqolustan', 'Mongolia', 'Монголия', 'Moğolistan', 'Монголія', 'Mongolia'],
  ),
  'IR': (
    'iran',
    ['İran', 'Iran', 'Иран', 'İran', 'Іран', 'Irán'],
  ),
  'IQ': (
    'iraq',
    ['İraq', 'Iraq', 'Ирак', 'Irak', 'Ірак', 'Irak'],
  ),
  'SY': (
    'syria',
    ['Suriya', 'Syria', 'Сирия', 'Suriye', 'Сирія', 'Siria'],
  ),
  'AE': (
    'uae',
    ['BƏƏ', 'UAE', 'ОАЭ', 'BAE', 'ОАЕ', 'EAU'],
  ),
  'SA': (
    'saudi_arabia',
    ['Səudiyyə Ərəbistanı', 'Saudi Arabia', 'Саудовская Аравия', 'Suudi Arabistan', 'Саудівська Аравія', 'Arabia Saudí'],
  ),
  'QA': (
    'qatar',
    ['Qətər', 'Qatar', 'Катар', 'Katar', 'Катар', 'Catar'],
  ),
  'KW': (
    'kuwait',
    ['Küveyt', 'Kuwait', 'Кувейт', 'Kuveyt', 'Кувейт', 'Kuwait'],
  ),
  'BH': (
    'bahrain',
    ['Bəhreyn', 'Bahrain', 'Бахрейн', 'Bahreyn', 'Бахрейн', 'Baréin'],
  ),
  'OM': (
    'oman',
    ['Oman', 'Oman', 'Оман', 'Umman', 'Оман', 'Omán'],
  ),
  'JO': (
    'jordan',
    ['İordaniya', 'Jordan', 'Иордания', 'Ürdün', 'Йорданія', 'Jordania'],
  ),
  'IL': (
    'israel',
    ['İsrail', 'Israel', 'Израиль', 'İsrail', 'Ізраїль', 'Israel'],
  ),
  'LB': (
    'lebanon',
    ['Livan', 'Lebanon', 'Ливан', 'Lübnan', 'Ліван', 'Líbano'],
  ),
  'EG': (
    'egypt',
    ['Misir', 'Egypt', 'Египет', 'Mısır', 'Єгипет', 'Egipto'],
  ),
  'MA': (
    'morocco',
    ['Mərakeş', 'Morocco', 'Марокко', 'Fas', 'Марокко', 'Marruecos'],
  ),
  'TN': (
    'tunisia',
    ['Tunis', 'Tunisia', 'Тунис', 'Tunus', 'Туніс', 'Túnez'],
  ),
  'DZ': (
    'algeria',
    ['Əlcəzair', 'Algeria', 'Алжир', 'Cezayir', 'Алжир', 'Argelia'],
  ),
  'ZA': (
    'south_africa',
    ['Cənubi Afrika', 'South Africa', 'ЮАР', 'Güney Afrika', 'ПАР', 'Sudáfrica'],
  ),
  'DE': (
    'germany',
    ['Almaniya', 'Germany', 'Германия', 'Almanya', 'Німеччина', 'Alemania'],
  ),
  'GB': (
    'united_kingdom',
    ['Böyük Britaniya', 'United Kingdom', 'Великобритания', 'Birleşik Krallık', 'Велика Британія', 'Reino Unido'],
  ),
  'FR': (
    'france',
    ['Fransa', 'France', 'Франция', 'Fransa', 'Франція', 'Francia'],
  ),
  'IT': (
    'italy',
    ['İtaliya', 'Italy', 'Италия', 'İtalya', 'Італія', 'Italia'],
  ),
  'ES': (
    'spain',
    ['İspaniya', 'Spain', 'Испания', 'İspanya', 'Іспанія', 'España'],
  ),
  'PT': (
    'portugal',
    ['Portuqaliya', 'Portugal', 'Португалия', 'Portekiz', 'Португалія', 'Portugal'],
  ),
  'NL': (
    'netherlands',
    ['Niderland', 'Netherlands', 'Нидерланды', 'Hollanda', 'Нідерланди', 'Países Bajos'],
  ),
  'BE': (
    'belgium',
    ['Belçika', 'Belgium', 'Бельгия', 'Belçika', 'Бельгія', 'Bélgica'],
  ),
  'LU': (
    'luxembourg',
    ['Lüksemburq', 'Luxembourg', 'Люксембург', 'Lüksemburg', 'Люксембург', 'Luxemburgo'],
  ),
  'CH': (
    'switzerland',
    ['İsveçrə', 'Switzerland', 'Швейцария', 'İsviçre', 'Швейцарія', 'Suiza'],
  ),
  'AT': (
    'austria',
    ['Avstriya', 'Austria', 'Австрия', 'Avusturya', 'Австрія', 'Austria'],
  ),
  'IE': (
    'ireland',
    ['İrlandiya', 'Ireland', 'Ирландия', 'İrlanda', 'Ірландія', 'Irlanda'],
  ),
  'IS': (
    'iceland',
    ['İslandiya', 'Iceland', 'Исландия', 'İzlanda', 'Ісландія', 'Islandia'],
  ),
  'SE': (
    'sweden',
    ['İsveç', 'Sweden', 'Швеция', 'İsveç', 'Швеція', 'Suecia'],
  ),
  'NO': (
    'norway',
    ['Norveç', 'Norway', 'Норвегия', 'Norveç', 'Норвегія', 'Noruega'],
  ),
  'DK': (
    'denmark',
    ['Danimarka', 'Denmark', 'Дания', 'Danimarka', 'Данія', 'Dinamarca'],
  ),
  'FI': (
    'finland',
    ['Finlandiya', 'Finland', 'Финляндия', 'Finlandiya', 'Фінляндія', 'Finlandia'],
  ),
  'EE': (
    'estonia',
    ['Estoniya', 'Estonia', 'Эстония', 'Estonya', 'Естонія', 'Estonia'],
  ),
  'LV': (
    'latvia',
    ['Latviya', 'Latvia', 'Латвия', 'Letonya', 'Латвія', 'Letonia'],
  ),
  'LT': (
    'lithuania',
    ['Litva', 'Lithuania', 'Литва', 'Litvanya', 'Литва', 'Lituania'],
  ),
  'PL': (
    'poland',
    ['Polşa', 'Poland', 'Польша', 'Polonya', 'Польща', 'Polonia'],
  ),
  'CZ': (
    'czechia',
    ['Çexiya', 'Czechia', 'Чехия', 'Çekya', 'Чехія', 'Chequia'],
  ),
  'SK': (
    'slovakia',
    ['Slovakiya', 'Slovakia', 'Словакия', 'Slovakya', 'Словаччина', 'Eslovaquia'],
  ),
  'HU': (
    'hungary',
    ['Macarıstan', 'Hungary', 'Венгрия', 'Macaristan', 'Угорщина', 'Hungría'],
  ),
  'SI': (
    'slovenia',
    ['Sloveniya', 'Slovenia', 'Словения', 'Slovenya', 'Словенія', 'Eslovenia'],
  ),
  'HR': (
    'croatia',
    ['Xorvatiya', 'Croatia', 'Хорватия', 'Hırvatistan', 'Хорватія', 'Croacia'],
  ),
  'RS': (
    'serbia',
    ['Serbiya', 'Serbia', 'Сербия', 'Sırbistan', 'Сербія', 'Serbia'],
  ),
  'ME': (
    'montenegro',
    ['Monteneqro', 'Montenegro', 'Черногория', 'Karadağ', 'Чорногорія', 'Montenegro'],
  ),
  'RO': (
    'romania',
    ['Rumıniya', 'Romania', 'Румыния', 'Romanya', 'Румунія', 'Rumania'],
  ),
  'BG': (
    'bulgaria',
    ['Bolqarıstan', 'Bulgaria', 'Болгария', 'Bulgaristan', 'Болгарія', 'Bulgaria'],
  ),
  'GR': (
    'greece',
    ['Yunanıstan', 'Greece', 'Греция', 'Yunanistan', 'Греція', 'Grecia'],
  ),
  'CY': (
    'cyprus',
    ['Kipr', 'Cyprus', 'Кипр', 'Kıbrıs', 'Кіпр', 'Chipre'],
  ),
  'MT': (
    'malta',
    ['Malta', 'Malta', 'Мальта', 'Malta', 'Мальта', 'Malta'],
  ),
  'US': (
    'usa',
    ['ABŞ', 'USA', 'США', 'ABD', 'США', 'EE. UU.'],
  ),
  'CA': (
    'canada',
    ['Kanada', 'Canada', 'Канада', 'Kanada', 'Канада', 'Canadá'],
  ),
  'MX': (
    'mexico',
    ['Meksika', 'Mexico', 'Мексика', 'Meksika', 'Мексика', 'México'],
  ),
  'BR': (
    'brazil',
    ['Braziliya', 'Brazil', 'Бразилия', 'Brezilya', 'Бразилія', 'Brasil'],
  ),
  'AR': (
    'argentina',
    ['Argentina', 'Argentina', 'Аргентина', 'Arjantin', 'Аргентина', 'Argentina'],
  ),
  'CN': (
    'china',
    ['Çin', 'China', 'Китай', 'Çin', 'Китай', 'China'],
  ),
  'HK': (
    'hong_kong',
    ['Honkonq', 'Hong Kong', 'Гонконг', 'Hong Kong', 'Гонконг', 'Hong Kong'],
  ),
  'JP': (
    'japan',
    ['Yaponiya', 'Japan', 'Япония', 'Japonya', 'Японія', 'Japón'],
  ),
  'KR': (
    'south_korea',
    ['Cənubi Koreya', 'South Korea', 'Южная Корея', 'Güney Kore', 'Південна Корея', 'Corea del Sur'],
  ),
  'IN': (
    'india',
    ['Hindistan', 'India', 'Индия', 'Hindistan', 'Індія', 'India'],
  ),
  'PK': (
    'pakistan',
    ['Pakistan', 'Pakistan', 'Пакистан', 'Pakistan', 'Пакистан', 'Pakistán'],
  ),
  'AF': (
    'afghanistan',
    ['Əfqanıstan', 'Afghanistan', 'Афганистан', 'Afganistan', 'Афганістан', 'Afganistán'],
  ),
  'LK': (
    'sri_lanka',
    ['Şri-Lanka', 'Sri Lanka', 'Шри-Ланка', 'Sri Lanka', 'Шрі-Ланка', 'Sri Lanka'],
  ),
  'MV': (
    'maldives',
    ['Maldiv adaları', 'Maldives', 'Мальдивы', 'Maldivler', 'Мальдіви', 'Maldivas'],
  ),
  'TH': (
    'thailand',
    ['Tailand', 'Thailand', 'Таиланд', 'Tayland', 'Таїланд', 'Tailandia'],
  ),
  'VN': (
    'vietnam',
    ['Vyetnam', 'Vietnam', 'Вьетнам', 'Vietnam', "В'єтнам", 'Vietnam'],
  ),
  'MY': (
    'malaysia',
    ['Malayziya', 'Malaysia', 'Малайзия', 'Malezya', 'Малайзія', 'Malasia'],
  ),
  'SG': (
    'singapore',
    ['Sinqapur', 'Singapore', 'Сингапур', 'Singapur', 'Сінгапур', 'Singapur'],
  ),
  'ID': (
    'indonesia',
    ['İndoneziya', 'Indonesia', 'Индонезия', 'Endonezya', 'Індонезія', 'Indonesia'],
  ),
  'AU': (
    'australia',
    ['Avstraliya', 'Australia', 'Австралия', 'Avustralya', 'Австралія', 'Australia'],
  ),
};
