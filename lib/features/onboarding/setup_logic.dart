const setupSteps = [
  'Punto de partida',
  'Cuentas y efectivo',
  'Tarjetas',
  'Préstamos por pagar',
  'Revisión final',
];

class SetupProgress {
  SetupProgress({
    required this.date,
    this.step = 0,
    Set<int>? reviewed,
    this.completed = false,
  }) : reviewed = reviewed ?? {};
  DateTime date;
  int step;
  final Set<int> reviewed;
  bool completed;
  bool get ready => [0, 1, 2, 3].every(reviewed.contains);
  void review(int index, bool value) {
    if (index < 0 || index > 3) return;
    if (value)
      reviewed.add(index);
    else
      reviewed.remove(index);
    if (!ready) completed = false;
  }

  void changeDate(DateTime value) {
    date = DateTime(value.year, value.month, value.day);
    reviewed.clear();
    completed = false;
  }

  void finish() {
    if (!ready) throw StateError('Revisa todos los pasos.');
    completed = true;
  }

  Map<String, dynamic> toJson() => {
    'date': date.toIso8601String(),
    'step': step,
    'reviewed': reviewed.toList(),
    'completed': completed,
  };
  factory SetupProgress.fromJson(Map<String, dynamic> data, DateTime today) {
    final parsed = DateTime.tryParse('${data['date']}');
    final valid =
        parsed != null &&
        parsed.year >= 2000 &&
        !parsed.isAfter(DateTime(today.year, today.month, today.day));
    final progress = SetupProgress(
      date: valid
          ? DateTime(parsed.year, parsed.month, parsed.day)
          : DateTime(today.year, today.month, today.day),
      step: data['step'] is int ? (data['step'] as int).clamp(0, 4) : 0,
    );
    if (valid && data['reviewed'] is List)
      for (final value in data['reviewed'] as List) {
        if (value is int && value >= 0 && value <= 3)
          progress.reviewed.add(value);
      }
    progress.completed = data['completed'] == true && progress.ready;
    return progress;
  }
}
