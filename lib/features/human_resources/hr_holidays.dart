import 'hr_calculations.dart';

const hrHolidayTypes = {
  'national': 'Nacional',
  'local': 'Municipal',
  'company': 'Empresa',
  'special': 'Asueto especial',
};
const hrHolidayRules = {
  'paid': 'Descanso remunerado',
  'vacation': 'A cuenta de vacaciones',
  'informational': 'Informativo (sin recargo automático)',
};
const hrNIHolidaySource =
    'Ley 185 art. 66; Ley 1118 (20/05/2022); Ley 1272 (20/01/2026)';

/// Gregorian Easter (Meeus/Jones/Butcher), UTC calendar date.
DateTime hrEaster(int year) {
  final a = year % 19, b = year ~/ 100, c = year % 100, d = b ~/ 4, e = b % 4;
  final f = (b + 8) ~/ 25, g = (b - f + 1) ~/ 3;
  final h = (19 * a + b - d - g + 15) % 30, i = c ~/ 4, k = c % 4;
  final l = (32 + 2 * e + 2 * i - h - k) % 7, m = (a + 11 * h + 22 * l) ~/ 451;
  final n = h + l - 7 * m + 114;
  return DateTime.utc(year, n ~/ 31, n % 31 + 1);
}

List<HrData> hrNicaraguaHolidays(
  int year, {
  String? managuaBranch,
  bool managuaAll = false,
}) {
  if (year < 2022 || year > 2100)
    throw ArgumentError('Selecciona un año entre 2022 y 2100.');
  final result = <HrData>[];
  void add(
    DateTime date,
    String name, {
    String type = 'national',
    String scope = '',
    String? source,
  }) {
    result.add({
      'holiday_on': hrIso(date),
      'name': name,
      'holiday_type': type,
      'scope_branch': scope.trim(),
      'pay_rule': 'paid',
      'pay_factor': null,
      'notes': source ?? hrNIHolidaySource,
    });
  }

  void fixed(int month, int day, String name) =>
      add(DateTime.utc(year, month, day), name);
  fixed(1, 1, 'Año Nuevo');
  // Ley 1272 entró en vigor el 20/01/2026: no retrotraer el 18/01/2026.
  if (year >= 2027) fixed(1, 18, 'Natalicio de Rubén Darío');
  if (year >= 2026) {
    fixed(2, 2, 'Día Nacional de la Reconciliación y la Paz');
    fixed(2, 21, 'Conmemoración de Augusto C. Sandino');
  }
  final easter = hrEaster(year);
  add(easter.subtract(const Duration(days: 3)), 'Jueves Santo');
  add(easter.subtract(const Duration(days: 2)), 'Viernes Santo');
  fixed(5, 1, 'Día Internacional de los Trabajadores');
  fixed(5, 30, 'Día de la Madre');
  fixed(7, 19, 'Aniversario de la Revolución');
  fixed(9, 14, 'Batalla de San Jacinto');
  fixed(9, 15, 'Día de la Independencia');
  if (year >= 2026) fixed(11, 8, 'Conmemoración de Carlos Fonseca');
  fixed(12, 8, 'Inmaculada Concepción');
  fixed(12, 25, 'Navidad');
  if (managuaAll ||
      (managuaBranch != null && managuaBranch.trim().isNotEmpty)) {
    for (final day in [1, 10])
      add(
        DateTime.utc(year, 8, day),
        'Fiestas de Santo Domingo (Managua)',
        type: 'local',
        scope: managuaAll ? '' : managuaBranch!,
        source: 'Ley 185, art. 67; municipio de Managua.',
      );
  }
  result.sort((a, b) => '${a['holiday_on']}'.compareTo('${b['holiday_on']}'));
  return result;
}

String hrBranchKey(Object? value) =>
    (value ?? '').toString().trim().toLowerCase();
String hrHolidayKey(HrData r) =>
    '${r['holiday_on']}|${hrBranchKey(r['scope_branch'])}';
List<HrData> hrApplicableHolidays(
  List<HrData> holidays,
  String date,
  Object? branch,
) => holidays
    .where(
      (r) =>
          r['holiday_on'] == date &&
          (hrBranchKey(r['scope_branch']).isEmpty ||
              hrBranchKey(r['scope_branch']) == hrBranchKey(branch)),
    )
    .toList();

/// Suggested days only; never mandatory or automatically deducted.
List<HrData> hrOptionalVacationDays(int year) {
  if (year < 2022 || year > 2100) return [];
  final easter = hrEaster(year);
  final legal = hrNicaraguaHolidays(year).map((r) => r['holiday_on']).toSet();
  final candidates = <DateTime, String>{
    if (year == 2027)
      DateTime.utc(year, 1, 2): 'Descanso fin de año (sector público)',
    if (year == 2027)
      DateTime.utc(year, 1, 3):
          'Descanso fin de año (sector público, si es laborable)',
    easter.subtract(const Duration(days: 6)): 'Lunes Santo',
    easter.subtract(const Duration(days: 5)): 'Martes Santo',
    easter.subtract(const Duration(days: 4)): 'Miércoles Santo',
    easter.subtract(const Duration(days: 1)): 'Sábado Santo (si es laborable)',
    easter.add(const Duration(days: 1)): 'Lunes de Pascua',
    DateTime.utc(year, 12, 24): 'Nochebuena',
    DateTime.utc(year, 12, 31): 'Fin de año',
  };
  return [
    for (final entry in candidates.entries)
      if (!legal.contains(hrIso(entry.key)))
        {
          'holiday_on': hrIso(entry.key),
          'name': entry.value,
          'holiday_type': 'special',
          'scope_branch': '',
          'pay_rule': 'vacation',
          'vacation_days': 1.0,
          'pay_factor': null,
          'notes': entry.key.month == 1 && year == 2027
              ? 'Período de descanso de fin de año anunciado para instituciones públicas hasta el 3 de enero de 2027. Para sector privado, verificar acuerdo y jornada; no es feriado obligatorio.'
              : 'Propuesta opcional según jornada, acuerdo o disposición aplicable. No es feriado obligatorio.',
        },
  ];
}

const hrCountries = {
  'NI': 'Nicaragua',
  'CR': 'Costa Rica',
  'HN': 'Honduras',
  'SV': 'El Salvador',
  'GT': 'Guatemala',
  'PA': 'Panamá',
  'BZ': 'Belice',
  'MX': 'México',
  'US': 'Estados Unidos',
  'DO': 'República Dominicana',
  'CO': 'Colombia',
  'OT': 'Otro país',
};
const hrNicaraguaDepartments = [
  'Boaco',
  'Carazo',
  'Chinandega',
  'Chontales',
  'Estelí',
  'Granada',
  'Jinotega',
  'León',
  'Madriz',
  'Managua',
  'Masaya',
  'Matagalpa',
  'Nueva Segovia',
  'Rivas',
  'Río San Juan',
  'Costa Caribe Norte',
  'Costa Caribe Sur',
];
bool hrCompanyIsNicaragua(HrData? company) =>
    (company?['country_code'] ?? 'NI') == 'NI';
bool hrCompanyIsManagua(HrData? company) =>
    hrCompanyIsNicaragua(company) &&
    hrBranchKey(company?['location_department']) == 'managua' &&
    hrBranchKey(company?['location_municipality']) == 'managua';
String hrCompanyLocation(HrData? company) => [
  (company?['country_code'] == 'OT')
      ? (company?['country_name'])
      : hrCountries[company?['country_code'] ?? 'NI'],
  company?['location_department'],
  company?['location_municipality'],
].where((v) => v != null && v.toString().trim().isNotEmpty).join(' · ');
List<HrData> hrCompanyLegalHolidays(int year, HrData? company) =>
    !hrCompanyIsNicaragua(company) || year < 2022 || year > 2100
    ? []
    : hrNicaraguaHolidays(year, managuaAll: hrCompanyIsManagua(company));

/// Legal days are derived by location; optional references have no effect.
List<HrData> hrCalendarRows(int year, List<HrData> saved, {HrData? company}) {
  final keys = saved.map(hrHolidayKey).toSet();
  return [
    ...saved.where(
      (r) => (r['holiday_on'] ?? '').toString().startsWith('$year-'),
    ),
    if (year >= 2022 && year <= 2100)
      for (final r in [
        ...hrCompanyLegalHolidays(year, company),
        if (hrCompanyIsNicaragua(company)) ...hrOptionalVacationDays(year),
      ])
        if (!keys.contains(hrHolidayKey(r)) ||
            (r['pay_rule'] == 'paid' &&
                !saved.any(
                  (x) =>
                      hrHolidayKey(x) == hrHolidayKey(r) &&
                      x['pay_rule'] == 'paid' &&
                      x['holiday_type'] == r['holiday_type'],
                )))
          {
            ...r,
            'calendar_reference': true,
            'legal_reference': r['pay_rule'] == 'paid',
          },
  ]..sort((a, b) => '${a['holiday_on']}'.compareTo('${b['holiday_on']}'));
}
