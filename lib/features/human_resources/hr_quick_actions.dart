import 'hr_calculations.dart';
import 'hr_holidays.dart';

List<HrData> hrQuickPaidHolidays(
  String date,
  List<HrData> holidays, {
  HrData? company,
  dynamic branch,
}) {
  final parsed = DateTime.tryParse(date);
  if (parsed == null) return [];
  return hrCalendarRows(parsed.year, holidays, company: company)
      .where(
        (r) =>
            r['holiday_on'] == date &&
            r['pay_rule'] == 'paid' &&
            (r['calendar_reference'] != true || r['legal_reference'] == true) &&
            (hrBranchKey(r['scope_branch']).isEmpty ||
                hrBranchKey(r['scope_branch']) == hrBranchKey(branch)),
      )
      .toList();
}

bool hrQuickEmployed(HrData worker, String date) {
  final hire = (worker['hired_on'] ?? '').toString();
  final end = (worker['ended_on'] ?? '').toString();
  return hire.isNotEmpty &&
      date.compareTo(hire) >= 0 &&
      (end.isEmpty || date.compareTo(end) <= 0);
}

String hrQuickDayOffKind({
  required bool deduct,
  required String date,
  required String today,
}) => !deduct
    ? 'permission'
    : date.compareTo(today) > 0
    ? 'vacation_planned'
    : 'vacation_taken';

/// Full or half day, no duplicate days, and only real attendance counts.
/// Assumed attendance and suggested absences are superseded by the DB trigger.
String? hrQuickDayOffConflict(
  List<HrData> rows,
  double days,
  double dailyHours,
) {
  if (days != 0.5 && days != 1)
    return 'Selecciona medio día o un día completo.';
  if (rows.any(
    (r) => const {
      'vacation_taken',
      'vacation_planned',
      'permission',
      'rest',
      'absence',
      'sick_leave',
      'holiday_work',
    }.contains(r['kind']),
  )) {
    return 'Ya hay un descanso, ausencia o incidencia incompatible en esta fecha. Revisa el calendario.';
  }
  final realHours = rows
      .where((r) => r['kind'] == 'attendance')
      .fold<double>(0, (sum, r) => sum + hrNum(r['quantity']));
  final overtime = rows.any(
    (r) => r['kind'] == 'overtime' && hrNum(r['quantity']) > 0,
  );
  if (realHours > 0 || overtime) {
    if (dailyHours <= 0 ||
        overtime ||
        realHours + days * dailyHours > dailyHours + .000001) {
      return 'El descanso coincide con trabajo registrado. Revisa la asistencia antes de continuar.';
    }
  }
  return null;
}
