import '../../data/export_report_models.dart';
import '../../utils/money.dart';
import 'hr_calculations.dart';
import 'hr_employee_logic.dart';
import 'hr_benefits.dart';
import 'hr_payment_history.dart';

const _concepts = {
  'payroll': 'Salario',
  'annuality': 'Anualidad empresarial',
  'aguinaldo': 'Aguinaldo',
  'vacation': 'Vacaciones pagadas',
  'settlement': 'Liquidación',
  'bonus': 'Bonificación',
  'attendance': 'Asistencia registrada (horas)',
  'attendance_assumed': 'Asistencia esperada (horas)',
  'absence': 'Ausencia (días)',
  'absence_suggested': 'Ausencia sugerida (días)',
  'vacation_taken': 'Vacaciones disfrutadas (días)',
  'vacation_planned': 'Vacaciones programadas (días)',
  'vacation_cancelled': 'Vacaciones canceladas (días)',
  'vacation_paid': 'Vacaciones liquidadas (días)',
  'vacation_adjustment': 'Ajuste de vacaciones (días)',
  'vacation_accrual': 'Devengo manual (días)',
  'overtime': 'Horas extra',
  'holiday_work': 'Feriado trabajado (días)',
  'permission': 'Permiso (días)',
  'sick_leave': 'Enfermedad (días)',
  'rest': 'Descanso (días)',
  'advance': 'Adelanto',
  'loan': 'Préstamo',
  'loan_repayment': 'Abono de préstamo',
};

String _s(HrData? r, String key) => (r?[key] ?? '').toString();
String _label(dynamic key) => _concepts[key] ?? (key ?? '').toString();
String _days(double? n) => n == null ? 'No disponible' : n.toStringAsFixed(2);
MoneyCell _money(double n) => MoneyCell(moneyCents(n.toStringAsFixed(2)));
bool _in(String date, String from, String through) =>
    date.isNotEmpty &&
    date.compareTo(from) >= 0 &&
    date.compareTo(through) <= 0;
bool _upTo(String date, String through) =>
    date.isNotEmpty && date.compareTo(through) <= 0;
String _max(String a, String b) => a.compareTo(b) >= 0 ? a : b;
String _min(String a, String b) => a.compareTo(b) <= 0 ? a : b;

/// Saldo estimado reconstruido a la fecha indicada, con registros actuales.
/// No se proyectan devengos después de la salida; fecha de pago sigue siendo real.
double? hrStatementVacationBalance({
  required HrData worker,
  required HrData? opening,
  required String asOf,
  required List<HrData> events,
  required List<HrData> payments,
  required List<HrData> policies,
  required HrData? company,
}) {
  final hire = _s(worker, 'hired_on');
  final ended = _s(worker, 'ended_on');
  final start = opening == null ? hire : _s(opening, 'starts_on');
  final firstPrior = hrIso(hrUtc(start).subtract(const Duration(days: 1)));
  if (asOf.compareTo(firstPrior) < 0) return null;
  if (asOf == firstPrior)
    return opening == null ? 0 : hrNum(opening['opening_days']);
  final cutoff = ended.isEmpty ? asOf : _min(asOf, ended);
  final earned = opening == null
      ? 0.0
      : hrAutomaticVacationAccrual(
          from: start,
          through: cutoff,
          policies: policies,
        );
  if (earned == null) return null;
  double balance = hrNum(opening?['opening_days']) + earned;
  for (final r in events.where((r) => _in(_s(r, 'event_on'), start, asOf))) {
    balance += switch (r['kind']) {
      'vacation_accrual' => opening == null ? hrNum(r['quantity']) : 0,
      'vacation_adjustment' => hrNum(r['quantity']),
      'vacation_taken' => -hrVacationTakenDays(r, company: company),
      'vacation_paid' => -hrNum(r['quantity']),
      _ => 0,
    };
  }
  for (final p in payments.where(
    (p) =>
        p['status'] == 'paid' &&
        p['kind'] == 'vacation' &&
        _in(_s(p, 'paid_on'), start, asOf),
  )) {
    balance -= hrNum(p['vacation_days_paid']);
  }
  return balance;
}

ExportReport hrWorkerStatement({
  required HrData worker,
  required HrData? company,
  required HrData? opening,
  required HrData? automation,
  required String from,
  required String through,
  required String today,
  required List<HrData> events,
  required List<HrData> payments,
  required List<HrData> policies,
  required List<HrData> salaries,
  required List<HrData> plans,
  required List<HrData> holidays,
  required List<HrData> loans,
  required List<HrData> receipts,
  bool includePayments = true,
  bool includeVacation = true,
  bool includeAttendance = true,
  bool includeBenefits = true,
  bool includeLoans = true,
  bool includeSalary = true,
  bool includeDetail = true,
  bool includeDrafts = false,
  bool includeSignature = true,
}) {
  if (from.compareTo(through) > 0 || through.compareTo(today) > 0) {
    throw ArgumentError('El período debe finalizar hoy o antes.');
  }
  // Defensa adicional: el informe solo admite los datos del trabajador elegido.
  final workerId = worker['id'];
  List<HrData> own(List<HrData> rows) =>
      rows.where((r) => r['employee_id'] == workerId).toList();
  events = own(events);
  payments = own(payments);
  salaries = own(salaries);
  plans = own(plans);
  loans = own(loans);
  receipts = own(receipts);
  final hire = _s(worker, 'hired_on');
  final ended = _s(worker, 'ended_on');
  final employmentFrom = _max(from, hire);
  final last = ended.isEmpty ? through : _min(through, ended);
  final control = hrRestControlStart(hire, _s(automation, 'starts_on'));
  final salary = hrEffective(salaries, last);
  final name = _s(worker, 'full_name');
  final companyName = _s(company, 'name');
  final tables = <ReportTable>[
    ReportTable(
      'Información laboral',
      ['Concepto', 'Detalle'],
      [
        ['Trabajador', name],
        ['Empresa', companyName],
        ['Cargo', _s(worker, 'job_title')],
        ['Fecha de contratación', hire],
        [
          'Fecha de salida',
          ended.isNotEmpty && ended.compareTo(through) <= 0 ? ended : '',
        ],
        ['Inicio de control del calendario', control],
        [
          'Salario mensual al cierre',
          salary == null
              ? 'Sin referencia'
              : '${_s(salary, 'currency')} ${hrNum(salary['monthly_salary']).toStringAsFixed(2)}',
        ],
      ],
    ),
  ];
  final totals = <ReportTotal>[];
  final notes = <String>[
    'Informe informativo del trabajador según los registros actuales de la empresa. No es finiquito ni acreditación de aportes legales.',
    'Las fechas de pago son desembolsos registrados; las estimaciones y programaciones no son dinero entregado. Los registros anulados no se incluyen.',
    'Los saldos al corte se reconstruyen con los datos actualmente disponibles; no son una copia histórica inmutable. El control de descansos comienza en $control.',
  ];
  final paidAsOf = payments
      .where((p) => p['status'] == 'paid' && _upTo(_s(p, 'paid_on'), through))
      .toList();
  final ev = events
      .where((r) => _in(_s(r, 'event_on'), employmentFrom, last))
      .toList();
  if (includePayments) {
    final periodPaid = paidAsOf
        .where((p) => _in(_s(p, 'paid_on'), from, through))
        .toList();
    final groups = hrPaymentHistory(periodPaid, status: 'paid');
    for (final currency in ['NIO', 'USD']) {
      final items = groups.where((g) => g.currency == currency).toList();
      if (items.isEmpty) continue;
      int sum(String key) =>
          items.fold(0, (s, g) => s + moneyCents(g.payment[key] ?? 0));
      totals.add(
        ReportTotal(
          currency,
          'Neto desembolsado en el período',
          sum('net_amount'),
        ),
      );
      final byKind = <String, double>{};
      for (final g in items) {
        for (final c in g.components) {
          byKind[c.kind] = (byKind[c.kind] ?? 0) + c.amount;
        }
      }
      tables.add(
        ReportTable(
          'Pagado por concepto ($currency)',
          ['Concepto', 'Bruto'],
          [
            for (final e in byKind.entries) [_label(e.key), _money(e.value)],
            ['Bruto total', MoneyCell(sum('gross_amount'))],
            ['INSS laboral', MoneyCell(sum('inss_employee'))],
            ['IR retenido', MoneyCell(sum('ir_amount'))],
            ['Otras deducciones', MoneyCell(sum('deductions'))],
            ['Cuotas de préstamo', MoneyCell(sum('loan_deduction'))],
            ['Neto desembolsado', MoneyCell(sum('net_amount'))],
          ],
        ),
      );
      if (includeDetail) {
        tables.add(
          ReportTable(
            'Desembolsos ($currency)',
            [
              'Fecha de pago',
              'Período',
              'Concepto',
              'Bruto',
              'Deducciones',
              'Neto',
            ],
            [
              for (final g in items)
                [
                  g.date,
                  '${g.payment['period_start']} / ${g.payment['period_end']}',
                  g.components.map((c) => _label(c.kind)).join(' + '),
                  _money(hrNum(g.payment['gross_amount'])),
                  _money(hrNum(g.payment['gross_amount']) - g.net),
                  _money(g.net),
                ],
            ],
          ),
        );
        if (items.any(
          (g) => const [
            'inss_employee',
            'ir_amount',
            'deductions',
            'loan_deduction',
          ].any((k) => hrNum(g.payment[k]) != 0),
        )) {
          tables.add(
            ReportTable(
              'Deducciones del pago ($currency)',
              [
                'Fecha de pago',
                'Período',
                'INSS',
                'IR',
                'Otras ded.',
                'Préstamo',
              ],
              [
                for (final g in items)
                  [
                    g.date,
                    '${g.payment['period_start']} / ${g.payment['period_end']}',
                    for (final k in const [
                      'inss_employee',
                      'ir_amount',
                      'deductions',
                      'loan_deduction',
                    ])
                      _money(hrNum(g.payment[k])),
                  ],
              ],
            ),
          );
        }
        if (items.any((g) => g.components.any((c) => c.included))) {
          tables.add(
            ReportTable(
              'Prestaciones incluidas ($currency)',
              ['Fecha de pago', 'Concepto', 'Período', 'Bruto incluido'],
              [
                for (final g in items)
                  for (final c in g.components.where((c) => c.included))
                    [
                      g.date,
                      _label(c.kind),
                      '${c.from} / ${c.through}',
                      _money(c.amount),
                    ],
              ],
            ),
          );
        }
      }
    }
    if (groups.isEmpty) {
      tables.add(
        const ReportTable(
          'Pagos realizados',
          ['Detalle'],
          [
            ['Sin desembolsos registrados en el período.'],
          ],
        ),
      );
    }
    if (includeDrafts) {
      final drafts = payments
          .where(
            (p) =>
                p['status'] == 'draft' &&
                _in(_s(p, 'period_end'), from, through),
          )
          .toList();
      tables.add(
        ReportTable(
          'Borradores actuales (no pagados)',
          ['Cierre', 'Concepto', 'Moneda', 'Neto previsto'],
          [
            for (final p in drafts)
              [
                p['period_end'],
                _label(p['kind']),
                p['currency'],
                _money(hrNum(p['net_amount'])),
              ],
            if (drafts.isEmpty) ['Sin borradores', '', '', ''],
          ],
        ),
      );
    }
  }
  final raw = worker['automation_weekdays'] ?? automation?['weekdays'];
  final weekdays = raw is List
      ? raw
            .map((v) => int.tryParse('$v'))
            .whereType<int>()
            .where((v) => v >= 1 && v <= 7)
            .toSet()
      : <int>{};
  final free = hrFreeDaysSummary(
    from: employmentFrom,
    through: last,
    events: ev,
    holidays: holidays,
    company: company,
    branch: worker['branch'],
    weekdays: weekdays,
    policies: policies,
    accrualStart: opening == null ? null : _s(opening, 'starts_on'),
    controlStart: control,
    autoRest:
        automation?['enabled'] == true &&
        automation?['rest_mode'] == 'auto' &&
        worker['automation_enabled'] != false,
  );
  if (includeVacation) {
    final start = _s(opening, 'starts_on');
    final prior = hrIso(hrUtc(from).subtract(const Duration(days: 1)));
    double? balance(String date) => hrStatementVacationBalance(
      worker: worker,
      opening: opening,
      asOf: date,
      events: events,
      payments: payments,
      policies: policies,
      company: company,
    );
    final openingBalance = balance(prior);
    final closingBalance = balance(through);
    final accrualFrom = start.isEmpty
        ? employmentFrom
        : _max(employmentFrom, start);
    final accrual = opening == null
        ? ev
              .where((r) => r['kind'] == 'vacation_accrual')
              .fold(0.0, (s, r) => s + hrNum(r['quantity']))
        : hrAutomaticVacationAccrual(
            from: accrualFrom,
            through: last,
            policies: policies,
          );
    double sumEvent(String kind) => ev
        .where(
          (r) =>
              r['kind'] == kind &&
              _s(r, 'event_on').compareTo(accrualFrom) >= 0,
        )
        .fold(0.0, (s, r) => s + hrNum(r['quantity']));
    final paidDays =
        sumEvent('vacation_paid') +
        paidAsOf
            .where(
              (p) =>
                  p['kind'] == 'vacation' &&
                  _in(_s(p, 'paid_on'), _max(from, accrualFrom), through),
            )
            .fold(0.0, (s, p) => s + hrNum(p['vacation_days_paid']));
    final projection =
        opening == null ||
            closingBalance == null ||
            (ended.isNotEmpty && ended.compareTo(through) < 0)
        ? null
        : hrVacationYearProjection(
            opening: start,
            asOf: through,
            employmentEnd: ended,
            actualBalance: closingBalance,
            policies: policies,
          );
    tables.add(
      ReportTable(
        'Estado de vacaciones (días)',
        ['Concepto', 'Días / detalle'],
        [
          ['Apertura de control', start.isEmpty ? 'Manual' : start],
          [
            'Saldo al día anterior al inicio del informe',
            _days(openingBalance),
          ],
          ['Devengo del período', _days(accrual)],
          ['Disfrutados con cargo al saldo', _days(free.chargedVacation)],
          ['Liquidados con cargo al saldo', _days(paidDays)],
          ['Ajustes del período', _days(sumEvent('vacation_adjustment'))],
          [
            'Programados sin confirmar en el período',
            _days(sumEvent('vacation_planned')),
          ],
          ['Saldo devengado al ${through}', _days(closingBalance)],
          if (closingBalance != null)
            [
              'Anticipados (saldo faltante)',
              _days(closingBalance < 0 ? -closingBalance : 0),
            ],
          if (projection != null) ...[
            [
              'Devengo previsto del año ${projection.year}',
              _days(projection.annualAccrual),
            ],
            [
              'Saldo proyectado al ${projection.end}',
              _days(projection.projectedBalance),
            ],
          ],
        ],
      ),
    );
    notes.add(
      'Las vacaciones programadas no descuentan hasta confirmar. El devengo futuro es una proyección y no se suma al saldo real. Antes de una apertura explícita puede faltar historial.',
    );
    if (includeDetail) {
      final details = ev.where(
        (r) => const [
          'vacation_taken',
          'vacation_planned',
          'vacation_paid',
          'vacation_adjustment',
          'vacation_cancelled',
        ].contains(r['kind']),
      );
      tables.add(
        ReportTable(
          'Detalle de vacaciones',
          ['Fecha', 'Concepto', 'Días'],
          [
            for (final r in details)
              [r['event_on'], _label(r['kind']), _days(hrNum(r['quantity']))],
            if (details.isEmpty) ['Sin movimientos', '', ''],
          ],
        ),
      );
    }
  }
  if (includeAttendance) {
    final a = hrAttendanceTotals(ev, company: company);
    tables.add(
      ReportTable(
        'Asistencia y días libres',
        ['Concepto', 'Cantidad'],
        [
          ['Días con asistencia registrada', _days(a['present_days'])],
          ['Horas registradas', _days(a['hours'])],
          [
            'Horas esperadas automáticas (no marcaciones)',
            _days(a['assumed_hours']),
          ],
          ['Ausencias registradas (días)', _days(a['absence'])],
          ['Ausencias sugeridas (días)', _days(a['suggested_absence'])],
          ['Horas extra registradas', _days(a['overtime'])],
          [
            'Vacaciones libres registradas (días)',
            _days(free.confirmed('vacation')),
          ],
          [
            'Feriados disfrutados registrados (días)',
            _days(free.confirmed('holiday')),
          ],
          [
            'Feriados calculados automáticamente (días)',
            _days(free.automatic('holiday')),
          ],
          [
            'Descansos semanales registrados (días)',
            _days(free.confirmed('weekly')),
          ],
          [
            'Descansos semanales automáticos (días)',
            _days(free.automatic('weekly')),
          ],
          [
            'Otros permisos y descansos registrados (días)',
            _days(free.confirmed('permission') + free.confirmed('rest')),
          ],
          ['Días libres registrados', _days(free.confirmedTotal)],
          [
            'Días libres calculados automáticamente',
            _days(free.automaticTotal),
          ],
          ['Días pendientes de confirmación', _days(free.expectedTotal)],
          [
            'Total libre estimado (sin duplicar fechas)',
            _days(free.estimatedTotal),
          ],
        ],
      ),
    );
    if (includeDetail) {
      String labels(Map<String, double> data, HrFreeDay day) => data.entries
          .map(
            (e) =>
                '${e.key == 'holiday' ? day.holidayName ?? hrFreeLabels[e.key] : hrFreeLabels[e.key]} (${_days(e.value)})',
          )
          .join(', ');
      tables.add(
        ReportTable(
          'Fechas libres',
          ['Fecha', 'Registrado', 'Automático', 'Previsto'],
          [
            for (final day in free.days.where(
              (d) => d.confirmedDays + d.automaticDays + d.expectedDays > 0,
            ))
              [
                day.date,
                labels(day.confirmed, day),
                labels(day.automatic, day),
                labels(day.expected, day),
              ],
            if (free.days.isEmpty) ['Sin registros', '', '', ''],
          ],
        ),
      );
      final details = ev.where(
        (r) => const [
          'attendance',
          'attendance_assumed',
          'absence',
          'absence_suggested',
          'overtime',
          'holiday_work',
          'permission',
          'sick_leave',
        ].contains(r['kind']),
      );
      tables.add(
        ReportTable(
          'Incidencias de asistencia',
          ['Fecha', 'Concepto', 'Cantidad', 'Entrada', 'Salida'],
          [
            for (final r in details)
              [
                r['event_on'],
                _label(r['kind']),
                r['quantity'],
                r['clock_in'],
                r['clock_out'],
              ],
            if (details.isEmpty) ['Sin incidencias', '', '', '', ''],
          ],
        ),
      );
    }
    notes.add(
      'Los descansos automáticos representan calendario y jornada configurados actualmente, no asistencia real. Los feriados remunerados se muestran sin sumar dos veces fechas coincidentes.',
    );
  }
  if (includeBenefits) {
    final rows = <List<Object?>>[];
    for (final p in plans.where(
      (p) =>
          _s(p, 'period_start').compareTo(through) <= 0 &&
          _s(p, 'period_end').compareTo(from) >= 0,
    )) {
      final end = _min(through, _s(p, 'period_end'));
      final sal = hrEffective(salaries, end);
      final code = _s(p, 'currency');
      final sameCurrency = sal?['currency'] == p['currency'];
      final target = p['target_mode'] == 'fixed'
          ? hrNum(p['target_value'])
          : sameCurrency
          ? hrNum(sal?['monthly_salary']) * hrNum(p['target_value'])
          : null;
      final accrual = hrAccrual(
        from: _max(hire, _s(p, 'period_start')),
        through: _min(last, _s(p, 'period_end')),
        policies: policies,
        annualField: p['kind'] == 'annuality'
            ? 'seniority_months_per_year'
            : 'annual_bonus_months',
      );
      final paid = hrBenefitPlanPaid(p, paidAsOf, 'paid');
      rows.add([
        _label(p['kind']),
        '${p['period_start']} / ${p['period_end']}',
        p['first_due'],
        code,
        target == null ? 'Sin referencia' : _money(target),
        accrual == null || !sameCurrency
            ? 'Sin referencia'
            : _money(accrual * hrNum(sal?['monthly_salary'])),
        _money(paid),
        target == null
            ? 'Sin referencia'
            : _money((target - paid).clamp(0.0, double.infinity)),
        p['active'] == true ? 'Activo' : 'Pausado',
      ]);
    }
    tables.add(
      ReportTable(
        'Prestaciones al cierre (proyectadas)',
        [
          'Concepto',
          'Período',
          'Fecha prevista',
          'Moneda',
          'Total plan',
          'Devengado estimado',
          'Pagado al corte',
          'Saldo del plan',
          'Estado actual',
        ],
        rows.isEmpty
            ? [
                ['Sin planes en el período', '', '', '', '', '', '', '', ''],
              ]
            : rows,
      ),
    );
    notes.add(
      'Los planes de prestaciones y su estado son los actuales; el devengo estimado se calcula al corte con la política y salario de referencia. El saldo del plan no certifica una obligación legal vencida.',
    );
  }
  if (includeLoans) {
    final priorReceipts = receipts
        .where((r) => _upTo(_s(r, 'paid_on'), through))
        .toList();
    final active = loans
        .where(
          (r) => r['status'] == 'active' && _upTo(_s(r, 'loan_on'), through),
        )
        .toList();
    tables.add(
      ReportTable(
        'Préstamos y anticipos al corte',
        ['Fecha entrega', 'Tipo', 'Moneda', 'Capital', 'Abonado', 'Saldo'],
        [
          for (final r in active)
            [
              r['loan_on'],
              _label(r['kind']),
              r['currency'],
              _money(hrNum(r['principal'])),
              _money(hrLoanPaid(r, priorReceipts, paidAsOf)),
              _money(
                (hrNum(r['principal']) - hrLoanPaid(r, priorReceipts, paidAsOf))
                    .clamp(0.0, double.infinity),
              ),
            ],
          if (active.isEmpty)
            ['Sin préstamos ni anticipos activos', '', '', '', '', ''],
        ],
      ),
    );
  }
  if (includeSalary) {
    final atStart = hrEffective(salaries, employmentFrom);
    final changes = salaries
        .where((r) => _in(_s(r, 'effective_on'), employmentFrom, last))
        .toList();
    if (atStart != null && !changes.contains(atStart))
      changes.insert(0, atStart);
    tables.add(
      ReportTable(
        'Historial salarial de referencia',
        ['Vigencia', 'Moneda', 'Sueldo mensual'],
        [
          for (final s in changes)
            [
              s['effective_on'],
              s['currency'],
              _money(hrNum(s['monthly_salary'])),
            ],
          if (changes.isEmpty) ['Sin referencia', '', ''],
        ],
      ),
    );
  }
  if (includeSignature) {
    tables.add(
      const ReportTable(
        'Constancia de entrega (opcional)',
        ['Entregado por', 'Recibido por'],
        [
          ['________________________', '________________________'],
          ['Fecha: __________________', 'Fecha: __________________'],
        ],
      ),
    );
    notes.add(
      'La firma de recibido acredita únicamente la entrega del informe.',
    );
  }
  return ExportReport(
    title: 'Estado laboral del trabajador',
    period: '$from al $through',
    generatedAt: DateTime.now(),
    scopeLabel: '$companyName · $name',
    tables: tables,
    totals: totals,
    notes: notes,
  );
}
