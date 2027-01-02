import 'package:flutter/material.dart';
import 'hr_calculations.dart';

class HrCalendar extends StatelessWidget {
  const HrCalendar({
    super.key,
    required this.month,
    required this.selectedDay,
    required this.rows,
    required this.onMonth,
    required this.onDay,
    required this.onRow,
    required this.onAdd,
    required this.onConfirm,
    required this.disabled,
  });
  final DateTime month, selectedDay;
  final List<HrData> rows;
  final ValueChanged<DateTime> onMonth, onDay, onAdd;
  final ValueChanged<HrData> onRow, onConfirm;
  final bool disabled;

  static const months = [
    'Enero',
    'Febrero',
    'Marzo',
    'Abril',
    'Mayo',
    'Junio',
    'Julio',
    'Agosto',
    'Septiembre',
    'Octubre',
    'Noviembre',
    'Diciembre',
  ];
  static const colors = <String, Color>{
    'national': Color(0xff7B1FA2),
    'local': Color(0xff00838F),
    'vacation': Color(0xff689F38),
    'company': Color(0xffAD6700),
    'other': Color(0xff455A64),
  };
  static const categoryLabels = {
    'national': 'Nacional',
    'local': 'Municipal',
    'vacation': 'Vacaciones opcionales',
    'company': 'Empresa',
    'other': 'Otros asuetos',
  };
  static const categoryIcons = {
    'national': Icons.flag,
    'local': Icons.location_city,
    'vacation': Icons.beach_access,
    'company': Icons.business,
    'other': Icons.info_outline,
  };
  static String category(HrData r) => r['holiday_type'] == 'national'
      ? 'national'
      : r['pay_rule'] == 'vacation'
      ? 'vacation'
      : r['holiday_type'] == 'local'
      ? 'local'
      : r['holiday_type'] == 'company'
      ? 'company'
      : 'other';
  static String label(HrData r) => categoryLabels[category(r)]!;
  static String status(HrData r) => r['legal_reference'] == true
      ? 'Automático por ubicación'
      : r['calendar_reference'] == true
      ? 'Referencia sin registrar'
      : 'Registrado';

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context), scheme = theme.colorScheme;
    final monthRows = rows
        .where(
          (r) => (r['holiday_on'] ?? '').toString().startsWith(
            '${month.year}-${month.month.toString().padLeft(2, '0')}-',
          ),
        )
        .toList();
    final grouped = <String, List<HrData>>{};
    for (final r in monthRows) {
      (grouped[r['holiday_on'].toString()] ??= []).add(r);
    }
    final first = DateTime(month.year, month.month, 1);
    final offset = first.weekday - 1;
    final count = DateTime(month.year, month.month + 1, 0).day;
    final weeks = (offset + count + 6) ~/ 7;
    final selected = hrIso(selectedDay);
    final today = hrIso(DateTime.now());
    final dayRows = grouped[selected] ?? [];
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                IconButton(
                  tooltip: 'Mes anterior',
                  onPressed: month.year == 2022 && month.month == 1
                      ? null
                      : () => onMonth(DateTime(month.year, month.month - 1)),
                  icon: const Icon(Icons.chevron_left),
                ),
                Expanded(
                  child: TextButton(
                    onPressed: () async {
                      final years = List.generate(79, (i) => 2022 + i);
                      final year = await showDialog<int>(
                        context: context,
                        builder: (ctx) => AlertDialog(
                          title: const Text('Seleccionar año'),
                          content: SizedBox(
                            width: 300,
                            height: 300,
                            child: ListView.builder(
                              itemCount: years.length,
                              itemBuilder: (_, i) => ListTile(
                                title: Text('${years[i]}'),
                                selected: years[i] == month.year,
                                onTap: () => Navigator.pop(ctx, years[i]),
                              ),
                            ),
                          ),
                        ),
                      );
                      if (year != null) onMonth(DateTime(year, month.month));
                    },
                    child: Text(
                      '${months[month.month - 1]} ${month.year}',
                      style: theme.textTheme.titleMedium,
                    ),
                  ),
                ),
                IconButton(
                  tooltip: 'Mes siguiente',
                  onPressed: month.year == 2100 && month.month == 12
                      ? null
                      : () => onMonth(DateTime(month.year, month.month + 1)),
                  icon: const Icon(Icons.chevron_right),
                ),
              ],
            ),
            Align(
              alignment: Alignment.centerRight,
              child: TextButton(
                onPressed: () => onDay(DateTime.now()),
                child: const Text('Hoy'),
              ),
            ),
            Wrap(
              spacing: 12,
              runSpacing: 6,
              children: [
                for (final entry in categoryLabels.entries)
                  Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(
                        categoryIcons[entry.key],
                        size: 16,
                        color: colors[entry.key],
                      ),
                      const SizedBox(width: 4),
                      Flexible(
                        child: Text(
                          entry.value,
                          style: theme.textTheme.bodySmall,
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
                final compact = box.maxWidth < 560 * scale.clamp(1.0, 1.5);
                final shortDays = box.maxWidth / 7 < 38 * scale;
                final cellHeight = compact
                    ? (28 + 23 * scale).clamp(50.0, 100.0)
                    : (28 + 48 * scale).clamp(74.0, 148.0);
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
                                style: theme.textTheme.labelSmall,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                              ),
                            ),
                          ),
                      ],
                    ),
                    const SizedBox(height: 4),
                    for (int w = 0; w < weeks; w++)
                      Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          for (int col = 0; col < 7; col++)
                            Expanded(
                              child: Builder(
                                builder: (_) {
                                  final day = w * 7 + col - offset + 1;
                                  if (day < 1 || day > count)
                                    return SizedBox(height: cellHeight + 4);
                                  final date = DateTime(
                                    month.year,
                                    month.month,
                                    day,
                                  );
                                  final key = hrIso(date);
                                  final list = grouped[key] ?? [];
                                  final isSelected = key == selected;
                                  final accent = list.isEmpty
                                      ? scheme.outlineVariant
                                      : colors[category(list.first)]!;
                                  return Padding(
                                    padding: const EdgeInsets.all(2),
                                    child: Semantics(
                                      button: true,
                                      selected: isSelected,
                                      label:
                                          '$day ${months[month.month - 1]}, ${list.map((r) => r['name']).join(', ')}',
                                      child: InkWell(
                                        onTap: () => onDay(date),
                                        borderRadius: BorderRadius.circular(7),
                                        child: Container(
                                          height: cellHeight,
                                          padding: EdgeInsets.all(
                                            compact ? 3 : 5,
                                          ),
                                          decoration: BoxDecoration(
                                            borderRadius: BorderRadius.circular(
                                              7,
                                            ),
                                            color: list.isNotEmpty
                                                ? accent.withValues(alpha: 0.22)
                                                : isSelected
                                                ? scheme.primaryContainer
                                                : null,
                                            border: Border.all(
                                              color: isSelected
                                                  ? scheme.primary
                                                  : key == today
                                                  ? scheme.primary
                                                  : accent,
                                              width: isSelected || key == today
                                                  ? 1.6
                                                  : 0.7,
                                            ),
                                          ),
                                          child: Column(
                                            crossAxisAlignment: compact
                                                ? CrossAxisAlignment.center
                                                : CrossAxisAlignment.start,
                                            children: [
                                              Text(
                                                '$day',
                                                style: theme.textTheme.bodySmall
                                                    ?.copyWith(
                                                      fontWeight: isSelected
                                                          ? FontWeight.bold
                                                          : FontWeight.w600,
                                                    ),
                                              ),
                                              if (compact)
                                                Flexible(
                                                  child: Wrap(
                                                    spacing: 2,
                                                    children: [
                                                      for (final c
                                                          in list
                                                              .map(category)
                                                              .toSet())
                                                        Icon(
                                                          categoryIcons[c],
                                                          size: 12,
                                                          color: colors[c],
                                                        ),
                                                    ],
                                                  ),
                                                )
                                              else if (list.isNotEmpty)
                                                Expanded(
                                                  child: Text(
                                                    '${list.first['name']}${list.length > 1 ? ' +${list.length - 1}' : ''}',
                                                    maxLines: 2,
                                                    overflow:
                                                        TextOverflow.ellipsis,
                                                    style: theme
                                                        .textTheme
                                                        .labelSmall
                                                        ?.copyWith(
                                                          color:
                                                              scheme.onSurface,
                                                        ),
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
            const Divider(height: 24),
            Row(
              children: [
                Expanded(
                  child: Text(
                    '${selectedDay.day} de ${months[selectedDay.month - 1]} de ${selectedDay.year}',
                    style: theme.textTheme.titleMedium,
                  ),
                ),
                IconButton(
                  tooltip: 'Agregar feriado en esta fecha',
                  onPressed: disabled ? null : () => onAdd(selectedDay),
                  icon: const Icon(Icons.add_circle_outline),
                ),
              ],
            ),
            if (dayRows.isEmpty)
              const Text('Sin feriados o asuetos registrados para esta fecha.'),
            for (final r in dayRows) _dateTile(context, r),
            const Divider(height: 24),
            Text(
              'Feriados y asuetos de ${months[month.month - 1]}',
              style: theme.textTheme.titleSmall,
            ),
            if (monthRows.isEmpty)
              const Padding(
                padding: EdgeInsets.symmetric(vertical: 8),
                child: Text('No hay fechas en este mes.'),
              ),
            for (final r in monthRows)
              ListTile(
                dense: true,
                contentPadding: EdgeInsets.zero,
                leading: Text(
                  r['holiday_on'].toString().substring(8),
                  style: theme.textTheme.titleMedium?.copyWith(
                    color: colors[category(r)],
                  ),
                ),
                title: Text('${r['name']}'),
                subtitle: Text('${label(r)} · ${status(r)}'),
                onTap: () => onDay(DateTime.parse(r['holiday_on'].toString())),
                trailing: const Icon(Icons.chevron_right),
              ),
            const Text(
              'Los feriados legales son automáticos. Las referencias opcionales no afectan la nómina ni las vacaciones sin registro y confirmación.',
              style: TextStyle(fontSize: 12),
            ),
          ],
        ),
      ),
    );
  }

  Widget _dateTile(BuildContext context, HrData r) {
    final reference = r['calendar_reference'] == true;
    final vacation = r['pay_rule'] == 'vacation';
    final scope = (r['scope_branch'] ?? '').toString().trim();
    return Padding(
      padding: const EdgeInsets.only(top: 8),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(
                categoryIcons[category(r)],
                size: 18,
                color: colors[category(r)],
              ),
              const SizedBox(width: 6),
              Expanded(
                child: Text(
                  '${r['name']}',
                  style: Theme.of(context).textTheme.titleSmall,
                ),
              ),
            ],
          ),
          Text(
            '${label(r)} · ${scope.isEmpty ? 'Toda la empresa' : scope} · ${status(r)}',
          ),
          if (vacation)
            Text('Descuento al disfrutar: ${r['vacation_days'] ?? 1} día(s)'),
          if (r['notes'] != null)
            Text('${r['notes']}', style: Theme.of(context).textTheme.bodySmall),
          Wrap(
            spacing: 6,
            children: [
              if (r['legal_reference'] != true)
                OutlinedButton.icon(
                  onPressed: disabled ? null : () => onRow(r),
                  icon: Icon(reference ? Icons.add : Icons.edit_outlined),
                  label: Text(reference ? 'Registrar' : 'Editar'),
                ),
              if (vacation && !reference)
                FilledButton.tonal(
                  onPressed: disabled ? null : () => onConfirm(r),
                  child: const Text('Confirmar vacaciones disfrutadas'),
                ),
            ],
          ),
        ],
      ),
    );
  }
}
