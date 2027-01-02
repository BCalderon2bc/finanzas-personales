import 'hr_calculations.dart';
import 'hr_holidays.dart';

List<HrData> hrWorkerRows(List<HrData> rows, Object? workerId) =>
    rows.where((r) => r['employee_id'] == workerId).toList();

bool hrInMonth(Object? date, DateTime month) => (date ?? '')
    .toString()
    .startsWith('${month.year}-${month.month.toString().padLeft(2, '0')}-');

int? hrClockMinutes(String raw) {
  final m = RegExp(r'^(\d{2}):(\d{2})$').firstMatch(raw.trim());
  if (m == null) return null;
  final h = int.parse(m[1]!), min = int.parse(m[2]!);
  return h < 24 && min < 60 ? h * 60 + min : null;
}

double? hrWorkedHours(
  String start,
  String end,
  int pause, {
  bool overnight = false,
}) {
  final a = hrClockMinutes(start), b = hrClockMinutes(end);
  if (a == null || b == null || pause < 0) return null;
  final elapsed = b - a + (overnight ? 1440 : 0);
  if (elapsed <= pause || elapsed > 1440) return null;
  return ((elapsed - pause) * 100 / 60).round() / 100;
}

Map<String, double> hrAttendanceTotals(List<HrData> events, {HrData? company}) {
  final attendance = events.where((r) => r['kind'] == 'attendance');
  double sum(String kind) => events
      .where((r) => r['kind'] == kind)
      .fold<double>(0, (s, r) => s + hrNum(r['quantity']));
  return {
    'present_days': attendance
        .map((r) => r['event_on'])
        .toSet()
        .length
        .toDouble(),
    'hours': sum('attendance'),
    'absence': sum('absence'),
    'assumed_hours': sum('attendance_assumed'),
    'suggested_absence': sum('absence_suggested'),
    'vacation': events.fold<double>(
      0,
      (s, r) => s + hrVacationTakenDays(r, company: company),
    ),
    'permission': sum('permission'),
    'sick': sum('sick_leave'),
    'overtime': sum('overtime'),
    'late_minutes': attendance.fold<double>(
      0,
      (s, r) => s + hrNum(r['late_minutes']),
    ),
  };
}

List<String> hrVacationDates(
  DateTime from,
  DateTime through, {
  required bool includeSaturday,
  required bool includeSunday,
  required Set<String> excluded,
}) {
  final a = DateTime.utc(from.year, from.month, from.day);
  final b = DateTime.utc(through.year, through.month, through.day);
  if (b.isBefore(a) || b.difference(a).inDays > 365) return [];
  return [
    for (var d = a; !d.isAfter(b); d = d.add(const Duration(days: 1)))
      if ((includeSaturday || d.weekday != DateTime.saturday) &&
          (includeSunday || d.weekday != DateTime.sunday) &&
          !excluded.contains(hrIso(d)))
        hrIso(d),
  ];
}

/// Default 2.5 days per complete calendar month; partial months proportional.
/// Explicit historical rates above 30 days/year remain configurable.
double? hrAutomaticVacationAccrual({
  required String from,
  required String through,
  required List<HrData> policies,
}) {
  final rows = <HrData>[
    if (hrEffective(policies, from) == null)
      {'effective_on': from, 'vacation_days_year': 30},
    for (final p in policies)
      {
        ...p,
        'vacation_days_year': hrNum(p['vacation_days_year']) < 30
            ? 30
            : hrNum(p['vacation_days_year']),
      },
  ];
  return hrAccrual(
    from: from,
    through: through,
    policies: rows,
    annualField: 'vacation_days_year',
  );
}

/// Annual planning is separate from earned vacation and never posts credits.
class HrVacationYearProjection {
  const HrVacationYearProjection({
    required this.year,
    required this.end,
    required this.annualAccrual,
    required this.earned,
    required this.actualBalance,
    required this.futureAccrual,
  });
  final int year;
  final String end;
  final double annualAccrual, earned, actualBalance, futureAccrual;
  double get advanced => actualBalance < -0.000001 ? -actualBalance : 0;
  double get projectedBalance => actualBalance + futureAccrual;
}

HrVacationYearProjection? hrVacationYearProjection({
  required String opening,
  required String asOf,
  String? employmentEnd,
  required double actualBalance,
  required List<HrData> policies,
}) {
  final date = hrUtc(asOf);
  final starts = hrUtc(opening);
  final last = employmentEnd == null || employmentEnd.isEmpty
      ? DateTime.utc(date.year, 12, 31)
      : hrMin(DateTime.utc(date.year, 12, 31), hrUtc(employmentEnd));
  final cutoff = hrMin(date, last);
  final first = hrMax(DateTime.utc(date.year), starts);
  if (last.isBefore(first) ||
      cutoff.isBefore(first) ||
      !actualBalance.isFinite) {
    return null;
  }
  double? accrual(DateTime a, DateTime b) => hrAutomaticVacationAccrual(
    from: hrIso(a),
    through: hrIso(b),
    policies: policies,
  );
  final annual = accrual(first, last);
  final earned = accrual(first, cutoff);
  final future = accrual(cutoff.add(const Duration(days: 1)), last);
  if (annual == null || earned == null || future == null) return null;
  return HrVacationYearProjection(
    year: date.year,
    end: hrIso(last),
    annualAccrual: annual,
    earned: earned,
    actualBalance: actualBalance,
    futureAccrual: future,
  );
}

List<int>? hrParseWeekdays(String input) {
  final list = input
      .trim()
      .split(',')
      .map((x) => int.tryParse(x.trim()))
      .toList();
  if (list.isEmpty || list.any((n) => n == null || n < 1 || n > 7)) return null;
  return list.cast<int>().toSet().toList()..sort();
}

double hrVacationTakenDays(HrData row, {HrData? company}) {
  final quantity = hrNum(row['quantity']);
  if (row['kind'] != 'vacation_taken') return 0;
  final date = DateTime.tryParse((row['event_on'] ?? '').toString());
  if (quantity <= 1 &&
      date != null &&
      date.year >= 2022 &&
      date.year <= 2100 &&
      hrCompanyLegalHolidays(
        date.year,
        company,
      ).any((h) => h['holiday_on'] == hrIso(date)))
    return 0;
  return quantity;
}

/// El control del calendario puede comenzar después de la contratación.
String hrRestControlStart(String hiredOn, String? configuredStart) {
  final start = DateTime.tryParse(configuredStart ?? '');
  if (start == null) return hiredOn;
  final iso = hrIso(start);
  return iso.compareTo(hiredOn) > 0 ? iso : hiredOn;
}

/// Una fecha puede tener fracciones de distintos motivos, pero nunca más de
/// un día libre. Los descansos automáticos son calculados, no marcaciones reales.
class HrFreeDay {
  const HrFreeDay(
    this.date,
    this.confirmed,
    this.expected,
    this.conflict, {
    this.holidayName,
    this.automatic = const {},
  });
  final String date;
  final String? holidayName;
  final Map<String, double> confirmed, expected, automatic;
  final bool conflict;
  double get confirmedDays => confirmed.values.fold(0.0, (a, b) => a + b);
  double get expectedDays => expected.values.fold(0.0, (a, b) => a + b);
  double get automaticDays => automatic.values.fold(0.0, (a, b) => a + b);
}

class HrFreeSummary {
  const HrFreeSummary(this.days, this.chargedVacation, this.legacyExtra);
  final List<HrFreeDay> days;

  /// Total de disfrutes según el saldo existente (puede incluir registros
  /// históricos agrupados que no identifican todas sus fechas).
  final double chargedVacation, legacyExtra;
  double confirmed(String kind) =>
      days.fold(0.0, (s, d) => s + (d.confirmed[kind] ?? 0));
  double expected(String kind) =>
      days.fold(0.0, (s, d) => s + (d.expected[kind] ?? 0));
  double get confirmedTotal => days.fold(0.0, (s, d) => s + d.confirmedDays);
  double get expectedTotal => days.fold(0.0, (s, d) => s + d.expectedDays);
  double automatic(String kind) =>
      days.fold(0.0, (s, d) => s + (d.automatic[kind] ?? 0));
  double get automaticTotal => days.fold(0.0, (s, d) => s + d.automaticDays);
  double get estimatedTotal => confirmedTotal + expectedTotal + automaticTotal;
}

const hrFreeLabels = {
  'vacation': 'Vacaciones',
  'holiday': 'Feriado remunerado',
  'weekly': 'Descanso semanal',
  'permission': 'Permiso',
  'rest': 'Otro descanso registrado',
};

HrFreeSummary hrFreeDaysSummary({
  required String from,
  required String through,
  required List<HrData> events,
  required List<HrData> holidays,
  required HrData? company,
  required Object? branch,
  required Set<int> weekdays,
  required List<HrData> policies,
  String? accrualStart,
  String? controlStart,
  bool autoRest = false,
}) {
  final first = hrUtc(from), last = hrUtc(through);
  if (last.isBefore(first)) return const HrFreeSummary([], 0, 0);
  final grouped = <String, List<HrData>>{};
  double charged = 0, legacyExtra = 0;
  for (final event in events) {
    final date = (event['event_on'] ?? '').toString();
    if (date.compareTo(from) < 0 || date.compareTo(through) > 0) continue;
    (grouped[date] ??= []).add(event);
    if (event['kind'] == 'vacation_taken') {
      final qty = hrVacationTakenDays(event, company: company);
      if (accrualStart == null || date.compareTo(accrualStart) >= 0) {
        charged += qty;
      }
      if (qty > 1) legacyExtra += qty - 1;
    }
  }
  final paid = <String, String>{
    for (var year = first.year; year <= last.year; year++)
      for (final h in hrCompanyLegalHolidays(year, company))
        h['holiday_on'].toString(): (h['name'] ?? 'Feriado remunerado')
            .toString(),
    for (final h in holidays)
      if (h['pay_rule'] == 'paid' &&
          (hrBranchKey(h['scope_branch']).isEmpty ||
              hrBranchKey(h['scope_branch']) == hrBranchKey(branch)))
        h['holiday_on'].toString(): (h['name'] ?? 'Feriado remunerado')
            .toString(),
  };
  final days = <HrFreeDay>[];
  for (
    var date = first;
    !date.isAfter(last);
    date = date.add(const Duration(days: 1))
  ) {
    final iso = hrIso(date);
    final rows = grouped[iso] ?? const <HrData>[];
    double quantity(String kind) => rows
        .where((r) => r['kind'] == kind)
        .fold(
          0.0,
          (s, r) => s + hrNum(r['quantity']).clamp(0.0, double.infinity),
        );
    final holiday = paid.containsKey(iso);
    final weekly = weekdays.isNotEmpty && !weekdays.contains(date.weekday);
    final hours = quantity('attendance');
    final worked =
        hours > 0 || quantity('holiday_work') > 0 || quantity('overtime') > 0;
    final absence = quantity('absence') > 0 || quantity('sick_leave') > 0;
    final vacation = quantity('vacation_taken');
    final permission = quantity('permission');
    final rest = quantity('rest');
    final confirmed = <String, double>{},
        expected = <String, double>{},
        automatic = <String, double>{};
    var remaining = 1.0;
    // No se presupone media jornada sin conocer el horario.
    final daily = worked && hours > 0
        ? hrNum(hrEffective(policies, iso)?['daily_hours'])
        : 0.0;
    if (worked && daily > 0 && hours > 0) {
      remaining = (1 - hours / daily).clamp(0.0, 1.0);
    } else if (worked &&
        (quantity('holiday_work') > 0 ||
            quantity('overtime') > 0 ||
            daily <= 0)) {
      remaining = 0;
    }
    final declared = vacation + permission + rest;
    final conflict =
        declared > 1 ||
        (worked && declared > remaining + 0.000001) ||
        (absence && declared > 0);
    void add(Map<String, double> target, String kind, double value) {
      final amount = value.clamp(0.0, remaining).toDouble();
      if (amount > 0) {
        target[kind] = (target[kind] ?? 0) + amount;
        remaining -= amount;
      }
    }

    if (holiday) {
      add(confirmed, 'holiday', vacation + rest);
    } else {
      add(confirmed, 'vacation', vacation);
      add(confirmed, weekly ? 'weekly' : 'rest', rest);
    }
    add(confirmed, 'permission', permission);
    // Una ausencia o un subsidio no prueba un descanso voluntario.
    // La asistencia esperada no es evidencia de trabajo real.
    if (!worked &&
        !absence &&
        quantity('vacation_planned') == 0 &&
        remaining > 0 &&
        (controlStart == null || iso.compareTo(controlStart) >= 0)) {
      final target = autoRest ? automatic : expected;
      if (holiday) {
        add(target, 'holiday', remaining);
      } else if (weekly) {
        add(target, 'weekly', remaining);
      }
    }
    if (confirmed.isNotEmpty ||
        expected.isNotEmpty ||
        automatic.isNotEmpty ||
        conflict) {
      days.add(
        HrFreeDay(
          iso,
          confirmed,
          expected,
          conflict,
          holidayName: paid[iso],
          automatic: automatic,
        ),
      );
    }
  }
  return HrFreeSummary(days.reversed.toList(), charged, legacyExtra);
}
