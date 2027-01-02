/// A day beyond the end of a month is clamped to its last day.
DateTime hrMonthlyDue(DateTime month, int day) {
  final last = DateTime(month.year, month.month + 1, 0).day;
  return DateTime(month.year, month.month, day.clamp(1, last));
}

({DateTime start, DateTime end}) hrMonthlyCycle(DateTime month, int day) {
  final prior = hrMonthlyDue(DateTime(month.year, month.month - 1), day);
  return (
    start: DateTime(prior.year, prior.month, prior.day + 1),
    end: hrMonthlyDue(month, day),
  );
}

double hrMonthlyPayShare(
  DateTime start,
  DateTime end,
  int day,
  double divisor,
) {
  final cycle = hrMonthlyCycle(end, day);
  if (start == cycle.start && end == cycle.end) return 1;
  final days =
      DateTime.utc(
        end.year,
        end.month,
        end.day,
      ).difference(DateTime.utc(start.year, start.month, start.day)).inDays +
      1;
  return (days / divisor).clamp(0.0, 1.0);
}
