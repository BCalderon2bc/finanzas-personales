import 'package:flutter/material.dart';
import 'hr_calculations.dart';
import 'hr_employee_logic.dart';
import 'hr_calendar.dart';

class HrEmployeeCalendar extends StatelessWidget {
  const HrEmployeeCalendar({
    super.key,
    required this.month,
    required this.selectedDay,
    required this.events,
    required this.holidays,
    required this.onDay,
    this.company,
    this.weekdays = const {},
    this.controlStart,
    this.employmentEnd,
  });
  final DateTime month, selectedDay;
  final List<HrData> events, holidays;
  final HrData? company;
  final Set<int> weekdays;
  final String? controlStart, employmentEnd;
  final ValueChanged<DateTime> onDay;

  static const labels = {
    'attendance': 'Asistencia',
    'attendance_assumed': 'Asistencia esperada',
    'absence_suggested': 'Ausencia sugerida',
    'absence': 'Ausencia',
    'vacation_taken': 'Vacaciones',
    'vacation_planned': 'Programadas',
    'permission': 'Permiso',
    'sick_leave': 'Subsidio',
    'overtime': 'Horas extras',
    'holiday_work': 'Feriado trabajado',
    'rest': 'Descanso registrado',
    'weekly_rest': 'Descanso semanal previsto',
  };
  static const colors = {
    'attendance': Color(0xff248447),
    'attendance_assumed': Color(0xff749b80),
    'absence_suggested': Color(0xffb88484),
    'absence': Color(0xffb3261e),
    'vacation_taken': Color(0xff1565C0),
    'vacation_planned': Color(0xffD9A11A),
    'permission': Color(0xff7451a6),
    'sick_leave': Color(0xff7451a6),
    'overtime': Color(0xff257e85),
    'holiday_work': Color(0xff146b9a),
    ...HrCalendar.colors,
    'rest': Color(0xff73808b),
    'weekly_rest': Color(0xff73808b),
  };
  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final first = DateTime(month.year, month.month);
    final offset = first.weekday - 1,
        count = DateTime(month.year, month.month + 1, 0).day;
    final rows = (offset + count + 6) ~/ 7;
    final monthEvents = events
        .where((e) => hrInMonth(e['event_on'], month))
        .toList();
    final totals = hrAttendanceTotals(monthEvents, company: company);
    bool weeklyRest(DateTime d) {
      final iso = hrIso(d);
      return weekdays.isNotEmpty &&
          !weekdays.contains(d.weekday) &&
          (controlStart == null || iso.compareTo(controlStart!) >= 0) &&
          (employmentEnd == null ||
              employmentEnd!.isEmpty ||
              iso.compareTo(employmentEnd!) <= 0) &&
          !monthEvents.any(
            (r) =>
                r['event_on'] == iso &&
                const [
                  'attendance',
                  'absence',
                  'holiday_work',
                  'overtime',
                  'vacation_taken',
                  'vacation_planned',
                  'rest',
                  'sick_leave',
                  'permission',
                ].contains(r['kind']),
          );
    }

    return Card(
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Wrap(
              spacing: 12,
              runSpacing: 8,
              children: [
                for (final entry in const {
                  'present_days': 'Días con asistencia',
                  'assumed_hours': 'Horas esperadas',
                  'suggested_absence': 'Ausencias sugeridas',
                  'hours': 'Horas trabajadas',
                  'absence': 'Ausencias (días)',
                  'vacation': 'Vacaciones (días)',
                  'overtime': 'Horas extras',
                  'late_minutes': 'Tardanza (min)',
                }.entries)
                  Text(
                    '${entry.value}: ${totals[entry.key]!.toStringAsFixed(entry.key == "hours" || entry.key == "vacation" || entry.key == "absence" ? 2 : 0)}',
                  ),
              ],
            ),
            const SizedBox(height: 8),
            Wrap(
              spacing: 8,
              runSpacing: 4,
              children: [
                for (final key in [
                  'attendance',
                  'attendance_assumed',
                  'absence_suggested',
                  'absence',
                  'vacation_taken',
                  'vacation_planned',
                  'permission',
                  ...HrCalendar.categoryLabels.keys,
                  'rest',
                  'weekly_rest',
                ])
                  Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(
                        HrCalendar.categoryIcons[key] ?? Icons.circle,
                        color: colors[key],
                        size: 14,
                      ),
                      const SizedBox(width: 4),
                      Flexible(
                        child: Text(
                          HrCalendar.categoryLabels[key] ?? labels[key]!,
                          style: Theme.of(context).textTheme.bodySmall,
                        ),
                      ),
                    ],
                  ),
              ],
            ),
            const SizedBox(height: 8),
            LayoutBuilder(
              builder: (context, box) {
                final scale = MediaQuery.textScalerOf(context).scale(14) / 14;
                final shortDays = box.maxWidth / 7 < 38 * scale;
                final cellHeight =
                    (25 + 24 * scale + (box.maxWidth > 560 ? 16 : 0)).clamp(
                      48.0,
                      120.0,
                    );
                return Column(
                  children: [
                    Row(
                      children: [
                        for (final d in [
                          'Lun',
                          'Mar',
                          'Mié',
                          'Jue',
                          'Vie',
                          'Sáb',
                          'Dom',
                        ])
                          Expanded(
                            child: Center(
                              child: Text(
                                shortDays ? d.substring(0, 1) : d,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: Theme.of(context).textTheme.labelSmall,
                              ),
                            ),
                          ),
                      ],
                    ),
                    for (int w = 0; w < rows; w++)
                      Row(
                        children: [
                          for (int col = 0; col < 7; col++)
                            Expanded(
                              child: Builder(
                                builder: (_) {
                                  final d = w * 7 + col - offset + 1;
                                  if (d < 1 || d > count)
                                    return SizedBox(height: cellHeight + 4);
                                  final date = DateTime(
                                        month.year,
                                        month.month,
                                        d,
                                      ),
                                      iso = hrIso(date);
                                  final ev = monthEvents
                                      .where((r) => r['event_on'] == iso)
                                      .toList();
                                  final hs = holidays
                                      .where((h) => h['holiday_on'] == iso)
                                      .toList();
                                  final marks = {
                                    for (final h in hs) HrCalendar.category(h),
                                    if (hs.isEmpty && weeklyRest(date))
                                      'weekly_rest',
                                    for (final r in ev)
                                      if (colors.containsKey(r['kind']))
                                        r['kind'] as String,
                                  };
                                  final chosen = hrIso(selectedDay) == iso;
                                  return Padding(
                                    padding: const EdgeInsets.all(2),
                                    child: Semantics(
                                      button: true,
                                      selected: chosen,
                                      label:
                                          '$d ${HrCalendar.months[month.month - 1]} · ${marks.map((m) => HrCalendar.categoryLabels[m] ?? labels[m] ?? m).join(', ')}',
                                      child: InkWell(
                                        onTap: () => onDay(date),
                                        borderRadius: BorderRadius.circular(7),
                                        child: Container(
                                          height: cellHeight,
                                          decoration: BoxDecoration(
                                            border: Border.all(
                                              color: chosen
                                                  ? scheme.primary
                                                  : scheme.outlineVariant,
                                              width: chosen ? 2 : 0.7,
                                            ),
                                            borderRadius: BorderRadius.circular(
                                              7,
                                            ),
                                            color: hs.isNotEmpty
                                                ? colors[HrCalendar.category(
                                                        hs.first,
                                                      )]!
                                                      .withValues(alpha: .22)
                                                : chosen
                                                ? scheme.primaryContainer
                                                : marks.isEmpty
                                                ? null
                                                : colors[marks.first]!
                                                      .withValues(alpha: .12),
                                          ),
                                          child: Column(
                                            mainAxisAlignment:
                                                MainAxisAlignment.center,
                                            children: [
                                              Text(
                                                '$d',
                                                style: Theme.of(
                                                  context,
                                                ).textTheme.labelMedium,
                                              ),
                                              Flexible(
                                                child: Wrap(
                                                  spacing: 2,
                                                  children: [
                                                    for (final mark
                                                        in marks.take(4))
                                                      Icon(
                                                        HrCalendar
                                                                .categoryIcons[mark] ??
                                                            Icons.circle,
                                                        size: 10,
                                                        color: colors[mark],
                                                      ),
                                                  ],
                                                ),
                                              ),
                                            ],
                                          ),
                                        ),
                                      ),
                                    ),
                                  );
                                },
                              ),
                            ),
                        ],
                      ),
                  ],
                );
              },
            ),
            const SizedBox(height: 8),
            Text(
              '${selectedDay.day} de ${HrCalendar.months[selectedDay.month - 1]}',
              style: Theme.of(context).textTheme.titleMedium,
            ),
            for (final h in holidays.where(
              (r) => r['holiday_on'] == hrIso(selectedDay),
            ))
              Text(
                '${h['name']} · ${HrCalendar.label(h)} · ${HrCalendar.status(h)}',
              ),
            if (weeklyRest(selectedDay))
              const Text('Descanso semanal previsto por la jornada.'),
            if (!monthEvents.any((r) => r['event_on'] == hrIso(selectedDay)))
              const Text('Sin incidencias registradas.'),
          ],
        ),
      ),
    );
  }
}
