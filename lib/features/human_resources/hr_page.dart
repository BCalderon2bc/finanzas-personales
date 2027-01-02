import 'package:flutter/material.dart';
import 'hr_calculations.dart';
import 'hr_reports.dart';
import 'hr_worker_statement.dart';
import 'hr_holidays.dart';
import 'hr_calendar.dart';
import 'hr_employee_logic.dart';
import 'hr_pay_cycle.dart';
import 'hr_benefits.dart';
import 'hr_payment_history.dart';
import 'hr_navigation.dart';
import 'hr_employee_calendar.dart';
import 'hr_worker_dashboard.dart';
import 'hr_quick_actions.dart';
import 'package:supabase_flutter/supabase_flutter.dart' show FileOptions;
import 'package:file_saver/file_saver.dart';
import '../person_accounts/receipt_file_picker.dart'
    if (dart.library.js_interop) '../person_accounts/receipt_file_picker_web.dart';
import '../../data/export_report_models.dart' show ExportReport, ReportTable;
import '../tools/tools_repository.dart' show toolOperationId;
import '../../core/supabase_client.dart';
import '../../widgets/adaptive_layout.dart';
import '../../widgets/responsive_app_bar.dart';

typedef HrRow = Map<String, dynamic>;

const paymentKinds = {
  'payroll': 'Nómina',
  'aguinaldo': 'Aguinaldo',
  'annuality': 'Anualidad (política empresarial)',
  'settlement': 'Liquidación',
  'vacation': 'Vacaciones pagadas',
  'bonus': 'Bonificación',
};
const eventKinds = {
  'attendance': 'Asistencia (horas)',
  'attendance_assumed': 'Asistencia esperada automática (horas)',
  'absence_suggested': 'Ausencia sugerida automática (días)',
  'automation_superseded': 'Sugerencia sustituida (histórico)',
  'absence': 'Ausencia (días)',
  'overtime': 'Horas extras',
  'holiday_work': 'Feriado trabajado (días)',
  'permission': 'Permiso (días)',
  'rest': 'Descanso semanal (días)',
  'sick_leave': 'Subsidio/enfermedad (días)',
  'vacation_accrual': 'Vacaciones acumuladas (días)',
  'vacation_taken': 'Vacaciones disfrutadas (días)',
  'vacation_planned': 'Vacaciones programadas (días)',
  'vacation_cancelled': 'Vacaciones canceladas (días)',
  'vacation_paid': 'Vacaciones pagadas (días a descontar)',
  'vacation_adjustment': 'Ajuste de vacaciones (+/− días)',
  'advance': 'Adelanto (registro informativo)',
  'loan': 'Préstamo (registro informativo)',
  'loan_repayment': 'Abono de préstamo (registro informativo)',
};
const frequencies = {
  'weekly': 'Semanal',
  'fortnightly': 'Catorcenal',
  'quincenal': 'Quincenal',
  'monthly': 'Mensual',
};
const states = {'draft': 'Borrador', 'paid': 'Pagado', 'void': 'Anulado'};
String hrDate(DateTime d) =>
    '${d.year.toString().padLeft(4, '0')}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';
String get today => hrDate(DateTime.now());
String val(HrRow? r, String key, [String fallback = '']) =>
    r?[key]?.toString() ?? fallback;
double number(dynamic x) => double.tryParse('$x') ?? 0;
String amount(dynamic x, String currency) =>
    '${currency == 'USD' ? 'US\$' : 'C\$'} ${number(x).toStringAsFixed(2)}';

class HumanResourcesPage extends StatefulWidget {
  const HumanResourcesPage({super.key});
  @override
  State<HumanResourcesPage> createState() => _HumanResourcesPageState();
}

class _HumanResourcesPageState extends State<HumanResourcesPage> {
  bool menuExpanded = true;
  List<HrRow> companies = [],
      employees = [],
      policies = [],
      holidays = [],
      events = [],
      payments = [],
      salaries = [],
      vacationOpenings = [],
      loans = [],
      loanReceipts = [],
      closures = [],
      benefitPlans = [];
  DateTime calendarMonth = DateTime(DateTime.now().year, DateTime.now().month);
  DateTime calendarDay = DateTime.now();
  String? companyId, workerId;
  HrRow? automationSettings;
  List<HrRow> automationReviews = [];
  String? automationError;
  int workerTab = 0;
  DateTime workerMonth = DateTime(DateTime.now().year, DateTime.now().month);
  DateTime workerDay = DateTime.now();
  String workerSearch = '';
  String workerFreePeriod = 'all';
  DateTime workerFreeAnchor = DateTime.now();
  DateTimeRange? workerFreeRange;
  String workerHistoryPeriod = 'all',
      workerHistoryKind = 'all',
      workerHistoryStatus = 'all';
  DateTime workerHistoryAnchor = DateTime.now();
  DateTimeRange? workerHistoryRange;
  bool workerHistoryByPeriod = false;
  int workerHistoryLimit = 30;
  List<HrRow> workerDocuments = [];
  static const documentKinds = {
    'contract': 'Contrato',
    'identity': 'Identificación',
    'permission': 'Permiso',
    'certificate': 'Constancia',
    'receipt': 'Comprobante',
    'other': 'Otro',
  };
  HrRow? get selectedWorker =>
      employees.where((e) => e['id'] == workerId).firstOrNull;
  Map<String, String> choicesFor(HrRow? worker) => worker == null
      ? employeeChoices
      : {val(worker, 'id'): val(worker, 'full_name')};
  void openWorker(HrRow worker) => setState(() {
    workerId = val(worker, 'id');
    workerTab = 0;
    workerMonth = DateTime(DateTime.now().year, DateTime.now().month);
    workerDay = DateTime.now();
    workerFreePeriod = 'all';
    workerFreeAnchor = DateTime.now();
    workerFreeRange = null;
    workerHistoryPeriod = 'all';
    workerHistoryKind = 'all';
    workerHistoryStatus = 'all';
    workerHistoryAnchor = DateTime.now();
    workerHistoryRange = null;
    workerHistoryByPeriod = false;
    workerHistoryLimit = 30;
    section = 1;
  });
  int section = 0, request = 0;
  bool loading = true, saving = false;
  String? error;
  String get uid =>
      supabase.auth.currentUser?.id ??
      (throw StateError('Inicia sesión nuevamente.'));
  HrRow? get company =>
      companies.where((r) => val(r, 'id') == companyId).firstOrNull;

  @override
  void initState() {
    super.initState();
    load();
  }

  Future<List<HrRow>> read(
    String table,
    String order,
    String user, {
    String? company,
    bool descending = false,
    String primaryKey = 'id',
  }) async {
    final result = <HrRow>[];
    const size = 500;
    for (int start = 0; ; start += size) {
      var query = supabase.from(table).select().eq('user_id', user);
      if (company != null) query = query.eq('company_id', company);
      final page = await query
          .order(order, ascending: !descending)
          .order(primaryKey)
          .range(start, start + size - 1);
      result.addAll(page.map((x) => HrRow.from(x)));
      if (page.length < size) return result;
    }
  }

  Future<void> load() async {
    if (!mounted) return;
    final token = ++request;
    setState(() {
      loading = true;
      error = null;
    });
    try {
      final user = uid;
      final c = await read('hr_companies', 'name', user);
      final selected = c.any((r) => val(r, 'id') == companyId)
          ? companyId
          : c.firstOrNull?['id']?.toString();
      HrRow? auto;
      List<HrRow> reviews = [];
      String? autoError;
      if (selected != null) {
        final row = await supabase
            .from('hr_automation_settings')
            .select()
            .eq('user_id', user)
            .eq('company_id', selected)
            .maybeSingle();
        if (row != null) auto = HrRow.from(row);
        if (auto?['enabled'] == true && auto?['run_on_open'] == true) {
          try {
            await supabase.rpc(
              'hr_run_automation',
              params: {'p_company': selected},
            );
            final fresh = await supabase
                .from('hr_automation_settings')
                .select()
                .eq('company_id', selected)
                .eq('user_id', user)
                .maybeSingle();
            if (fresh != null) auto = HrRow.from(fresh);
          } catch (e) {
            autoError = 'No se pudo ejecutar la automatización: $e';
          }
        }
        reviews = List<HrRow>.from(
          await supabase
              .from('hr_automation_reviews')
              .select()
              .eq('user_id', user)
              .eq('company_id', selected)
              .order('created_at', ascending: false)
              .limit(50),
        );
      }
      final lists = selected == null
          ? List.generate(12, (_) => <HrRow>[])
          : await Future.wait([
              read('hr_employees', 'full_name', user, company: selected),
              read(
                'hr_policies',
                'effective_on',
                user,
                company: selected,
                descending: true,
              ),
              read(
                'hr_holidays',
                'holiday_on',
                user,
                company: selected,
                descending: true,
              ),
              read(
                'hr_events',
                'event_on',
                user,
                company: selected,
                descending: true,
              ),
              read(
                'hr_payments',
                'period_end',
                user,
                company: selected,
                descending: true,
              ),
              read(
                'hr_salary_history',
                'effective_on',
                user,
                company: selected,
                descending: true,
              ),
              read(
                'hr_vacation_openings',
                'starts_on',
                user,
                company: selected,
                primaryKey: 'employee_id',
              ),
              read(
                'hr_loans',
                'loan_on',
                user,
                company: selected,
                descending: true,
              ),
              read(
                'hr_loan_receipts',
                'paid_on',
                user,
                company: selected,
                descending: true,
              ),
              read(
                'hr_payroll_closures',
                'period_end',
                user,
                company: selected,
                descending: true,
              ),
              read(
                'hr_employee_documents',
                'document_on',
                user,
                company: selected,
                descending: true,
              ),
              read(
                'hr_benefit_plans',
                'period_start',
                user,
                company: selected,
                descending: true,
              ),
            ]);
      if (!mounted || token != request || supabase.auth.currentUser?.id != user)
        return;
      setState(() {
        companies = c;
        automationSettings = auto;
        automationReviews = reviews;
        automationError = autoError;
        companyId = selected;
        employees = lists[0];
        policies = lists[1];
        holidays = lists[2];
        events = lists[3];
        payments = lists[4];
        salaries = lists[5];
        vacationOpenings = lists[6];
        loans = lists[7];
        loanReceipts = lists[8];
        closures = lists[9];
        workerDocuments = lists[10];
        benefitPlans = lists[11];
        if (!employees.any((e) => e['id'] == workerId)) workerId = null;
        loading = false;
      });
    } catch (e) {
      if (mounted && request == token)
        setState(() {
          loading = false;
          error = '$e';
        });
    }
  }

  Future<void> run(Future<void> Function() action) async {
    if (saving || loading || !mounted) return;
    setState(() => saving = true);
    try {
      await action();
      if (!mounted) return;
      await load();
      if (mounted && error == null) message('Registro guardado.');
    } catch (e) {
      if (mounted) message('No se pudo guardar: $e');
    } finally {
      if (mounted) setState(() => saving = false);
    }
  }

  void message(String text) =>
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(text)));

  Future<HrRow?> form(
    String title,
    List<HrField> fields, {
    String? info,
    String? advancedInfo,
  }) => showDialog<HrRow>(
    context: context,
    builder: (_) => HrForm(
      title: title,
      fields: fields,
      info: info,
      advancedInfo: advancedInfo,
    ),
  );

  Future<void> saveRecord(String table, HrRow data, {HrRow? original}) async {
    final owner = uid;
    if (original == null) {
      await supabase.from(table).insert({...data, 'user_id': owner});
    } else {
      final rows = await supabase
          .from(table)
          .update(data)
          .eq('id', val(original, 'id'))
          .eq('user_id', owner)
          .select('id');
      if (rows.isEmpty) throw StateError('No se encontró el registro.');
    }
  }

  Future<void> editCompany([HrRow? r]) async {
    final data = await form(
      r == null ? 'Nueva empresa' : 'Editar empresa',
      hrCompanyFields(r),
      info:
          'Indica la ubicación real del centro de trabajo para reconocer los feriados. '
          'El departamento de Managua no equivale al municipio de Managua.',
    );
    if (data == null || !mounted) return;
    final region = data.remove('location_region');
    if (data['country_code'] != 'NI') {
      data['location_department'] = region;
    }
    data['country_name'] = data['country_code'] == 'OT'
        ? data['country_name']
        : null;
    await run(() => saveRecord('hr_companies', data, original: r));
  }

  Future<void> employee([HrRow? r]) async {
    final id = companyId;
    if (id == null) return;
    final data = await form(
      r == null ? 'Nuevo trabajador' : 'Editar trabajador',
      [
        HrField('full_name', 'Nombre completo', val(r, 'full_name')),
        HrField(
          'identity_number',
          'Cédula / identificación',
          val(r, 'identity_number'),
          required: false,
        ),
        HrField(
          'inss_number',
          'Número INSS',
          val(r, 'inss_number'),
          required: false,
        ),
        HrField('phone', 'Teléfono', val(r, 'phone'), required: false),
        HrField('email', 'Correo', val(r, 'email'), required: false),
        HrField('address', 'Dirección', val(r, 'address'), required: false),
        HrField(
          'emergency_contact',
          'Contacto de emergencia',
          val(r, 'emergency_contact'),
          required: false,
        ),
        HrField(
          'automation_enabled',
          'Automatización individual',
          val(r, 'automation_enabled', 'true'),
          options: const {
            'true': 'Habilitada según empresa',
            'false': 'Deshabilitada',
          },
          boolean: true,
        ),
        HrField(
          'automation_weekdays',
          'Días laborables propios (1=Lun…7=Dom, separados por coma; vacío=empresa)',
          (r?['automation_weekdays'] as List?)?.join(',') ?? '',
          required: false,
        ),
        HrField('branch', 'Sucursal', val(r, 'branch'), required: false),
        HrField(
          'department',
          'Departamento',
          val(r, 'department'),
          required: false,
        ),
        HrField('job_title', 'Cargo', val(r, 'job_title'), required: false),
        HrField(
          'contract_type',
          'Contrato',
          val(r, 'contract_type', 'indefinite'),
          options: const {
            'indefinite': 'Indefinido',
            'fixed': 'Determinado',
            'other': 'Otro',
          },
        ),
        if (r == null)
          HrField(
            'hired_on',
            'Fecha de ingreso',
            val(r, 'hired_on', today),
            date: true,
          ),
        HrField(
          'ended_on',
          'Fecha de salida (si aplica)',
          val(r, 'ended_on'),
          date: true,
          required: false,
        ),
        if (r == null)
          HrField(
            'currency',
            'Moneda',
            val(r, 'currency', 'NIO'),
            options: const {'NIO': 'Córdobas', 'USD': 'Dólares'},
          ),
        if (r == null)
          HrField(
            'monthly_salary',
            'Salario mensual ordinario',
            val(r, 'monthly_salary'),
            numeric: true,
          ),
        HrField('notes', 'Observaciones', val(r, 'notes'), required: false),
      ],
      info:
          'Para cambiar salario o moneda utiliza Historial salarial. Para corregir una fecha de ingreso anterior, usa Datos → Corregir fecha de ingreso. Los pagos históricos no se recalculan.',
    );
    if (data == null || !mounted) return;
    final daysText = val(data, 'automation_weekdays');
    final days = daysText.isEmpty ? null : hrParseWeekdays(daysText);
    if (daysText.isNotEmpty && days == null) {
      message(
        'Días laborables inválidos. Usa números del 1 al 7 separados por coma.',
      );
      return;
    }
    data['automation_weekdays'] = days;
    await run(
      () => saveRecord('hr_employees', {
        ...data,
        if (r == null) 'company_id': id,
      }, original: r),
    );
  }

  Future<void> correctHireDate(HrRow worker) async {
    final old = val(worker, 'hired_on');
    final initial = hrEffective(salaryRows(worker), old);
    if (initial == null || val(initial, 'effective_on') != old) {
      message(
        'No se encontró el salario original. Revisa el historial salarial antes de corregir.',
      );
      return;
    }
    final savedOpening = opening(worker);
    final canMoveOpening =
        savedOpening != null &&
        val(savedOpening, 'starts_on') == old &&
        number(savedOpening['opening_days']) == 0 &&
        !events.any(
          (r) =>
              r['employee_id'] == worker['id'] &&
              r['kind'] == 'vacation_accrual' &&
              val(r, 'event_on').compareTo(old) < 0,
        );
    final d = await form(
      'Corregir fecha de ingreso',
      [
        HrField(
          'new_date',
          'Fecha real de ingreso (anterior a $old)',
          old,
          date: true,
        ),
        HrField(
          'currency',
          'Moneda del salario al ingresar',
          val(initial, 'currency'),
          options: const {'NIO': 'Córdobas', 'USD': 'Dólares'},
        ),
        HrField(
          'salary',
          'Salario mensual real al ingresar',
          val(initial, 'monthly_salary'),
          numeric: true,
          decimals: 2,
        ),
        if (canMoveOpening)
          const HrField(
            'move_opening',
            'Apertura de vacaciones en cero',
            'true',
            options: {
              'true': 'Mover a la fecha real de ingreso',
              'false': 'Conservar apertura actual',
            },
            boolean: true,
          ),
        const HrField(
          'reason',
          'Motivo de la corrección',
          'Corrección de fecha real de ingreso',
        ),
      ],
      info:
          'Fecha registrada: $old. Confirma el salario que realmente tenía al comenzar (no el actual si cambió). '
          'Si el salario coincide con el inicial registrado, se amplía su vigencia sin crear un cambio ficticio. '
          'No se modifican ni generan pagos históricos, incidencias u otras políticas de la empresa. '
          'El saldo automático de vacaciones se recalcula desde el ingreso si no hay apertura explícita; si existe una apertura con saldo o fecha diferente se conserva y debe revisarse por separado.',
    );
    if (d == null || !mounted) return;
    final corrected = val(d, 'new_date');
    if (corrected.compareTo(old) >= 0 || corrected.compareTo(today) > 0) {
      message('La fecha debe ser anterior a $old y no futura.');
      return;
    }
    if (number(d['salary']) <= 0) {
      message('Confirma el salario inicial real.');
      return;
    }
    final id = val(worker, 'id');
    await run(() async {
      await supabase.rpc(
        'hr_correct_hire_date',
        params: {
          'p_employee': id,
          'p_expected_old': old,
          'p_new': corrected,
          'p_currency': d['currency'],
          'p_salary': d['salary'],
          'p_move_opening': d['move_opening'] == true,
          'p_reason': d['reason'],
        },
      );
    });
  }

  Future<void> policy() async {
    final id = companyId;
    if (id == null) return;
    final last = policies.firstOrNull;
    final rawBands = last?['ir_bands'];
    final bands = rawBands is List && rawBands.length == 5
        ? rawBands.map((b) => HrRow.from(b as Map)).toList()
        : hrDefaultBands;
    final data = await form(
      'Nueva política con vigencia',
      [
        HrField('effective_on', 'Vigente desde', today, date: true),
        HrField(
          'pay_frequency',
          'Frecuencia de pago',
          val(last, 'pay_frequency', 'quincenal'),
          options: frequencies,
        ),
        HrField(
          'monthly_days',
          'Divisor de salario mensual (días)',
          val(last, 'monthly_days', '30'),
          numeric: true,
        ),
        HrField(
          'daily_hours',
          'Horas de jornada diaria',
          val(last, 'daily_hours', '8'),
          numeric: true,
        ),
        HrField(
          'vacation_days_year',
          'Días de vacaciones por año (30 = 2.5 al mes)',
          val(last, 'vacation_days_year', '30'),
          numeric: true,
        ),
        HrField(
          'overtime_factor',
          'Factor de horas extra (total)',
          val(last, 'overtime_factor', '2'),
          numeric: true,
        ),
        HrField(
          'holiday_factor',
          'Factor feriado (total)',
          val(last, 'holiday_factor', '2'),
          numeric: true,
        ),
        HrField(
          'employee_inss_pct',
          'INSS laboral (%)',
          val(last, 'employee_inss_pct'),
          numeric: true,
        ),
        HrField(
          'employer_inss_pct',
          'INSS patronal (%)',
          val(last, 'employer_inss_pct'),
          numeric: true,
        ),
        HrField(
          'inatec_pct',
          'INATEC patronal (%)',
          val(last, 'inatec_pct', '2'),
          numeric: true,
        ),
        for (var i = 0; i < 5; i++) ...[
          if (i > 0)
            HrField(
              'ir_from_$i',
              'IR banda ${i + 1}: desde C\$ anuales',
              '${bands[i]['from']}',
              numeric: true,
            ),
          HrField(
            'ir_rate_$i',
            'IR banda ${i + 1}: tasa (%)',
            '${bands[i]['rate']}',
            numeric: true,
          ),
        ],
        HrField(
          'annual_bonus_months',
          'Aguinaldo: meses por año',
          val(last, 'annual_bonus_months', '1'),
          numeric: true,
        ),
        HrField(
          'seniority_months_per_year',
          'Anualidad empresarial: meses por año',
          val(last, 'seniority_months_per_year', '1'),
          numeric: true,
        ),
        HrField(
          'notes',
          'Régimen, fuente y política adicional',
          val(last, 'notes'),
          required: false,
        ),
      ],
      info:
          'Confirma las tasas según el régimen aplicable. Se crea una versión nueva; no se cambian pagos anteriores. Aguinaldo y anualidad son parámetros de referencia. Verifica los cinco tramos IR y el INATEC vigentes; no se aplican cambios a nóminas históricas.',
    );
    if (data == null || !mounted) return;
    if (number(data['vacation_days_year']) < 30) {
      message('Configura al menos 30 días al año: 2.5 por mes completo.');
      return;
    }
    final newBands = <HrRow>[
      for (var i = 0; i < 5; i++)
        {
          'from': i == 0 ? 0 : data.remove('ir_from_$i'),
          'rate': data.remove('ir_rate_$i'),
        },
    ];
    try {
      hrAnnualTax(0, newBands);
    } catch (e) {
      message('$e');
      return;
    }
    await run(
      () => saveRecord('hr_policies', {
        ...data,
        'company_id': id,
        'ir_bands': newBands,
      }),
    );
  }

  Map<String, String> get branchChoices => {
    '': 'Todas las sucursales',
    for (final e in employees)
      if (val(e, 'branch').trim().isNotEmpty)
        val(e, 'branch').trim(): val(e, 'branch').trim(),
  };

  Future<void> holiday([HrRow? r]) async {
    final id = companyId;
    if (id == null) return;
    final original = r?['calendar_reference'] == true ? null : r;
    final scope = val(r, 'scope_branch');
    final d = await form(
      'Feriado o asueto',
      [
        HrField('holiday_on', 'Fecha', val(r, 'holiday_on', today), date: true),
        HrField('name', 'Nombre', val(r, 'name')),
        HrField(
          'holiday_type',
          'Tipo',
          val(r, 'holiday_type', 'national'),
          options: hrHolidayTypes,
        ),
        HrField(
          'scope_branch',
          'Sucursal afectada',
          scope,
          options: {...branchChoices, if (scope.isNotEmpty) scope: scope},
        ),
        HrField(
          'pay_rule',
          'Tratamiento',
          val(r, 'pay_rule', 'paid'),
          options: hrHolidayRules,
        ),
        HrField(
          'vacation_days',
          'Días a descontar (solo asueto a cuenta de vacaciones)',
          number(r?['vacation_days']) == 0.5 ? '0.5' : '1',
          options: const {'1': '1 día', '0.5': 'Medio día'},
        ),
        HrField(
          'pay_factor',
          'Factor total (vacío = política vigente)',
          val(r, 'pay_factor'),
          numeric: true,
          required: false,
        ),
        HrField(
          'notes',
          'Observaciones / fuente',
          val(r, 'notes'),
          required: false,
        ),
      ],
      info:
          'El feriado nacional aplica a toda la empresa y conserva descanso pagado. Para el municipal selecciona la sucursal correspondiente; agrega términos especiales según el asueto oficial. Solo los días remunerados sugieren recargo automático. Los asuetos a cuenta de vacaciones requieren registrar la incidencia correspondiente.',
    );
    if (d == null || !mounted) return;
    d['scope_branch'] = d['scope_branch'] ?? '';
    d['vacation_days'] = d['pay_rule'] == 'vacation'
        ? number(d['vacation_days'])
        : null;
    if (d['pay_rule'] != 'paid') d['pay_factor'] = null;
    final holidayDate = DateTime.parse(d['holiday_on'] as String);
    if (holidayDate.year >= 2022 &&
        holidayDate.year <= 2100 &&
        d['pay_rule'] == 'vacation' &&
        hrCompanyLegalHolidays(
          holidayDate.year,
          company,
        ).any((h) => h['holiday_on'] == d['holiday_on'])) {
      message('Es un feriado remunerado: no se puede descontar de vacaciones.');
      return;
    }
    final factor = d['pay_factor'];
    if (factor != null && (number(factor) < 1 || number(factor) > 100)) {
      message('El factor debe estar entre 1 y 100.');
      return;
    }
    if (d['holiday_type'] == 'national' &&
        (d['scope_branch'] != '' ||
            d['pay_rule'] != 'paid' ||
            (factor != null && number(factor) < 2))) {
      message(
        'Un feriado nacional debe ser remunerado, aplicable a todos y con factor mínimo 2.',
      );
      return;
    }
    if (d['holiday_type'] == 'local' &&
        d['pay_rule'] == 'paid' &&
        factor != null &&
        number(factor) < 2) {
      message(
        'El factor de un feriado municipal remunerado debe ser al menos 2.',
      );
      return;
    }
    if (d['holiday_type'] == 'local' && d['scope_branch'] == '') {
      final confirm = await showDialog<bool>(
        context: context,
        builder: (ctx) => AlertDialog(
          title: const Text('Asueto municipal para toda la empresa'),
          content: const Text(
            'Confirma solo si todos los trabajadores laboran en el municipio donde aplica el asueto.',
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx, false),
              child: const Text('Cancelar'),
            ),
            FilledButton(
              onPressed: () => Navigator.pop(ctx, true),
              child: const Text('Confirmar'),
            ),
          ],
        ),
      );
      if (confirm != true || !mounted) return;
    }
    final dup = holidays.any(
      (h) => h['id'] != original?['id'] && hrHolidayKey(h) == hrHolidayKey(d),
    );
    if (dup) {
      message(
        'Ya hay un feriado para esa fecha y sucursal. Edita el existente.',
      );
      return;
    }
    await run(
      () => saveRecord('hr_holidays', {
        ...d,
        'company_id': id,
      }, original: original),
    );
  }

  Future<void> generateHolidays() async {
    final id = companyId;
    if (id == null) return;
    if (!hrCompanyIsNicaragua(company)) {
      message(
        'No hay catálogo automático para este país. Registra los feriados oficiales manualmente.',
      );
      return;
    }
    final choice = await form(
      'Generar feriados de Nicaragua',
      [
        HrField('year', 'Año', calendarMonth.year.toString(), numeric: true),
        HrField(
          'managua',
          'Agregar asuetos de Managua para una sucursal',
          '__none__',
          options: {
            '__none__': hrCompanyIsManagua(company)
                ? 'Nacionales y municipales de Managua'
                : 'Solo feriados nacionales',
            for (final e in branchChoices.entries)
              if (e.key.isNotEmpty) e.key: 'Managua: ${e.value}',
          },
        ),
      ],
      info:
          'Calendario legal de referencia desde 2022, incluida la reforma de enero de 2026 y las fechas móviles de Semana Santa. Selecciona una sucursal para los asuetos de Managua solo si realmente está ubicada allí. Los asuetos extraordinarios y futuras reformas se agregan manualmente.',
    );
    if (choice == null || !mounted) return;
    final year = number(choice['year']);
    if (year != year.roundToDouble() || year < 2022 || year > 2100) {
      message('Selecciona un año completo entre 2022 y 2100.');
      return;
    }
    final rows = hrNicaraguaHolidays(
      year.toInt(),
      managuaAll: hrCompanyIsManagua(company),
      managuaBranch: choice['managua'] == '__none__'
          ? null
          : choice['managua'] as String?,
    );
    rows.addAll(hrOptionalVacationDays(year.toInt()));
    rows.sort((a, b) => val(a, 'holiday_on').compareTo(val(b, 'holiday_on')));
    final keys = holidays.map(hrHolidayKey).toSet();
    final pending = rows.where((r) => !keys.contains(hrHolidayKey(r))).toList();
    if (pending.isEmpty) {
      message('Los feriados seleccionados ya están registrados.');
      return;
    }
    final selected = pending
        .where((r) => r['pay_rule'] != 'vacation')
        .map(hrHolidayKey)
        .toSet();
    final approved = await showDialog<List<HrRow>>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, change) => AlertDialog(
          title: Text('Revisar calendario ${year.toInt()}'),
          content: SizedBox(
            width: 620,
            height: 420,
            child: Column(
              children: [
                Text(
                  '${pending.length} disponibles · ${rows.length - pending.length} existentes; no se reemplazan. Los opcionales a cuenta de vacaciones empiezan sin seleccionar.',
                ),
                const SizedBox(height: 8),
                Expanded(
                  child: ListView(
                    children: [
                      for (final r in pending)
                        CheckboxListTile(
                          value: selected.contains(hrHolidayKey(r)),
                          title: Text(val(r, 'name')),
                          subtitle: Text(
                            '${val(r, 'holiday_on')} · ${hrHolidayRules[r['pay_rule']]} · ${val(r, 'scope_branch').isEmpty ? 'Todas las sucursales' : val(r, 'scope_branch')}',
                          ),
                          onChanged: (v) => change(() {
                            if (v == true) {
                              selected.add(hrHolidayKey(r));
                            } else {
                              selected.remove(hrHolidayKey(r));
                            }
                          }),
                        ),
                    ],
                  ),
                ),
              ],
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx),
              child: const Text('Cancelar'),
            ),
            FilledButton(
              onPressed: selected.isEmpty
                  ? null
                  : () => Navigator.pop(
                      ctx,
                      pending
                          .where((r) => selected.contains(hrHolidayKey(r)))
                          .toList(),
                    ),
              child: Text('Guardar ${selected.length}'),
            ),
          ],
        ),
      ),
    );
    if (approved == null || approved.isEmpty || !mounted) return;
    await run(() async {
      await supabase.rpc(
        'hr_import_holidays',
        params: {'p_company': id, 'p_rows': approved},
      );
    });
  }

  Future<void> confirmHolidayVacation(HrRow r) async {
    final date = val(r, 'holiday_on');
    final year = DateTime.parse(date).year;
    if (year >= 2022 &&
        year <= 2100 &&
        hrCompanyLegalHolidays(
          year,
          company,
        ).any((h) => h['holiday_on'] == date)) {
      message('Es un feriado remunerado: no se puede descontar de vacaciones.');
      return;
    }
    if (date.compareTo(today) > 0) {
      message('Confirma el descanso solo una vez disfrutado.');
      return;
    }
    final eligible = employees
        .where(
          (e) =>
              val(e, 'hired_on').compareTo(date) <= 0 &&
              (e['ended_on'] == null ||
                  val(e, 'ended_on').compareTo(date) >= 0) &&
              (hrBranchKey(r['scope_branch']).isEmpty ||
                  hrBranchKey(e['branch']) == hrBranchKey(r['scope_branch'])),
        )
        .toList();
    if (eligible.isEmpty) {
      message('No hay trabajadores aplicables a esta fecha y sucursal.');
      return;
    }
    final choice = await form(
      'Confirmar descanso disfrutado',
      [
        HrField(
          'employee_id',
          'Trabajador',
          val(eligible.first, 'id'),
          options: {
            for (final e in eligible) val(e, 'id'): val(e, 'full_name'),
          },
        ),
      ],
      info:
          '${val(r, 'name')} · $date. Se descontarán ${r['vacation_days'] ?? 1} día(s) del saldo de vacaciones únicamente de este trabajador. Confirma solo si realmente disfrutó el descanso.',
    );
    if (choice == null || !mounted) return;
    await run(() async {
      await supabase.rpc(
        'hr_confirm_holiday_vacation',
        params: {'p_holiday': r['id'], 'p_employee': choice['employee_id']},
      );
    });
  }

  String eventHolidayLabel(HrRow r) {
    if (r['kind'] != 'attendance' && r['kind'] != 'holiday_work') return '';
    final emp = employees.where((e) => e['id'] == r['employee_id']).firstOrNull;
    if (emp == null) return '';
    final applicable = hrApplicableHolidays(
      holidays,
      val(r, 'event_on'),
      emp['branch'],
    );
    if (applicable.isEmpty)
      return r['kind'] == 'holiday_work'
          ? ' · Feriado manual (revisar fecha)'
          : '';
    return ' · ${applicable.map((h) => val(h, 'name')).join(' / ')}';
  }

  Map<String, String> get employeeChoices => {
    for (final e in employees)
      val(
        e,
        'id',
      ): '${val(e, 'full_name')} · ${val(e, 'currency')}${e['ended_on'] == null ? '' : ' (baja)'}',
  };
  String employeeName(dynamic id) =>
      employees
          .where((e) => e['id'] == id)
          .map((e) => val(e, 'full_name'))
          .firstOrNull ??
      'Trabajador';

  Future<void> event([
    HrRow? r,
    HrRow? worker,
    String? date,
    String? kind,
    String? defaultQuantity,
  ]) async {
    if (r?['clock_in'] != null) {
      await attendanceClock(
        worker:
            worker ??
            employees.where((e) => e['id'] == r?['employee_id']).firstOrNull,
        original: r,
      );
      return;
    }
    if (r?['kind'] == 'automation_superseded') {
      message('Sugerencia histórica sustituida por una incidencia real.');
      return;
    }
    if (r?['holiday_vacation_id'] != null) {
      message(
        'Descanso confirmado desde el calendario. Si necesitas corregir el saldo, registra un ajuste de vacaciones con su motivo.',
      );
      return;
    }
    final id = companyId;
    if (id == null || employees.isEmpty) {
      message('Registra un trabajador primero.');
      return;
    }
    final d = await form(
      'Incidencia o prestación',
      [
        HrField(
          'employee_id',
          'Trabajador',
          val(r, 'employee_id', choicesFor(worker).keys.first),
          options: choicesFor(worker),
        ),
        HrField(
          'event_on',
          'Fecha',
          val(r, 'event_on', date ?? today),
          date: true,
        ),
        HrField(
          'kind',
          'Concepto',
          r?['kind'] == 'attendance_assumed'
              ? 'attendance'
              : r?['kind'] == 'absence_suggested'
              ? 'absence'
              : val(r, 'kind', kind ?? 'attendance'),
          options: {
            for (final e in eventKinds.entries)
              if (![
                    'attendance_assumed',
                    'absence_suggested',
                    'automation_superseded',
                  ].contains(e.key) &&
                  (r != null ||
                      !['advance', 'loan', 'loan_repayment'].contains(e.key)))
                e.key: e.value,
          },
        ),
        HrField(
          'quantity',
          'Cantidad (según unidad del concepto)',
          val(r, 'quantity', defaultQuantity ?? '1'),
          numeric: true,
          signed: true,
        ),
        HrField('notes', 'Detalle', val(r, 'notes'), required: false),
      ],
      info:
          'Las incidencias se registran para revisión. La asistencia en feriados remunerados se detecta en nómina; no dupliques con otra incidencia. Los días disfrutados descuentan el saldo; registra días pagados manualmente solo si son históricos o parte de una liquidación combinada. Los pagos específicos de vacaciones descuentan días automáticamente. Si activaste el devengo automático, las acumulaciones manuales posteriores a la apertura no se suman.',
    );
    if (d == null || !mounted) return;
    if (d['kind'] == 'vacation_accrual' && r?['kind'] != 'vacation_accrual') {
      final emp = employees
          .where((e) => e['id'] == d['employee_id'])
          .firstOrNull;
      if (emp != null && effectiveVacationOpening(emp) != null) {
        message(
          'El devengo es automático. Usa ajuste de vacaciones si necesitas corregir el saldo.',
        );
        return;
      }
    }
    if (d['kind'] == 'vacation_taken') {
      if (![0.5, 1].contains(number(d['quantity']))) {
        message(
          'Registra medio día o un día; para varios días usa Programar vacaciones por rango.',
        );
        return;
      }

      final date = DateTime.parse(val(d, 'event_on'));
      if (val(d, 'event_on').compareTo(today) > 0) {
        message('Para fechas futuras registra vacaciones programadas.');
        return;
      }
      if (date.year >= 2022 &&
          date.year <= 2100 &&
          hrCompanyLegalHolidays(
            date.year,
            company,
          ).any((h) => h['holiday_on'] == d['event_on'])) {
        message('El feriado remunerado no se descuenta como vacaciones.');
        return;
      }
    }
    await run(
      () => saveRecord('hr_events', {...d, 'company_id': id}, original: r),
    );
  }

  String employeePayFrequency(HrRow emp, HrRow? policy) => val(
    emp,
    'pay_frequency_override',
    val(policy, 'pay_frequency', 'quincenal'),
  );

  int? employeeMonthlyDay(HrRow emp) => int.tryParse(
    val(emp, 'monthly_cycle_day', val(automationSettings, 'monthly_cycle_day')),
  );

  Future<void> configureEmployeePayment(HrRow emp) async {
    final d = await form(
      'Ciclo de pago del trabajador',
      [
        HrField(
          'pay_frequency_override',
          'Frecuencia',
          val(emp, 'pay_frequency_override', 'monthly'),
          options: {'inherit': 'Según política de la empresa', ...frequencies},
        ),
        HrField(
          'monthly_cycle_day',
          'Día fijo del pago mensual (1–31)',
          val(
            emp,
            'monthly_cycle_day',
            val(automationSettings, 'monthly_cycle_day', '15'),
          ),
          numeric: true,
          decimals: 0,
          required: false,
        ),
      ],
      info:
          'Si eliges Mensual y día 15, el período será del 16 anterior al 15 actual. Deja el día vacío para heredar el de la empresa. El primer período puede ser parcial.',
    );
    if (d == null || !mounted) return;
    final day = d['monthly_cycle_day'];
    if (day != null && (number(day) < 1 || number(day) > 31)) {
      message('El día fijo debe estar entre 1 y 31.');
      return;
    }
    await run(() async {
      await supabase
          .from('hr_employees')
          .update({
            'pay_frequency_override': d['pay_frequency_override'] == 'inherit'
                ? null
                : d['pay_frequency_override'],
            'monthly_cycle_day': day == null ? null : number(day).toInt(),
          })
          .eq('id', val(emp, 'id'))
          .eq('user_id', uid);
    });
  }

  List<HrRow> workerBenefitPlans(HrRow worker) =>
      benefitPlans.where((p) => p['employee_id'] == worker['id']).toList();

  Future<void> configureBenefitPlan([HrRow? worker, HrRow? plan]) async {
    if (employees.isEmpty) {
      message('Registra un trabajador primero.');
      return;
    }
    if (worker == null) {
      final selection = await form('Trabajador para el plan', [
        HrField(
          'employee',
          'Trabajador',
          employeeChoices.keys.first,
          options: employeeChoices,
        ),
      ]);
      if (selection == null || !mounted) return;
      worker = employees.firstWhere((r) => r['id'] == selection['employee']);
    }
    final emp = worker;
    final now = DateTime.now();
    final hired = DateTime.parse(val(emp, 'hired_on'));
    // Default editable planning interval, not a declaration of a statutory cycle.
    final start = hired.isAfter(DateTime(now.year, 1, 1))
        ? hired
        : DateTime(now.year, 1, 1);
    final end = DateTime(start.year + 1, start.month, start.day - 1);
    final day = employeeMonthlyDay(emp) ?? 15;
    var due = hrMonthlyDue(now, day);
    if (due.isBefore(DateTime(now.year, now.month, now.day))) {
      due = hrMonthlyDue(DateTime(now.year, now.month + 1), day);
    }
    if (due.isBefore(start)) due = start;
    final d = await form(
      plan == null
          ? 'Nuevo plan de prestaciones'
          : 'Editar plan de prestaciones',
      [
        if (plan == null) ...[
          const HrField(
            'kind',
            'Prestación',
            'annuality',
            options: {
              'annuality': 'Anualidad (política empresarial)',
              'aguinaldo': 'Aguinaldo',
            },
          ),
          HrField(
            'currency',
            'Moneda',
            val(emp, 'currency'),
            options: const {'NIO': 'NIO', 'USD': 'USD'},
          ),
          HrField(
            'period_start',
            'Período de prestación desde',
            hrDate(start),
            date: true,
          ),
          HrField(
            'period_end',
            'Período de prestación hasta',
            hrDate(end),
            date: true,
          ),
        ],
        HrField(
          'first_due',
          'Primera cuota programada',
          val(plan, 'first_due', hrDate(due)),
          date: true,
        ),
        HrField(
          'frequency',
          'Periodicidad',
          val(plan, 'frequency', 'monthly'),
          options: const {
            'monthly': 'Mensual (día de la primera cuota)',
            'quincenal': 'Quincenal (15 y fin de mes)',
            'manual': 'Solo abonos manuales',
          },
        ),
        HrField(
          'installments',
          'Cantidad de cuotas (1–120)',
          val(plan, 'installments', '12'),
          numeric: true,
          decimals: 0,
        ),
        HrField(
          'target_mode',
          'Cálculo del total proyectado',
          val(plan, 'target_mode', 'salary'),
          options: const {
            'salary': 'Multiplicador del salario mensual vigente',
            'fixed': 'Importe total fijo',
          },
        ),
        HrField(
          'target_value',
          'Multiplicador o importe fijo',
          val(plan, 'target_value', '1'),
          numeric: true,
          decimals: 4,
        ),
        HrField(
          'auto_include',
          'Incluir cuotas vencidas al preparar nómina',
          val(plan, 'auto_include', 'true'),
          boolean: true,
          options: const {
            'true': 'Sí',
            'false': 'No, elegir abonos manualmente',
          },
        ),
        HrField(
          'active',
          'Estado',
          val(plan, 'active', 'true'),
          boolean: true,
          options: const {'true': 'Activo', 'false': 'Pausado'},
        ),
      ],
      info:
          'Cada prestación tiene su propio período. Las fechas iniciales son sugeridas y editables, no definen un período legal. Multiplicador 1 = un salario mensual; puedes elegir un importe fijo. Los anticipos se distinguen de cuotas programadas. Revisa las obligaciones y deducciones aplicables; la anualidad empresarial no liquida automáticamente una indemnización legal.',
    );
    if (d == null || !mounted) return;
    if (number(d['installments']) < 1 ||
        number(d['installments']) > 120 ||
        number(d['target_value']) <= 0 ||
        (d['target_mode'] == 'salary' && number(d['target_value']) > 120)) {
      message('Revisa la cantidad de cuotas y el importe o multiplicador.');
      return;
    }
    if (d['frequency'] == 'manual' && d['auto_include'] == true) {
      message('Para abonos manuales selecciona No en inclusión automática.');
      return;
    }
    await run(() async {
      await supabase.rpc(
        'hr_save_benefit_plan',
        params: {
          'p_id': plan?['id'],
          'p_employee': emp['id'],
          'p_kind': plan?['kind'] ?? d['kind'],
          'p_currency': plan?['currency'] ?? d['currency'],
          'p_start': plan?['period_start'] ?? d['period_start'],
          'p_end': plan?['period_end'] ?? d['period_end'],
          'p_first_due': d['first_due'],
          'p_frequency': d['frequency'],
          'p_installments': number(d['installments']).toInt(),
          'p_target_mode': d['target_mode'],
          'p_target_value': d['target_value'],
          'p_auto': d['auto_include'],
          'p_active': d['active'],
        },
      );
    });
  }

  List<Widget> benefitPlanContent([HrRow? worker]) => [
    action(
      'Configurar plan de anualidad o aguinaldo',
      () => configureBenefitPlan(worker),
    ),
    const Text(
      'Cuotas independientes: el importe pagado se descuenta del saldo del plan. Las cuotas en borrador están reservadas, no pagadas.',
    ),
    for (final plan
        in (worker == null ? benefitPlans : workerBenefitPlans(worker)))
      benefitPlanCard(plan),
  ];

  Widget benefitPlanCard(HrRow plan) {
    final curr = val(plan, 'currency');
    final emp = employees
        .where((e) => e['id'] == plan['employee_id'])
        .firstOrNull;
    final salary = hrEffective(
      salaries.where((r) => r['employee_id'] == plan['employee_id']).toList(),
      val(plan, 'period_end').compareTo(today) < 0
          ? val(plan, 'period_end')
          : today,
    );
    final double? target = plan['target_mode'] == 'fixed'
        ? number(plan['target_value'])
        : salary?['currency'] == curr
        ? number(salary?['monthly_salary']) * number(plan['target_value'])
        : null;
    final paid = hrBenefitPlanPaid(plan, payments, 'paid');
    final reserved = hrBenefitPlanPaid(plan, payments, 'draft');
    final from = val(plan, 'period_start');
    final end = val(plan, 'period_end');
    final until = end.compareTo(today) < 0 ? end : today;
    final units = until.compareTo(from) < 0
        ? 0.0
        : hrAccrual(
            from: from,
            through: until,
            policies: policies,
            annualField: plan['kind'] == 'annuality'
                ? 'seniority_months_per_year'
                : 'annual_bonus_months',
          );
    final accrued = units != null && salary?['currency'] == curr
        ? units * number(salary?['monthly_salary'])
        : null;
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              '${paymentKinds[plan['kind']]} · ${employeeName(plan['employee_id'])}',
              style: Theme.of(context).textTheme.titleMedium,
            ),
            Text(
              '$from — $end · ${plan['active'] == true ? 'Activo' : 'Pausado'}',
            ),
            Text(
              '${val(plan, 'installments')} cuotas · ${switch (plan['frequency']) {
                'monthly' => 'Mensual',
                'quincenal' => 'Quincenal',
                _ => 'Manual',
              }} · Desde ${val(plan, 'first_due')} · ${plan['auto_include'] == true ? 'Inclusión automática' : 'Inclusión manual'}',
            ),
            Text(
              'Total proyectado: ${target == null ? 'Revisar moneda/salario' : amount(target, curr)}',
            ),
            Text(
              'Acumulado estimado según política: ${accrued == null ? 'Sin referencia' : amount(accrued, curr)}',
            ),
            Text(
              'Pagado: ${amount(paid, curr)} · Reservado: ${amount(reserved, curr)}',
            ),
            if (target != null) ...[
              Text(
                'Pendiente de pago: ${amount((target - paid).clamp(0, double.infinity), curr)}',
              ),
              Text(
                'Disponible para preparar: ${amount((target - paid - reserved).clamp(0, double.infinity), curr)}',
              ),
              if (paid + reserved > target)
                Text(
                  'Exceso sobre proyección: ${amount(paid + reserved - target, curr)}',
                ),
              if (target > 0)
                Padding(
                  padding: const EdgeInsets.symmetric(vertical: 8),
                  child: LinearProgressIndicator(
                    value: (paid / target).clamp(0.0, 1.0),
                  ),
                ),
            ],
            if (emp != null)
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  OutlinedButton.icon(
                    onPressed: saving
                        ? null
                        : () => configureBenefitPlan(emp, plan),
                    icon: const Icon(Icons.edit_outlined),
                    label: const Text('Editar plan'),
                  ),
                  if (target != null && target > paid + reserved)
                    FilledButton.tonal(
                      onPressed: saving
                          ? null
                          : () => newPayment(emp, val(plan, 'kind'), plan),
                      child: const Text('Registrar abono separado'),
                    ),
                ],
              ),
          ],
        ),
      ),
    );
  }

  Future<void> newPayment([
    HrRow? worker,
    String paymentKind = 'payroll',
    HrRow? benefitPlan,
  ]) async {
    if (employees.isEmpty || policies.isEmpty) {
      message('Registra trabajadores y una política vigente primero.');
      return;
    }
    final choice = await form('Preparar pago', [
      HrField(
        'employee_id',
        'Trabajador',
        choicesFor(worker).keys.first,
        options: choicesFor(worker),
      ),
      HrField(
        'kind',
        'Concepto',
        paymentKind,
        options: benefitPlan == null
            ? paymentKinds
            : {paymentKind: paymentKinds[paymentKind]!},
      ),
    ]);
    if (choice == null || !mounted) return;
    final emp = employees.firstWhere((e) => e['id'] == choice['employee_id']);
    final payroll = choice['kind'] == 'payroll';
    final now = DateTime.now();
    final month = worker == null ? now : workerMonth;
    final day = employeeMonthlyDay(emp);
    final policyAtMonth = hrEffective(
      policies,
      hrDate(DateTime(month.year, month.month + 1, 0)),
    );
    final fixedMonthly =
        payroll &&
        day != null &&
        employeePayFrequency(emp, policyAtMonth) == 'monthly';
    final cycle = fixedMonthly ? hrMonthlyCycle(month, day) : null;
    final hired = DateTime.parse(val(emp, 'hired_on'));
    var suggestedStart = cycle?.start ?? DateTime(now.year, now.month, 1);
    var suggestedEnd = cycle?.end ?? DateTime(now.year, now.month, now.day);
    if (benefitPlan != null) {
      suggestedStart = DateTime.parse(val(benefitPlan, 'period_start'));
      suggestedEnd = DateTime.parse(val(benefitPlan, 'period_end'));
    }
    if (payroll && hired.isAfter(suggestedStart)) suggestedStart = hired;
    final ended = DateTime.tryParse(val(emp, 'ended_on'));
    if (payroll && ended != null && ended.isBefore(suggestedEnd))
      suggestedEnd = ended;
    final dates = await form(
      'Período a liquidar',
      [
        HrField('start', 'Desde', hrDate(suggestedStart), date: true),
        HrField('end', 'Hasta', hrDate(suggestedEnd), date: true),
      ],
      info: fixedMonthly
          ? 'Ciclo mensual con pago el día $day. Puedes preparar un borrador antes de desembolsar. Si el ingreso fue durante el ciclo, se sugiere un pago proporcional.'
          : null,
    );
    if (dates == null || !mounted) return;
    final start = DateTime.parse(dates['start'] as String);
    final end = DateTime.parse(dates['end'] as String);
    if (benefitPlan != null &&
        (hrDate(start) != val(benefitPlan, 'period_start') ||
            hrDate(end) != val(benefitPlan, 'period_end'))) {
      message('Usa el período exacto del plan para registrar su abono.');
      return;
    }
    if (end.isBefore(start)) {
      message('La fecha final no puede ser anterior al inicio.');
      return;
    }
    if (payroll &&
        (start.isBefore(hired) || (ended != null && end.isAfter(ended)))) {
      message('El período debe estar dentro de las fechas de contratación.');
      return;
    }
    if (payroll &&
        hrEffective(policies, hrDate(start)) == null &&
        policies.isNotEmpty) {
      final earliest = [...policies]
        ..sort(
          (a, b) => val(a, 'effective_on').compareTo(val(b, 'effective_on')),
        );
      final ok = await showDialog<bool>(
        context: context,
        builder: (ctx) => AlertDialog(
          title: const Text('Falta política al inicio del período'),
          content: Text(
            'La primera política comienza el ${val(earliest.first, 'effective_on')}. ¿Confirmas que esa misma política ya aplicaba desde ${hrDate(start)}? Esto afecta la vigencia histórica de la empresa.',
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx, false),
              child: const Text('Cancelar'),
            ),
            FilledButton(
              onPressed: () => Navigator.pop(ctx, true),
              child: const Text('Confirmar vigencia'),
            ),
          ],
        ),
      );
      if (ok != true || !mounted) return;
      await run(() async {
        await supabase.rpc(
          'hr_backdate_first_policy',
          params: {
            'p_company': val(emp, 'company_id'),
            'p_new_start': hrDate(start),
          },
        );
      });
      if (!mounted || hrEffective(policies, hrDate(start)) == null) return;
    }
    final currentPolicy = hrEffective(policies, hrDate(end));
    if (currentPolicy == null) {
      message('No hay una política vigente para ese período.');
      return;
    }
    if (payroll &&
        val(currentPolicy, 'effective_on').compareTo(hrDate(start)) > 0) {
      message(
        'La política cambia el ${val(currentPolicy, 'effective_on')}. Divide el período en esa fecha.',
      );
      return;
    }
    final days =
        DateTime.utc(
          end.year,
          end.month,
          end.day,
        ).difference(DateTime.utc(start.year, start.month, start.day)).inDays +
        1;
    final sal = hrEffective(
      salaries.where((r) => r['employee_id'] == emp['id']).toList(),
      dates['end'] as String,
    );
    if (sal == null) {
      message('No existe salario vigente.');
      return;
    }
    if (payroll &&
        val(sal, 'effective_on').compareTo(dates['start'] as String) > 0) {
      message('Divide la nómina según la vigencia del salario.');
      return;
    }
    final salary = number(sal['monthly_salary']);
    final payCurrency = val(sal, 'currency');
    final eligibleLoans = loans
        .where(
          (l) =>
              l['employee_id'] == emp['id'] &&
              l['currency'] == payCurrency &&
              l['status'] == 'active' &&
              hrLoanAvailable(l, loanReceipts, payments) > 0 &&
              val(l, 'loan_on').compareTo(dates['end'] as String) <= 0,
        )
        .toList();
    final loanOptions = {
      'none': 'Sin descuento de préstamo',
      for (final l in eligibleLoans)
        val(
          l,
          'id',
        ): '${val(l, 'loan_on')} · Disponible ${amount(hrLoanAvailable(l, loanReceipts, payments), payCurrency)} · Cuota ${amount(l['suggested_installment'], payCurrency)}',
    };

    final payFrequency = employeePayFrequency(emp, currentPolicy);
    final fixedShare = payFrequency == 'monthly' && day != null
        ? hrMonthlyPayShare(
            start,
            end,
            day,
            number(currentPolicy['monthly_days']),
          )
        : null;
    final wholeMonth =
        start.day == 1 &&
        start.year == end.year &&
        start.month == end.month &&
        end.day == DateTime(end.year, end.month + 1, 0).day;
    final halfMonth =
        start.year == end.year &&
        start.month == end.month &&
        ((start.day == 1 && end.day == 15) ||
            (start.day == 16 &&
                end.day == DateTime(end.year, end.month + 1, 0).day));
    double? benefitReference(String field) {
      final units = hrAccrual(
        from: dates['start'] as String,
        through: dates['end'] as String,
        policies: policies,
        annualField: field,
      );
      return units == null ? null : salary * units;
    }

    final double? reference = switch (choice['kind']) {
      'payroll' =>
        fixedShare != null
            ? salary * fixedShare
            : wholeMonth
            ? salary
            : halfMonth && payFrequency == 'quincenal'
            ? salary / 2
            : salary * days / number(currentPolicy['monthly_days']),
      'aguinaldo' => benefitReference('annual_bonus_months'),
      'annuality' => benefitReference('seniority_months_per_year'),
      _ => null,
    };
    final previouslyPrepared = payroll
        ? 0.0
        : payments
              .where(
                (p) =>
                    p['employee_id'] == emp['id'] &&
                    p['currency'] == payCurrency &&
                    p['status'] != 'void',
              )
              .fold<double>(
                0,
                (sum, p) =>
                    sum +
                    (['annuality', 'aguinaldo'].contains(choice['kind'])
                        ? hrBenefitPaymentAmount(
                            p,
                            val(choice, 'kind'),
                            hrDate(start),
                            hrDate(end),
                          )
                        : p['kind'] == choice['kind'] &&
                              p['period_start'] == dates['start'] &&
                              p['period_end'] == dates['end']
                        ? number(p['gross_amount'])
                        : 0),
              );
    List<HrRow> benefitQuotes = [];
    String benefitWarning = '';
    if (payroll && workerBenefitPlans(emp).any((p) => p['active'] == true)) {
      try {
        final raw = await supabase.rpc(
          'hr_benefit_preview',
          params: {'p_employee': emp['id'], 'p_as_of': hrDate(end)},
        );
        final allQuotes = (raw as List)
            .map((r) => HrRow.from(r as Map))
            .toList();
        if (allQuotes.any(
          (r) =>
              r['active'] == true &&
              val(r, 'period_start').compareTo(hrDate(end)) <= 0 &&
              (r['available'] == null ||
                  (r['currency'] != payCurrency && number(r['available']) > 0)),
        )) {
          benefitWarning =
              'Hay planes de prestaciones en otra moneda o sin salario de referencia. Revisa y registra esos abonos por separado.';
        }
        benefitQuotes = allQuotes
            .where(
              (r) =>
                  r['active'] == true &&
                  r['currency'] == payCurrency &&
                  r['available'] != null &&
                  number(r['available']) > 0 &&
                  val(r, 'period_start').compareTo(hrDate(end)) <= 0,
            )
            .toList();
      } catch (e) {
        if (mounted) message('No se pudieron calcular las cuotas: $e');
        return;
      }
      if (!mounted) return;
    }
    var suggested = reference == null
        ? null
        : (reference - previouslyPrepared).clamp(0, double.infinity).toDouble();
    if (benefitPlan != null) {
      if (payCurrency != val(benefitPlan, 'currency')) {
        message(
          'La moneda del plan no coincide con el salario histórico del período.',
        );
        return;
      }
      try {
        final raw = await supabase.rpc(
          'hr_benefit_preview',
          params: {'p_employee': emp['id'], 'p_as_of': hrDate(end)},
        );
        final quote = (raw as List)
            .map((r) => HrRow.from(r as Map))
            .where((r) => r['plan_id'] == benefitPlan['id'])
            .firstOrNull;
        if (quote == null ||
            quote['available'] == null ||
            number(quote['available']) <= 0) {
          if (mounted) message('No hay saldo disponible para este plan.');
          return;
        }
        suggested = (number(quote['target']) / number(quote['installments']))
            .clamp(0.0, number(quote['available']));
      } catch (e) {
        if (mounted) message('No se pudo consultar el saldo del plan: $e');
        return;
      }
      if (!mounted) return;
    }
    double eventTotal(String kind) => events
        .where(
          (r) =>
              r['employee_id'] == emp['id'] &&
              r['kind'] == kind &&
              val(r, 'event_on').compareTo(dates['start'] as String) >= 0 &&
              val(r, 'event_on').compareTo(dates['end'] as String) <= 0,
        )
        .fold<double>(0, (s, r) => s + number(r['quantity']));
    List<HrRow> holidayItems = [];
    if (payroll) {
      try {
        final raw = await supabase.rpc(
          'hr_holiday_work_summary',
          params: {
            'p_employee': emp['id'],
            'p_start': dates['start'],
            'p_end': dates['end'],
          },
        );
        holidayItems = (raw as List).map((r) => HrRow.from(r as Map)).toList();
      } catch (e) {
        if (mounted) message('No se pudo calcular feriados: $e');
        return;
      }
      if (!mounted) return;
    }
    final detectedDays = holidayItems.fold<double>(
      0,
      (sum, r) => sum + number(r['days']),
    );
    final holidayPreview = holidayItems.isEmpty
        ? 'Sin feriados trabajados detectados.'
        : holidayItems
              .map(
                (r) =>
                    "${val(r, 'date')} · ${val(r, 'name')} · ${number(r['days']).toStringAsFixed(2)} día(s) ×${val(r, 'factor')}${r['requires_review'] == true ? ' (revisar)' : ''}",
              )
              .join('\n');
    final contributionDefaults = hrPayrollContributionDefaults(
      payroll: payroll,
      automation: automationSettings?['company_id'] == emp['company_id']
          ? automationSettings
          : null,
    );
    final d = await form(
      'Borrador · ${paymentKinds[choice['kind']]}',
      [
        HrField(
          'base',
          'Importe base confirmado',
          suggested?.toStringAsFixed(2) ?? '',
          numeric: true,
        ),
        if (choice['kind'] == 'vacation')
          const HrField(
            'vacation_days',
            'Días de vacaciones liquidados',
            '',
            numeric: true,
          ),
        if (payroll) ...[
          HrField(
            'overtime',
            'Horas extraordinarias',
            eventTotal('overtime').toStringAsFixed(2),
            numeric: true,
          ),
          const HrField(
            'holiday_mode',
            'Cálculo de feriados',
            'auto',
            advanced: true,
            options: {
              'auto': 'Automático por asistencia/calendario',
              'manual': 'Manual por total de días',
            },
          ),
          HrField(
            'holidays',
            'Días feriados (solo en modo manual)',
            detectedDays.toStringAsFixed(2),
            advanced: true,
            numeric: true,
          ),
        ],
        for (final quote in benefitQuotes)
          HrField(
            'benefit_${quote['plan_id']}',
            'Cuota ${paymentKinds[quote['kind']]} · ${quote['period_start']} a ${quote['period_end']} · Disponible ${amount(quote['available'], payCurrency)}',
            (quote['auto_include'] == true ? number(quote['due']) : 0.0)
                .toStringAsFixed(2),
            numeric: true,
            decimals: 2,
            advanced:
                payroll &&
                (quote['auto_include'] != true || number(quote['due']) <= 0),
          ),
        const HrField(
          'additions',
          'Bonos / otros ingresos',
          '0',
          numeric: true,
        ),
        HrField(
          'apply_inss',
          'Aplicar INSS sobre bruto',
          contributionDefaults.applyInss.toString(),
          advanced: payroll,
          options: const {'true': 'Sí', 'false': 'No'},
          boolean: true,
        ),
        HrField(
          'apply_inatec',
          'Aplicar aporte INATEC patronal',
          contributionDefaults.applyInatec.toString(),
          advanced: payroll,
          options: const {'true': 'Sí', 'false': 'No'},
          boolean: true,
        ),
        if (payroll)
          const HrField(
            'ir_mode',
            'Método IR',
            'projection',
            advanced: true,
            options: {
              'projection': 'Proyección mensual (revisar)',
              'manual': 'Importe confirmado manualmente',
            },
          ),
        HrField(
          'ir',
          'IR manual (solo si elegís manual)',
          '0',
          advanced: payroll,
          numeric: true,
        ),
        if (payroll && eligibleLoans.isNotEmpty) ...[
          HrField(
            'loan_id',
            'Préstamo a descontar',
            'none',
            options: loanOptions,
          ),
          const HrField('loan_amount', 'Cuota a descontar', '0', numeric: true),
        ],
        const HrField(
          'deductions',
          'Otras deducciones confirmadas',
          '0',
          numeric: true,
        ),
        const HrField(
          'notes',
          'Detalle de cálculo / observaciones',
          '',
          required: false,
        ),
      ],
      info: payroll
          ? 'Salario mensual: ${amount(salary, payCurrency)} · ${dates['start']} al ${dates['end']}.\n$holidayPreview\nINSS: ${contributionDefaults.applyInss ? 'Sí' : 'No'} · INATEC: ${contributionDefaults.applyInatec ? 'Sí' : 'No'} (valores iniciales). Revisa incidencias, prestaciones y retenciones. Guardar solo prepara un borrador. $benefitWarning'
          : 'Salario mensual: ${amount(salary, payCurrency)} · ${dates['start']} al ${dates['end']}. Revisa el importe y deducciones aplicables. Guardar solo prepara un borrador.',
      advancedInfo:
          'Salario mensual vigente: ${amount(salary, payCurrency)}. Período: ${dates['start']} a ${dates['end']}. El monto sugerido es orientativo (si falta una política histórica, introdúcelo manualmente), descontando pagos y borradores de prestaciones del mismo período por ${amount(previouslyPrepared, payCurrency)}; revisa cambios salariales, prestaciones legales y deducciones. Las horas extras se sugieren desde incidencias. En modo automático, los feriados usan asistencia y calendario; una incidencia manual de feriado sustituye la asistencia de esa fecha. Revisa jornadas extraordinarias y descansos compensatorios para evitar duplicaciones.\n$holidayPreview\nEl IR puede estimarse por tarifa progresiva y verificarse en el borrador antes de pagarlo. El borrador no afecta tus cuentas. Las cuotas de prestaciones se agregan al bruto y neto después del cálculo salarial ordinario: revisa e incluye cualquier deducción o retención aplicable antes de confirmar. $benefitWarning',
    );
    if (d == null || !mounted) return;
    final irMode = d['ir_mode'] ?? 'manual';
    HrRow tax = {};
    if (irMode == 'projection') {
      final share =
          fixedShare ??
          (wholeMonth
              ? 1.0
              : halfMonth && payFrequency == 'quincenal'
              ? 0.5
              : (days / number(currentPolicy['monthly_days'])).clamp(0.0, 1.0));
      final proposedNet =
          salary *
          (1 -
              (d['apply_inss'] == true
                  ? number(currentPolicy['employee_inss_pct']) / 100
                  : 0));
      final details = await form(
        'Proyección de IR',
        [
          HrField(
            'monthly_taxable_nio',
            'Renta neta mensual proyectada (C\$)',
            payCurrency == 'NIO' ? proposedNet.toStringAsFixed(2) : '',
            numeric: true,
          ),
          HrField(
            'month_share',
            'Fracción del IR mensual para este período',
            share.toStringAsFixed(6),
            numeric: true,
            decimals: 6,
          ),
          HrField(
            'fx',
            'Tasa C\$ por unidad de moneda',
            payCurrency == 'NIO' ? '1' : '',
            numeric: true,
            decimals: 6,
          ),
        ],
        info:
            'Calcula el impuesto anual sobre la renta neta proyectada, divide entre 12 y aplica la fracción del período. Incluye ingresos variables y deducciones legales al revisar la base. No sustituye la reliquidación anual; para casos especiales utiliza IR manual.',
      );
      if (details == null || !mounted) return;
      tax = details;
    }
    if (d['loan_id'] != null &&
        d['loan_id'] != 'none' &&
        number(d['loan_amount']) <= 0) {
      message('Indica una cuota positiva.');
      return;
    }
    if ((d['loan_id'] == null || d['loan_id'] == 'none') &&
        number(d['loan_amount']) != 0) {
      message('Selecciona el préstamo de la cuota.');
      return;
    }
    final attachedBenefits = <HrRow>[];
    for (final quote in benefitQuotes) {
      final value = number(d['benefit_${quote['plan_id']}']);
      if (value > number(quote['available'])) {
        message(
          'La cuota supera el saldo disponible. Actualiza y revisa el plan.',
        );
        return;
      }
      if (value > 0)
        attachedBenefits.add({'plan_id': quote['plan_id'], 'amount': value});
    }
    final operation = toolOperationId();
    await run(() async {
      await supabase.rpc(
        'hr_create_payment_v4',
        params: {
          'p_employee': choice['employee_id'],
          'p_kind': choice['kind'],
          'p_start': dates['start'],
          'p_end': dates['end'],
          'p_base': d['base'],
          'p_overtime': d['overtime'] ?? 0,
          'p_holidays': d['holidays'] ?? 0,
          'p_additions': d['additions'],
          'p_ir': d['ir'],
          'p_deductions': d['deductions'],
          'p_apply_inss': d['apply_inss'],
          'p_notes': d['notes'],
          'p_ir_mode': irMode,
          'p_monthly_taxable_nio': tax['monthly_taxable_nio'],
          'p_month_share': tax['month_share'],
          'p_fx': tax['fx'],
          'p_apply_inatec': d['apply_inatec'],
          'p_loan': d['loan_id'] == 'none' ? null : d['loan_id'],
          'p_loan_amount': d['loan_amount'] ?? 0,
          'p_vacation_days': d['vacation_days'] ?? 0,
          'p_request': operation,
          'p_holiday_mode': d['holiday_mode'] ?? 'manual',
          'p_benefits': attachedBenefits,
        },
      );
    });
  }

  Future<void> pay(HrRow p) async {
    final List<HrRow> accounts;
    final List<HrRow> categories;
    try {
      accounts = List<HrRow>.from(
        await supabase
            .from('accounts')
            .select('id, name, currency')
            .eq('user_id', uid)
            .eq('is_active', true)
            .eq('currency', val(p, 'currency'))
            .order('name'),
      );
      categories = List<HrRow>.from(
        await supabase
            .from('categories')
            .select('id,name')
            .eq('user_id', uid)
            .eq('is_active', true)
            .eq('category_type', 'expense')
            .order('name'),
      );
    } catch (e) {
      if (mounted) message('No se pudieron obtener las cuentas: $e');
      return;
    }
    if (!mounted) return;
    if (accounts.isEmpty) {
      message('No hay cuentas activas en ${val(p, 'currency')}.');
      return;
    }
    final options = {for (final a in accounts) val(a, 'id'): val(a, 'name')};
    final d = await form(
      'Confirmar desembolso',
      [
        HrField(
          'account',
          'Cuenta de pago',
          options.keys.first,
          options: options,
        ),
        HrField(
          'category',
          'Categoría de gasto',
          'none',
          options: {
            'none': 'Sin categoría',
            for (final c in categories) val(c, 'id'): val(c, 'name'),
          },
        ),
        HrField('paid_on', 'Fecha real del pago', today, date: true),
      ],
      info:
          'Se registrará un gasto por ${amount(p['net_amount'], val(p, 'currency'))} en la cuenta seleccionada. Confirma únicamente si el dinero ya salió. ${hrBenefitDetails(p).isNotEmpty ? 'Incluye cuotas de prestaciones: verifica desglose y retenciones.' : ''}',
    );
    if (d == null || !mounted) return;
    await run(() async {
      await supabase.rpc(
        'hr_confirm_payment',
        params: {
          'p_id': p['id'],
          'p_account': d['account'],
          'p_paid_on': d['paid_on'],
          'p_category': d['category'] == 'none' ? null : d['category'],
        },
      );
    });
  }

  Future<void> voidPayment(HrRow p) async {
    final d = await form(
      'Anular registro',
      [const HrField('reason', 'Motivo', '')],
      info: p['status'] == 'paid'
          ? 'La anulación elimina el gasto vinculado y revierte el efecto en tus cuentas. Solo úsala si el pago se registró por error o fue efectivamente revertido.'
          : 'Se anulará el borrador y se conservará su historial.',
    );
    if (d == null || !mounted) return;
    await run(() async {
      await supabase.rpc(
        'hr_void_payment',
        params: {'p_id': p['id'], 'p_reason': d['reason']},
      );
    });
  }

  List<HrRow> salaryRows(HrRow e) =>
      salaries.where((r) => r['employee_id'] == e['id']).toList();

  Future<void> salaryHistory([HrRow? worker]) async {
    if (employees.isEmpty) {
      message('Registra un trabajador primero.');
      return;
    }
    final d = await form('Historial salarial', [
      HrField(
        'employee',
        'Trabajador',
        choicesFor(worker).keys.first,
        options: choicesFor(worker),
      ),
    ]);
    if (d == null || !mounted) return;
    final emp = employees.firstWhere((e) => e['id'] == d['employee']);
    final rows = salaryRows(emp);
    final add = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text('Salarios · ${val(emp, 'full_name')}'),
        scrollable: true,
        content: SizedBox(
          width: 600,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              for (final r in rows)
                ListTile(
                  title: Text(amount(r['monthly_salary'], val(r, 'currency'))),
                  subtitle: Text(
                    '${val(r, 'effective_on')} · ${val(r, 'reason')}',
                  ),
                ),
            ],
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Cerrar'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Registrar cambio'),
          ),
        ],
      ),
    );
    if (add != true || !mounted) return;
    final change = await form(
      'Cambio de salario',
      [
        HrField('effective', 'Vigente desde', today, date: true),
        HrField(
          'salary',
          'Nuevo salario mensual',
          val(emp, 'monthly_salary'),
          numeric: true,
        ),
        HrField(
          'currency',
          'Moneda',
          val(emp, 'currency'),
          options: const {'NIO': 'Córdobas', 'USD': 'Dólares'},
        ),
        const HrField('reason', 'Motivo', ''),
      ],
      info:
          'No se alteran pagos antiguos. La fecha debe ser igual o posterior a la última vigencia, y no futura. Para nóminas que crucen un cambio, separa el período.',
    );
    if (change == null || !mounted) return;
    await run(() async {
      await supabase.rpc(
        'hr_set_salary',
        params: {
          'p_employee': emp['id'],
          'p_effective': change['effective'],
          'p_currency': change['currency'],
          'p_salary': change['salary'],
          'p_reason': change['reason'],
        },
      );
    });
  }

  HrRow? opening(HrRow e) =>
      vacationOpenings.where((r) => r['employee_id'] == e['id']).firstOrNull;
  String benefitCutoff(HrRow e) =>
      e['ended_on'] != null && val(e, 'ended_on').compareTo(today) < 0
      ? val(e, 'ended_on')
      : today;
  HrRow? effectiveVacationOpening(HrRow e) {
    final saved = opening(e);
    if (saved != null) return saved;
    if (events.any(
      (r) => r['employee_id'] == e['id'] && r['kind'] == 'vacation_accrual',
    ))
      return null;
    return {
      'starts_on': val(e, 'hired_on'),
      'opening_days': 0,
      'implicit': true,
    };
  }

  double? autoVacation(HrRow e) {
    final o = effectiveVacationOpening(e);
    if (o == null) return null;
    final start = val(o, 'starts_on'), end = benefitCutoff(e);
    final accrued = hrAutomaticVacationAccrual(
      from: start,
      through: end,
      policies: policies,
    );
    if (accrued == null) return null;
    final eventsDelta = events
        .where(
          (r) =>
              r['employee_id'] == e['id'] &&
              val(r, 'event_on').compareTo(start) >= 0 &&
              val(r, 'event_on').compareTo(today) <= 0,
        )
        .fold<double>(
          0,
          (s, r) =>
              s +
              (switch (r['kind']) {
                'vacation_adjustment' => number(r['quantity']),
                'vacation_taken' =>
                  hrVacationTakenDays(r, company: company) * -1,
                'vacation_paid' => -number(r['quantity']),
                _ => 0.0,
              }),
        );
    return number(o['opening_days']) +
        accrued +
        eventsDelta -
        paidVacationDays(e, start: start);
  }

  Future<void> configureVacation(HrRow e) async {
    final o = effectiveVacationOpening(e);
    final d = await form(
      'Configurar saldo inicial de vacaciones',
      [
        HrField(
          'starts_on',
          'Devengar automáticamente desde',
          val(o, 'starts_on', today),
          date: true,
        ),
        HrField(
          'opening_days',
          'Saldo de días al día anterior',
          val(o, 'opening_days', '0'),
          numeric: true,
        ),
        HrField(
          'notes',
          'Origen del saldo / observaciones',
          val(o, 'notes'),
          required: false,
        ),
      ],
      info:
          'El saldo inicial debe incluir todo lo anterior a esta fecha. Si ya registraste acumulaciones manuales, traslada el saldo verificado al día anterior; no se duplicarán. Desde esa fecha se calcula proporcionalmente por mes y política vigente; disfrutes, pagos de días y ajustes se descuentan. No se vuelven a sumar las acumulaciones manuales posteriores. Los pagos específicos de vacaciones descuentan días al confirmarse; evita duplicarlos en incidencias. Revisa las prestaciones legales antes de pagar.',
    );
    if (d == null || !mounted) return;
    if ((d['starts_on'] as String).compareTo(val(e, 'hired_on')) < 0 ||
        (d['starts_on'] as String).compareTo(benefitCutoff(e)) > 0) {
      message('La fecha inicial debe estar dentro de la relación laboral.');
      return;
    }
    await run(() async {
      await supabase.from('hr_vacation_openings').upsert({
        ...d,
        'employee_id': e['id'],
        'company_id': e['company_id'],
        'user_id': uid,
      }, onConflict: 'employee_id');
    });
  }

  Future<void> benefitSimulation([HrRow? worker]) async {
    if (employees.isEmpty) {
      message('Registra un trabajador primero.');
      return;
    }
    final chosen = await form('Simular prestaciones', [
      HrField(
        'employee',
        'Trabajador',
        choicesFor(worker).keys.first,
        options: choicesFor(worker),
      ),
    ]);
    if (chosen == null || !mounted) return;
    final e = employees.firstWhere((r) => r['id'] == chosen['employee']);
    final d = await form(
      'Período y base de cálculo',
      [
        HrField('from', 'Desde', val(e, 'hired_on'), date: true),
        HrField('through', 'Hasta', benefitCutoff(e), date: true),
        HrField(
          'salary',
          'Salario base confirmado',
          val(e, 'monthly_salary'),
          numeric: true,
        ),
        HrField(
          'basis_currency',
          'Moneda de la base',
          val(e, 'currency'),
          options: const {'NIO': 'NIO', 'USD': 'USD'},
        ),
        const HrField(
          'cause',
          'Causal de salida / simulación',
          'none',
          options: {
            'none': 'Solo estimación de prestaciones',
            'resignation': 'Renuncia (contrato indefinido)',
            'agreement': 'Mutuo acuerdo (contrato indefinido)',
            'unjustified': 'Despido sin causa justificada (indefinido)',
            'other': 'Otra causal (requiere revisión legal)',
          },
        ),
      ],
      info:
          'Usa el período del aguinaldo o anualidad que deseas revisar. Confirma la base salarial aplicable (incluida remuneración variable cuando corresponda) y la moneda. La anualidad de la empresa no se suma ni se descuenta automáticamente de la indemnización legal.',
    );
    if (d == null || !mounted) return;
    final from = d['from'] as String, through = d['through'] as String;
    if (from.compareTo(val(e, 'hired_on')) < 0 ||
        through.compareTo(from) < 0 ||
        through.compareTo(benefitCutoff(e)) > 0 ||
        number(d['salary']) <= 0) {
      message('Período o salario inválido.');
      return;
    }
    final curr = d['basis_currency'] as String, base = number(d['salary']);
    final bonusMonths = hrAccrual(
      from: from,
      through: through,
      policies: policies,
      annualField: 'annual_bonus_months',
    );
    final annualMonths = hrAccrual(
      from: from,
      through: through,
      policies: policies,
      annualField: 'seniority_months_per_year',
    );
    final years =
        hrAccrual(
          from: val(e, 'hired_on'),
          through: through,
          policies: [
            {'effective_on': val(e, 'hired_on'), 'years': 1},
          ],
          annualField: 'years',
        ) ??
        0;
    double paid(String kind) => payments
        .where(
          (p) =>
              p['employee_id'] == e['id'] &&
              p['currency'] == curr &&
              p['status'] == 'paid',
        )
        .fold<double>(
          0,
          (sum, p) =>
              sum +
              hrBenefitPaymentAmount(p, kind, from, through, contained: true),
        );
    final overlaps = payments
        .where(
          (p) =>
              p['employee_id'] == e['id'] &&
              p['status'] == 'paid' &&
              ['annuality', 'aguinaldo', 'settlement'].contains(p['kind']) &&
              val(p, 'period_start').compareTo(through) <= 0 &&
              val(p, 'period_end').compareTo(from) >= 0 &&
              (p['kind'] == 'settlement' ||
                  p['currency'] != curr ||
                  val(p, 'period_start').compareTo(from) < 0 ||
                  val(p, 'period_end').compareTo(through) > 0),
        )
        .length;
    final linkedOverlaps = payments
        .where((p) => p['employee_id'] == e['id'] && p['status'] == 'paid')
        .expand(
          (p) => hrBenefitDetails(
            p,
          ).map((r) => ({...r, 'currency': p['currency']})),
        )
        .where(
          (r) =>
              val(r, 'period_start').compareTo(through) <= 0 &&
              val(r, 'period_end').compareTo(from) >= 0 &&
              (r['currency'] != curr ||
                  val(r, 'period_start').compareTo(from) < 0 ||
                  val(r, 'period_end').compareTo(through) > 0),
        )
        .length;
    final eligible =
        e['contract_type'] == 'indefinite' &&
        ['resignation', 'agreement', 'unjustified'].contains(d['cause']);
    final vac = effectiveVacationOpening(e) != null
        ? autoVacation(e)
        : vacationBalance(e);
    final policy = hrEffective(policies, benefitCutoff(e));
    await showDialog<void>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Estimación de prestaciones'),
        scrollable: true,
        content: SizedBox(
          width: 560,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              Text('${val(e, 'full_name')} · $from a $through'),
              const SizedBox(height: 10),
              if (bonusMonths == null || annualMonths == null)
                const Text(
                  'Faltan políticas que cubran todo el período. No se proyectan importes incompletos.',
                ),
              if (bonusMonths != null) ...[
                Text('Aguinaldo estimado: ${amount(base * bonusMonths, curr)}'),
                Text(
                  'Pagos íntegramente contenidos: ${amount(paid('aguinaldo'), curr)}',
                ),
                Text(
                  'Diferencia estimada: ${amount(base * bonusMonths - paid('aguinaldo'), curr)}',
                ),
              ],
              if (annualMonths != null) ...[
                const SizedBox(height: 8),
                Text(
                  'Anualidad empresarial estimada: ${amount(base * annualMonths, curr)}',
                ),
                Text(
                  'Pagos íntegramente contenidos: ${amount(paid('annuality'), curr)}',
                ),
                Text(
                  'Diferencia estimada: ${amount(base * annualMonths - paid('annuality'), curr)}',
                ),
              ],
              const SizedBox(height: 8),
              Text(
                vac == null
                    ? 'Saldo de vacaciones no calculable por falta de política.'
                    : 'Vacaciones al ${benefitCutoff(e)} (no necesariamente a la fecha simulada): ${vac.toStringAsFixed(2)} días',
              ),
              if (vac != null && policy != null)
                Text(
                  'Valor orientativo con la base elegida: ${amount(vac * base / number(policy['monthly_days']), curr)}',
                ),
              const SizedBox(height: 8),
              Text('Antigüedad aproximada: ${years.toStringAsFixed(3)} años'),
              if (eligible)
                Text(
                  'Referencia de indemnización art. 45: ${amount(hrIndemnityReference(base, years), curr)}',
                ),
              if (!eligible)
                const Text(
                  'Indemnización legal: requiere validar causal y contrato; no se estima automáticamente.',
                ),
              if (overlaps + linkedOverlaps > 0)
                Text(
                  'Revisa ${overlaps + linkedOverlaps} pago(s) solapado(s), en otra moneda o liquidaciones combinadas; no se descontaron automáticamente.',
                ),
              const SizedBox(height: 8),
              const Text(
                'La simulación no crea movimientos. No suma la anualidad empresarial a la indemnización legal ni resuelve compensaciones previas; revisa el expediente antes de confirmar la liquidación.',
              ),
            ],
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('Cerrar'),
          ),
        ],
      ),
    );
  }

  Future<List<HrRow>> loanAccounts(String currency) async => List<HrRow>.from(
    await supabase
        .from('accounts')
        .select('id,name,currency')
        .eq('user_id', uid)
        .eq('is_active', true)
        .eq('currency', currency)
        .order('name'),
  );

  Future<void> newLoan([HrRow? worker]) async {
    if (employees.isEmpty) {
      message('Registra un trabajador primero.');
      return;
    }
    final choose = await form('Nuevo préstamo o adelanto', [
      HrField(
        'employee',
        'Trabajador',
        choicesFor(worker).keys.first,
        options: choicesFor(worker),
      ),
      const HrField(
        'kind',
        'Tipo',
        'advance',
        options: {
          'advance': 'Adelanto salarial sin interés',
          'loan': 'Préstamo sin interés',
        },
      ),
    ]);
    if (choose == null || !mounted) return;
    final emp = employees.firstWhere((e) => e['id'] == choose['employee']);
    final curr = val(emp, 'currency');
    List<HrRow> accounts;
    try {
      accounts = await loanAccounts(curr);
    } catch (e) {
      if (mounted) message('$e');
      return;
    }
    if (!mounted) return;
    if (accounts.isEmpty) {
      message('No hay cuentas activas en $curr.');
      return;
    }
    final options = {for (final a in accounts) val(a, 'id'): val(a, 'name')};
    final d = await form(
      'Confirmar entrega de capital',
      [
        HrField('date', 'Fecha real de entrega', today, date: true),
        HrField(
          'account',
          'Cuenta de origen ($curr)',
          options.keys.first,
          options: options,
        ),
        const HrField('amount', 'Capital entregado', '', numeric: true),
        const HrField(
          'installment',
          'Cuota sugerida por nómina',
          '0',
          numeric: true,
        ),
        const HrField('notes', 'Detalle / autorización', '', required: false),
      ],
      info:
          'Solo confirma si el dinero ya fue entregado. Se registra una salida de capital, no un gasto de nómina. Los adelantos no devengan interés.',
    );
    if (d == null || !mounted) return;
    final operation = toolOperationId();
    await run(() async {
      await supabase.rpc(
        'hr_create_loan',
        params: {
          'p_employee': emp['id'],
          'p_kind': choose['kind'],
          'p_date': d['date'],
          'p_currency': curr,
          'p_amount': d['amount'],
          'p_installment': d['installment'],
          'p_account': d['account'],
          'p_notes': d['notes'],
          'p_request': operation,
        },
      );
    });
  }

  Future<void> receiveLoan(HrRow loan) async {
    final curr = val(loan, 'currency');
    final available = hrLoanAvailable(loan, loanReceipts, payments);
    List<HrRow> accounts;
    try {
      accounts = await loanAccounts(curr);
    } catch (e) {
      if (mounted) message('$e');
      return;
    }
    if (!mounted) return;
    if (accounts.isEmpty) {
      message('No hay cuentas activas en $curr.');
      return;
    }
    final options = {for (final a in accounts) val(a, 'id'): val(a, 'name')};
    final d = await form(
      'Recibir abono de capital',
      [
        HrField('date', 'Fecha real de abono', today, date: true),
        HrField(
          'account',
          'Cuenta receptora ($curr)',
          options.keys.first,
          options: options,
        ),
        HrField(
          'amount',
          'Capital recibido',
          available.toStringAsFixed(2),
          numeric: true,
        ),
      ],
      info:
          'Saldo sin reservas de nómina: ${amount(available, curr)}. El depósito de capital no se considera un ingreso. Para descuento de una nómina utiliza el campo de préstamo en el borrador de pago.',
    );
    if (d == null || !mounted) return;
    final operation = toolOperationId();
    await run(() async {
      await supabase.rpc(
        'hr_receive_loan',
        params: {
          'p_loan': loan['id'],
          'p_date': d['date'],
          'p_amount': d['amount'],
          'p_account': d['account'],
          'p_request': operation,
        },
      );
    });
  }

  Future<void> voidLoan(HrRow r, {bool receipt = false}) async {
    final d = await form(
      receipt ? 'Anular abono' : 'Anular préstamo',
      [const HrField('reason', 'Motivo', '')],
      info:
          'Solo anula si el movimiento fue erróneo o se revirtió efectivamente. El movimiento financiero vinculado se elimina; el registro y su motivo se conservan.',
    );
    if (d == null || !mounted) return;
    await run(() async {
      await supabase.rpc(
        'hr_void_loan',
        params: {
          'p_id': r['id'],
          'p_is_receipt': receipt,
          'p_reason': d['reason'],
        },
      );
    });
  }

  Future<void> exportHr({HrRow? receipt}) async {
    if (saving || loading) return;
    final selectedCompany = val(company, 'name');
    final owner = uid;
    final now = DateTime.now();
    final HrRow? selection = await form(
      receipt == null ? 'Exportar nómina' : 'Comprobante de pago',
      [
        if (receipt == null) ...[
          HrField(
            'from',
            'Período desde',
            hrDate(DateTime(now.year, now.month, 1)),
            date: true,
          ),
          HrField('through', 'Período hasta', today, date: true),
        ],
        const HrField(
          'format',
          'Formato',
          'pdf',
          options: {'pdf': 'PDF', 'xlsx': 'Excel'},
        ),
      ],
      info: receipt == null
          ? 'Filtra por fecha final del período. Contiene datos salariales: guarda el archivo en un lugar seguro.'
          : 'Comprobante interno del pago confirmado. Contiene datos salariales.',
    );
    if (selection == null || !mounted) return;
    final from = selection['from']?.toString(),
        through = selection['through']?.toString();
    if (receipt == null && from!.compareTo(through!) > 0) {
      message('Período inválido.');
      return;
    }
    final rows = receipt != null
        ? [receipt]
        : payments
              .where(
                (r) =>
                    val(r, 'period_end').compareTo(from!) >= 0 &&
                    val(r, 'period_end').compareTo(through!) <= 0,
              )
              .toList();
    final pdf = selection['format'] == 'pdf';
    setState(() => saving = true);
    try {
      final report = hrReport(
        company: selectedCompany,
        period: receipt == null
            ? '$from a $through'
            : '${receipt['period_start']} a ${receipt['period_end']}',
        rows: rows,
        employee: employeeName,
        receipt: receipt != null,
      );
      final bytes = await hrReportBytes(report, pdf);
      if (!mounted || supabase.auth.currentUser?.id != owner) return;
      final name = receipt == null
          ? 'rrhh_nomina_${from}_$through'
          : 'rrhh_comprobante_${val(receipt, 'id')}';
      final path = await hrSaveReport(bytes, name, pdf);
      if (mounted && path != null) message('Archivo preparado.');
    } catch (e) {
      if (mounted) message('No se pudo exportar: $e');
    } finally {
      if (mounted) setState(() => saving = false);
    }
  }

  List<Widget> loanContent([HrRow? worker]) => [
    action('Registrar préstamo o adelanto', () => newLoan(worker)),
    const Text(
      'El dinero entregado y devuelto se registra como capital. Las cuotas reservadas en borradores no generan depósitos.',
    ),
    if ((worker == null ? loans : hrWorkerRows(loans, worker['id'])).isEmpty)
      empty('No hay préstamos ni adelantos desembolsados.'),
    for (final l in worker == null ? loans : hrWorkerRows(loans, worker['id']))
      Card(
        child: Padding(
          padding: const EdgeInsets.all(14),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                '${employeeName(l['employee_id'])} · ${l['kind'] == 'advance' ? 'Adelanto' : 'Préstamo'}',
                style: Theme.of(context).textTheme.titleMedium,
              ),
              Text(
                '${val(l, 'loan_on')} · ${l['status'] == 'void' ? 'Anulado' : 'Activo'}',
              ),
              Text(
                'Capital: ${amount(l['principal'], val(l, 'currency'))} · Cuota sugerida: ${amount(l['suggested_installment'], val(l, 'currency'))}',
              ),
              if (l['status'] == 'active') ...[
                Text(
                  'Saldo real: ${amount(number(l['principal']) - hrLoanPaid(l, loanReceipts, payments), val(l, 'currency'))}',
                ),
                Text(
                  'Reservado en borradores: ${amount(hrLoanReserved(l, payments), val(l, 'currency'))}',
                ),
                Text(
                  'Disponible por cobrar: ${amount(hrLoanAvailable(l, loanReceipts, payments), val(l, 'currency'))}',
                ),
                Wrap(
                  spacing: 8,
                  children: [
                    if (hrLoanAvailable(l, loanReceipts, payments) > 0)
                      FilledButton(
                        onPressed: saving ? null : () => receiveLoan(l),
                        child: const Text('Abonar'),
                      ),
                    TextButton(
                      onPressed: saving ? null : () => voidLoan(l),
                      child: const Text('Anular entrega'),
                    ),
                  ],
                ),
              ],
              if (l['notes'] != null) Text(val(l, 'notes')),
              if (l['void_reason'] != null)
                Text('Motivo: ${val(l, 'void_reason')}'),
              for (final r in loanReceipts.where(
                (r) => r['loan_id'] == l['id'],
              ))
                ListTile(
                  contentPadding: EdgeInsets.zero,
                  title: Text(
                    'Abono · ${amount(r['amount'], val(l, 'currency'))}',
                  ),
                  subtitle: Text(
                    '${val(r, 'paid_on')}${r['status'] == 'void' ? ' · Anulado: ${val(r, 'void_reason')}' : ''}',
                  ),
                  trailing: r['status'] == 'active'
                      ? IconButton(
                          tooltip: 'Anular abono',
                          icon: const Icon(Icons.undo),
                          onPressed: saving
                              ? null
                              : () => voidLoan(r, receipt: true),
                        )
                      : null,
                ),
              for (final p in payments.where((p) => p['loan_id'] == l['id']))
                ListTile(
                  contentPadding: EdgeInsets.zero,
                  title: Text(
                    'Cuota nómina · ${amount(p['loan_deduction'], val(l, 'currency'))}',
                  ),
                  subtitle: Text(
                    '${val(p, 'period_end')} · ${states[p['status']]}',
                  ),
                ),
            ],
          ),
        ),
      ),
  ];

  List<Widget> benefitContent() => [
    action('Simular prestaciones y liquidación', benefitSimulation),
    const Text(
      'Vacaciones con saldo inicial y proyección proporcional por vigencia. Confirma pagos en Nómina y prestaciones y registra los días disfrutados. Los pagos de vacaciones confirman y descuentan automáticamente sus días.',
    ),
    if (employees.isEmpty) empty('Sin trabajadores.'),
    for (final e in employees)
      Card(
        child: Padding(
          padding: const EdgeInsets.all(12),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                val(e, 'full_name'),
                style: Theme.of(context).textTheme.titleMedium,
              ),
              if (effectiveVacationOpening(e) == null)
                Text(
                  'Saldo manual: ${vacationBalance(e).toStringAsFixed(2)} días',
                )
              else ...[
                Text(
                  'Proyección al ${benefitCutoff(e)}: ${autoVacation(e)?.toStringAsFixed(2) ?? 'Sin política histórica completa'} días',
                ),
                Text(
                  'Apertura: ${val(effectiveVacationOpening(e), 'starts_on')} · ${val(effectiveVacationOpening(e), 'opening_days')} días',
                ),
              ],
              OutlinedButton(
                onPressed: saving ? null : () => configureVacation(e),
                child: Text(
                  effectiveVacationOpening(e) == null
                      ? 'Configurar cálculo automático'
                      : 'Revisar saldo inicial',
                ),
              ),
            ],
          ),
        ),
      ),
  ];

  Future<void> bulkPay() async {
    final company = companyId;
    if (company == null) return;
    final now = DateTime.now();
    final selection = await form('Seleccionar borradores', [
      const HrField(
        'currency',
        'Moneda',
        'NIO',
        options: {'NIO': 'Córdobas', 'USD': 'Dólares'},
      ),
      HrField(
        'from',
        'Fin del período desde',
        hrDate(DateTime(now.year, now.month, 1)),
        date: true,
      ),
      HrField('through', 'Fin del período hasta', today, date: true),
    ]);
    if (selection == null || !mounted) return;
    final curr = selection['currency'] as String;
    final candidates = payments
        .where(
          (p) =>
              p['status'] == 'draft' &&
              p['currency'] == curr &&
              val(p, 'period_end').compareTo(selection['from'] as String) >=
                  0 &&
              val(p, 'period_end').compareTo(selection['through'] as String) <=
                  0,
        )
        .toList();
    if (candidates.isEmpty) {
      message('No hay borradores para este período y moneda.');
      return;
    }
    final selected = <String>{};
    final ids = await showDialog<List<String>>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, change) {
          final total = candidates
              .where((p) => selected.contains(val(p, 'id')))
              .fold<double>(0, (n, p) => n + number(p['net_amount']));
          return AlertDialog(
            title: const Text('Pagos efectuados a confirmar'),
            content: SizedBox(
              width: 620,
              height: 400,
              child: Column(
                children: [
                  Text(
                    '${selected.length} seleccionados · Total ${amount(total, curr)}',
                  ),
                  if (candidates.length <= 100)
                    TextButton(
                      onPressed: () => change(() {
                        if (selected.length == candidates.length) {
                          selected.clear();
                        } else {
                          selected.addAll(candidates.map((p) => val(p, 'id')));
                        }
                      }),
                      child: Text(
                        selected.length == candidates.length
                            ? 'Quitar todos'
                            : 'Seleccionar todos',
                      ),
                    ),
                  Expanded(
                    child: ListView(
                      children: [
                        for (final p in candidates)
                          CheckboxListTile(
                            value: selected.contains(val(p, 'id')),
                            title: Text(
                              '${employeeName(p['employee_id'])} · ${paymentKinds[p['kind']]}',
                            ),
                            subtitle: Text(
                              '${val(p, 'period_end')} · ${amount(p['net_amount'], curr)}${hrBenefitDetails(p).isNotEmpty ? ' · Incluye cuotas de prestaciones; revisar retenciones' : ''}',
                            ),
                            onChanged: (v) => change(() {
                              if (v == true && selected.length < 100) {
                                selected.add(val(p, 'id'));
                              }
                              if (v == false) {
                                selected.remove(val(p, 'id'));
                              }
                            }),
                          ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(ctx),
                child: const Text('Cancelar'),
              ),
              FilledButton(
                onPressed: selected.isEmpty
                    ? null
                    : () => Navigator.pop(ctx, selected.toList()),
                child: const Text('Continuar'),
              ),
            ],
          );
        },
      ),
    );
    if (ids == null || ids.isEmpty || !mounted) return;
    List<HrRow> accounts, categories;
    try {
      accounts = await loanAccounts(curr);
      categories = List<HrRow>.from(
        await supabase
            .from('categories')
            .select('id,name')
            .eq('user_id', uid)
            .eq('is_active', true)
            .eq('category_type', 'expense')
            .order('name'),
      );
    } catch (e) {
      if (mounted) message('$e');
      return;
    }
    if (!mounted) return;
    if (accounts.isEmpty) {
      message('No hay cuentas activas en $curr.');
      return;
    }
    final options = {for (final a in accounts) val(a, 'id'): val(a, 'name')};
    final total = candidates
        .where((p) => ids.contains(val(p, 'id')))
        .fold<double>(0, (n, p) => n + number(p['net_amount']));
    final d = await form(
      'Confirmar lote de desembolsos',
      [
        HrField(
          'account',
          'Cuenta de pago',
          options.keys.first,
          options: options,
        ),
        HrField(
          'category',
          'Categoría de gasto',
          'none',
          options: {
            'none': 'Sin categoría',
            for (final c in categories) val(c, 'id'): val(c, 'name'),
          },
        ),
        HrField('paid_on', 'Fecha real del pago', today, date: true),
      ],
      info:
          'Se registrarán ${ids.length} gastos separados por un total de ${amount(total, curr)}. Confirma únicamente si todos estos pagos ya se hicieron. Si alguno falla, se revierte todo el lote.',
    );
    if (d == null || !mounted) return;
    await run(() async {
      await supabase.rpc(
        'hr_confirm_bulk',
        params: {
          'p_company': company,
          'p_ids': ids,
          'p_account': d['account'],
          'p_paid_on': d['paid_on'],
          'p_category': d['category'] == 'none' ? null : d['category'],
        },
      );
    });
  }

  Future<void> closePeriod() async {
    if (companyId == null) return;
    final company = companyId;
    final now = DateTime.now();
    final d = await form(
      'Cerrar período de nómina',
      [
        HrField(
          'start',
          'Desde',
          hrDate(DateTime(now.year, now.month, 1)),
          date: true,
        ),
        HrField('end', 'Hasta', today, date: true),
        const HrField('reason', 'Motivo / revisión', ''),
      ],
      info:
          'Bloquea nuevas nóminas o anulaciones que coincidan con el período. Debe contener pagos confirmados y no borradores ni nóminas que crucen límites. No cierra aguinaldos ni otras prestaciones.',
    );
    if (d == null || !mounted) return;
    await run(() async {
      await supabase.rpc(
        'hr_close_period',
        params: {
          'p_company': company,
          'p_start': d['start'],
          'p_end': d['end'],
          'p_reason': d['reason'],
        },
      );
    });
  }

  Future<void> reopenPeriod(HrRow r) async {
    final d = await form(
      'Reabrir período',
      [const HrField('reason', 'Motivo de reapertura', '')],
      info:
          'Permite corregir nóminas del período. Se conserva el historial de la reapertura.',
    );
    if (d == null || !mounted) return;
    await run(() async {
      await supabase.rpc(
        'hr_reopen_period',
        params: {'p_id': r['id'], 'p_reason': d['reason']},
      );
    });
  }

  List<Widget> closureContent() => [
    action('Cerrar período', closePeriod),
    const Text(
      'Cierres por empresa y fechas. Los cierres reabiertos se conservan para auditoría.',
    ),
    if (closures.isEmpty) empty('Sin cierres de nómina.'),
    for (final r in closures)
      Card(
        child: Padding(
          padding: const EdgeInsets.all(12),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                '${val(r, 'period_start')} — ${val(r, 'period_end')} · ${r['reopened_at'] == null ? 'Cerrado' : 'Reabierto'}',
                style: Theme.of(context).textTheme.titleMedium,
              ),
              Text('Motivo: ${val(r, 'reason')} · ${val(r, 'closed_at')}'),
              if (r['reopened_at'] != null)
                Text(
                  'Reapertura: ${val(r, 'reopen_reason')} · ${val(r, 'reopened_at')}',
                ),
              if (r['reopened_at'] == null)
                OutlinedButton(
                  onPressed: saving ? null : () => reopenPeriod(r),
                  child: const Text('Reabrir con motivo'),
                ),
            ],
          ),
        ),
      ),
  ];

  double paidVacationDays(HrRow e, {String? start}) => payments
      .where(
        (p) =>
            p['employee_id'] == e['id'] &&
            p['status'] == 'paid' &&
            p['kind'] == 'vacation' &&
            p['paid_on'] != null &&
            val(p, 'paid_on').compareTo(today) <= 0 &&
            (start == null || val(p, 'paid_on').compareTo(start) >= 0),
      )
      .fold<double>(0, (sum, p) => sum + number(p['vacation_days_paid']));

  Widget action(String label, VoidCallback f) => FilledButton.icon(
    onPressed: saving || loading ? null : f,
    icon: const Icon(Icons.add),
    label: Text(label),
  );
  Widget tile(
    String title,
    String subtitle, {
    Widget? trailing,
    VoidCallback? onTap,
  }) => Card(
    child: ListTile(
      title: Text(title),
      subtitle: Text(subtitle),
      trailing: trailing,
      onTap: saving ? null : onTap,
    ),
  );
  Widget empty(String text) =>
      Padding(padding: const EdgeInsets.all(16), child: Text(text));
  double vacationBalance(HrRow e) =>
      events
          .where(
            (r) =>
                r['employee_id'] == e['id'] &&
                val(r, 'event_on').compareTo(today) <= 0,
          )
          .fold<double>(
            0,
            (sum, r) =>
                sum +
                switch (r['kind']) {
                  'vacation_accrual' ||
                  'vacation_adjustment' => number(r['quantity']),
                  'vacation_taken' =>
                    hrVacationTakenDays(r, company: company) * -1,
                  'vacation_paid' => -number(r['quantity']),
                  _ => 0.0,
                },
          ) -
      paidVacationDays(e);

  List<Widget> summary() => [
    AdaptiveColumns(
      minColumnWidth: 220,
      maxColumns: 3,
      children: [
        tile(
          'Trabajadores activos',
          '${employees.where((r) => r['ended_on'] == null || val(r, 'ended_on').compareTo(today) > 0).length}',
        ),
        tile(
          'Pagos pendientes',
          '${payments.where((r) => r['status'] == 'draft').length} borradores',
        ),
        tile('Políticas guardadas', '${policies.length} versiones'),
      ],
    ),
    for (final currency in ['NIO', 'USD']) ...[
      tile(
        'Salarios mensuales · $currency',
        amount(
          employees
              .where(
                (r) =>
                    r['currency'] == currency &&
                    (r['ended_on'] == null ||
                        val(r, 'ended_on').compareTo(today) > 0),
              )
              .fold<double>(0, (s, r) => s + number(r['monthly_salary'])),
          currency,
        ),
      ),
      tile(
        'Neto pendiente · $currency',
        amount(
          payments
              .where((r) => r['currency'] == currency && r['status'] == 'draft')
              .fold<double>(0, (s, r) => s + number(r['net_amount'])),
          currency,
        ),
      ),
      tile(
        'Pagos registrados · $currency',
        amount(
          payments
              .where((r) => r['currency'] == currency && r['status'] == 'paid')
              .fold<double>(0, (s, r) => s + number(r['net_amount'])),
          currency,
        ),
      ),
      tile(
        'INSS patronal estimado · $currency',
        amount(
          payments
              .where((r) => r['currency'] == currency && r['status'] != 'void')
              .fold<double>(0, (s, r) => s + number(r['inss_employer'])),
          currency,
        ),
      ),
    ],
    const Text('Saldos de vacaciones registrados'),
    if (employees.isEmpty) empty('Aún no hay trabajadores.'),
    for (final e in employees)
      tile(
        val(e, 'full_name'),
        effectiveVacationOpening(e) == null
            ? '${vacationBalance(e).toStringAsFixed(2)} días registrados.'
            : 'Proyección: ${autoVacation(e)?.toStringAsFixed(2) ?? 'Sin política histórica'} días',
      ),
  ];

  Future<void> planWorkerVacation(HrRow worker) async {
    final rawWeekdays =
        worker['automation_weekdays'] ?? automationSettings?['weekdays'];
    final working = rawWeekdays is List
        ? rawWeekdays.map((v) => int.tryParse('$v')).whereType<int>().toSet()
        : <int>{};
    final d = await form(
      'Programar vacaciones',
      [
        HrField('from', 'Desde', hrDate(workerDay), date: true),
        HrField('through', 'Hasta', hrDate(workerDay), date: true),
        const HrField(
          'quantity',
          'Días por fecha',
          '1',
          options: {'1': 'Día completo', '0.5': 'Medio día'},
        ),
        HrField(
          'saturday',
          'Incluir sábados laborables',
          working.contains(6).toString(),
          options: {'false': 'No', 'true': 'Sí'},
          boolean: true,
        ),
        HrField(
          'sunday',
          'Incluir domingos laborables',
          working.contains(7).toString(),
          options: {'false': 'No', 'true': 'Sí'},
          boolean: true,
        ),
        const HrField('notes', 'Motivo', '', required: false),
      ],
      info:
          'Selecciona los días según la jornada real. Se excluyen feriados nacionales de referencia y asuetos remunerados registrados aplicables. No se descontarán hasta confirmar el disfrute.',
    );
    if (d == null || !mounted) return;
    final a = hrUtc(val(d, 'from')), b = hrUtc(val(d, 'through'));
    if (b.isBefore(a) ||
        b.difference(a).inDays > 365 ||
        val(d, 'from').compareTo(val(worker, 'hired_on')) < 0 ||
        (worker['ended_on'] != null &&
            val(d, 'through').compareTo(val(worker, 'ended_on')) > 0)) {
      message(
        'Rango inválido (máximo 366 días, dentro de la relación laboral).',
      );
      return;
    }
    final paid = holidays
        .where(
          (h) =>
              h['pay_rule'] == 'paid' &&
              (hrBranchKey(h['scope_branch']).isEmpty ||
                  hrBranchKey(h['scope_branch']) ==
                      hrBranchKey(worker['branch'])),
        )
        .map((h) => h['holiday_on'])
        .toSet();
    for (int y = a.year; y <= b.year; y++)
      if (y >= 2022 && y <= 2100)
        paid.addAll(
          hrCompanyLegalHolidays(y, company).map((h) => h['holiday_on']),
        );
    final dates = hrVacationDates(
      a,
      b,
      includeSaturday: d['saturday'] == true,
      includeSunday: d['sunday'] == true,
      excluded: paid.cast<String>(),
    );
    if (dates.isEmpty) {
      message('No hay días aplicables en el rango.');
      return;
    }
    final agreed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Confirmar programación'),
        content: Text(
          '${dates.length} fecha(s) laborables · ${dates.length * number(d['quantity'])} días. Los días ya registrados se omiten. No se modifica el saldo hasta confirmar cada descanso.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Cancelar'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Programar'),
          ),
        ],
      ),
    );
    if (agreed != true || !mounted) return;
    int? count;
    await run(() async {
      count =
          (await supabase.rpc(
                'hr_plan_employee_vacation',
                params: {
                  'p_employee': worker['id'],
                  'p_dates': dates,
                  'p_days': number(d['quantity']),
                  'p_notes': d['notes'],
                },
              ))
              as int;
    });
    if (mounted && count != null)
      message(
        '$count fecha(s) programadas; ${dates.length - count!} omitidas.',
      );
  }

  Future<void> confirmPlannedVacation(HrRow r, HrRow worker) async {
    if (val(r, 'event_on').compareTo(today) > 0) {
      message('El descanso aún no ha ocurrido.');
      return;
    }
    final date = DateTime.parse(val(r, 'event_on'));
    if (date.year >= 2022 &&
        date.year <= 2100 &&
        hrCompanyLegalHolidays(
          date.year,
          company,
        ).any((h) => h['holiday_on'] == r['event_on'])) {
      message(
        'La fecha corresponde a un feriado remunerado; cancela el descanso programado.',
      );
      return;
    }
    final yes = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Confirmar vacaciones disfrutadas'),
        content: Text(
          '${val(worker, 'full_name')} · ${val(r, 'event_on')} · ${val(r, 'quantity')} día(s). Se descontará del saldo.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Cancelar'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Confirmar'),
          ),
        ],
      ),
    );
    if (yes != true || !mounted) return;
    await run(
      () => saveRecord('hr_events', {'kind': 'vacation_taken'}, original: r),
    );
  }

  Future<void> cancelPlannedVacation(HrRow r) async {
    final yes = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Cancelar programación'),
        content: Text(
          'Cancelar el descanso de ${val(r, 'event_on')}. No se modificará el saldo.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Volver'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Cancelar programación'),
          ),
        ],
      ),
    );
    if (yes != true || !mounted) return;
    await run(
      () =>
          saveRecord('hr_events', {'kind': 'vacation_cancelled'}, original: r),
    );
  }

  Future<void> attendanceClock({
    HrRow? worker,
    HrRow? original,
    String? date,
  }) async {
    final company = companyId;
    if (company == null || employees.isEmpty) {
      message('Registra un trabajador primero.');
      return;
    }
    String clock(String key, String fallback) {
      final raw = val(original, key, fallback);
      return raw.length >= 5 ? raw.substring(0, 5) : raw;
    }

    final d = await form(
      worker == null
          ? 'Asistencia masiva'
          : 'Registrar asistencia · ${val(worker, 'full_name')}',
      [
        HrField(
          'event_on',
          'Fecha',
          val(original, 'event_on', date ?? today),
          date: true,
        ),
        HrField('clock_in', 'Entrada real (HH:mm)', clock('clock_in', '08:00')),
        HrField(
          'clock_out',
          'Salida real (HH:mm)',
          clock('clock_out', '17:00'),
        ),
        HrField(
          'scheduled_in',
          'Entrada programada (opcional, HH:mm)',
          clock('scheduled_in', ''),
          required: false,
        ),
        HrField(
          'break_minutes',
          'Pausa no trabajada (minutos)',
          val(original, 'break_minutes', '60'),
          numeric: true,
          decimals: 0,
        ),
        HrField(
          'overnight',
          'Salida al día siguiente',
          val(original, 'overnight', 'false'),
          options: const {'false': 'No', 'true': 'Sí'},
          boolean: true,
        ),
        HrField(
          'notes',
          'Observación',
          val(original, 'notes'),
          required: false,
        ),
      ],
      info:
          'Registra horas reales, sin descontar automáticamente del salario. Las horas extras se registran aparte. Una asistencia con horario por trabajador y fecha; la masiva omite quienes ya tienen asistencia.',
    );
    if (d == null || !mounted) return;
    final pause = number(d['break_minutes']).toInt();
    d['break_minutes'] = pause;
    final hours = hrWorkedHours(
      val(d, 'clock_in'),
      val(d, 'clock_out'),
      pause,
      overnight: d['overnight'] == true,
    );
    if (hours == null ||
        d['scheduled_in'] != null &&
            hrClockMinutes(val(d, 'scheduled_in')) == null ||
        val(d, 'event_on').compareTo(today) > 0) {
      message('Verifica las horas, la pausa y la fecha real.');
      return;
    }
    final eventDate = val(d, 'event_on');
    bool employed(HrRow e) =>
        val(e, 'hired_on').compareTo(eventDate) <= 0 &&
        (e['ended_on'] == null || val(e, 'ended_on').compareTo(eventDate) >= 0);
    if (worker != null) {
      if (!employed(worker)) {
        message('La fecha está fuera de la relación laboral.');
        return;
      }
      await run(
        () => saveRecord('hr_events', {
          ...d,
          'kind': 'attendance',
          'quantity': hours,
          'employee_id': worker['id'],
          'company_id': company,
        }, original: original),
      );
      return;
    }
    final eligible = employees.where(employed).toList();
    final already = events
        .where((r) => r['kind'] == 'attendance' && r['event_on'] == eventDate)
        .map((r) => r['employee_id'])
        .toSet();
    final picked = <String>{};
    final chosen = await showDialog<List<String>>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, change) => AlertDialog(
          title: Text('Seleccionar trabajadores · $eventDate'),
          content: SizedBox(
            width: 520,
            height: 400,
            child: Column(
              children: [
                Wrap(
                  spacing: 8,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  children: [
                    Text('${picked.length} seleccionados · $hours h'),
                    TextButton(
                      onPressed: () => change(
                        () => picked.addAll(
                          eligible
                              .where((e) => !already.contains(e['id']))
                              .map((e) => val(e, 'id')),
                        ),
                      ),
                      child: const Text('Todos'),
                    ),
                    TextButton(
                      onPressed: () => change(picked.clear),
                      child: const Text('Ninguno'),
                    ),
                  ],
                ),
                Expanded(
                  child: ListView(
                    children: [
                      for (final e in eligible)
                        CheckboxListTile(
                          value: picked.contains(e['id']),
                          title: Text(val(e, 'full_name')),
                          subtitle: Text(
                            already.contains(e['id'])
                                ? 'Ya tiene asistencia'
                                : val(e, 'branch'),
                          ),
                          onChanged: already.contains(e['id'])
                              ? null
                              : (v) => change(() {
                                  if (v == true) {
                                    picked.add(val(e, 'id'));
                                  } else {
                                    picked.remove(e['id']);
                                  }
                                }),
                        ),
                      if (eligible.isEmpty)
                        const Text(
                          'No existen trabajadores activos en esa fecha.',
                        ),
                    ],
                  ),
                ),
              ],
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx),
              child: const Text('Cancelar'),
            ),
            FilledButton(
              onPressed: picked.isEmpty
                  ? null
                  : () => Navigator.pop(ctx, picked.toList()),
              child: const Text('Registrar'),
            ),
          ],
        ),
      ),
    );
    if (chosen == null || chosen.isEmpty || !mounted) return;
    int? registered;
    await run(() async {
      registered =
          (await supabase.rpc(
                'hr_batch_attendance',
                params: {
                  'p_company': company,
                  'p_employees': chosen,
                  'p_date': eventDate,
                  'p_in': d['clock_in'],
                  'p_out': d['clock_out'],
                  'p_break': pause,
                  'p_overnight': d['overnight'],
                  'p_schedule': d['scheduled_in'],
                  'p_notes': d['notes'],
                },
              ))
              as int;
    });
    if (mounted && registered != null)
      message(
        '$registered asistencias registradas; ${chosen.length - registered!} omitidas por existir.',
      );
  }

  Future<void> uploadWorkerDocument(HrRow worker) async {
    try {
      await pickAndUploadWorkerDocument(worker);
    } catch (e) {
      if (mounted) message('No se pudo seleccionar el documento: $e');
    }
  }

  Future<void> pickAndUploadWorkerDocument(HrRow worker) async {
    final owner = uid, cid = val(worker, 'company_id'), eid = val(worker, 'id');
    final file = await pickReceiptFile();
    if (file == null || !mounted) return;
    final ext = file.name.split('.').last.toLowerCase();
    const types = {
      'pdf': 'application/pdf',
      'jpg': 'image/jpeg',
      'jpeg': 'image/jpeg',
      'png': 'image/png',
    };
    if (!types.containsKey(ext) || await file.length() > 10485760 || !mounted) {
      if (mounted) message('Selecciona un PDF, JPG o PNG de hasta 10 MB.');
      return;
    }
    final bytes = await file.readAsBytes();
    if (bytes.isEmpty || bytes.length > 10485760 || !mounted) {
      if (mounted) message('Archivo vacío o demasiado grande.');
      return;
    }
    final signature = ext == 'pdf'
        ? bytes.length >= 5 && String.fromCharCodes(bytes.take(5)) == '%PDF-'
        : ext == 'png'
        ? bytes.length >= 8 &&
              bytes[0] == 137 &&
              bytes[1] == 80 &&
              bytes[2] == 78 &&
              bytes[3] == 71
        : bytes.length >= 2 && bytes[0] == 255 && bytes[1] == 216;
    if (!signature) {
      message('El contenido no corresponde al formato seleccionado.');
      return;
    }
    final d = await form(
      'Documento privado',
      [
        HrField('title', 'Nombre del documento', file.name),
        const HrField('kind', 'Tipo', 'contract', options: documentKinds),
        HrField('document_on', 'Fecha del documento', today, date: true),
        const HrField('notes', 'Observaciones', '', required: false),
      ],
      info:
          'El archivo se almacena en un espacio privado del propietario de la empresa.',
    );
    if (d == null || !mounted || uid != owner) return;
    final path = '$owner/$eid/${toolOperationId()}.$ext';
    final bucket = supabase.storage.from('hr-employee-documents');
    await run(() async {
      await bucket.uploadBinary(
        path,
        bytes,
        fileOptions: FileOptions(contentType: types[ext], upsert: false),
      );
      try {
        if (supabase.auth.currentUser?.id != owner)
          throw StateError('Sesión cambiada');
        await supabase.from('hr_employee_documents').insert({
          ...d,
          'user_id': owner,
          'company_id': cid,
          'employee_id': eid,
          'object_path': path,
          'file_name': file.name,
          'mime_type': types[ext],
          'size_bytes': bytes.length,
        });
      } catch (e) {
        if (supabase.auth.currentUser?.id == owner) {
          try {
            await bucket.remove([path]);
          } catch (_) {}
        }
        rethrow;
      }
    });
  }

  Future<void> downloadWorkerDocument(HrRow doc) async {
    if (saving || loading) return;
    final owner = uid;
    setState(() => saving = true);
    try {
      final bytes = await supabase.storage
          .from('hr-employee-documents')
          .download(val(doc, 'object_path'));
      if (!mounted || supabase.auth.currentUser?.id != owner) return;
      final filename = val(
        doc,
        'file_name',
      ).replaceAll(RegExp(r'[^a-zA-Z0-9._ -]'), '_');
      final ext = filename.split('.').last;
      final name = filename.endsWith('.$ext')
          ? filename.substring(0, filename.length - ext.length - 1)
          : filename;
      await FileSaver.instance.saveFile(
        name: name,
        bytes: bytes,
        fileExtension: ext,
        mimeType: MimeType.custom,
        customMimeType: val(doc, 'mime_type'),
      );
      if (mounted) message('Documento preparado.');
    } catch (e) {
      if (mounted) message('No se pudo descargar: $e');
    } finally {
      if (mounted) setState(() => saving = false);
    }
  }

  Future<void> deleteWorkerDocument(HrRow doc) async {
    final accepted = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Eliminar documento'),
        content: Text('Se eliminará permanentemente ${val(doc, 'title')}.'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Cancelar'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Eliminar'),
          ),
        ],
      ),
    );
    if (accepted != true || !mounted) return;
    final owner = uid;
    await run(() async {
      await supabase.storage.from('hr-employee-documents').remove([
        val(doc, 'object_path'),
      ]);
      if (supabase.auth.currentUser?.id != owner)
        throw StateError('Sesión cambiada');
      await supabase
          .from('hr_employee_documents')
          .delete()
          .eq('id', val(doc, 'id'))
          .eq('user_id', owner);
    });
  }

  double? workerVacation(HrRow worker) =>
      effectiveVacationOpening(worker) == null
      ? vacationBalance(worker)
      : autoVacation(worker);
  String vacationText(HrRow worker) =>
      workerVacation(worker)?.toStringAsFixed(2) ?? 'No calculable';
  String clockLabel(HrRow r, String key) {
    final v = val(r, key);
    return v.length >= 5 ? v.substring(0, 5) : v;
  }

  Widget workerMonthBar() => Card(
    child: Row(
      children: [
        IconButton(
          tooltip: 'Mes anterior',
          onPressed: () => setState(() {
            workerMonth = DateTime(workerMonth.year, workerMonth.month - 1);
            workerDay = workerMonth;
          }),
          icon: const Icon(Icons.chevron_left),
        ),
        Expanded(
          child: TextButton(
            onPressed: () async {
              final date = await showDatePicker(
                context: context,
                initialDate: workerDay,
                firstDate: DateTime(1900),
                lastDate: DateTime(2100, 12, 31),
              );
              if (date != null && mounted)
                setState(() {
                  workerMonth = DateTime(date.year, date.month);
                  workerDay = date;
                });
            },
            child: Text(
              '${HrCalendar.months[workerMonth.month - 1]} ${workerMonth.year}',
            ),
          ),
        ),
        IconButton(
          tooltip: 'Mes siguiente',
          onPressed: () => setState(() {
            workerMonth = DateTime(workerMonth.year, workerMonth.month + 1);
            workerDay = workerMonth;
          }),
          icon: const Icon(Icons.chevron_right),
        ),
        TextButton(
          onPressed: () => setState(() {
            workerDay = DateTime.now();
            workerMonth = DateTime(workerDay.year, workerDay.month);
          }),
          style: TextButton.styleFrom(
            padding: const EdgeInsets.symmetric(horizontal: 8),
            minimumSize: const Size(40, 48),
          ),
          child: const Text('Hoy'),
        ),
      ],
    ),
  );

  Widget workerEventTile(HrRow r, HrRow worker) => tile(
    (eventKinds[r['kind']] ?? val(r, 'kind')) +
        (r['automation_origin'] != null ? ' · Automático/revisado' : ''),
    '${val(r, 'event_on')} · ${val(r, 'quantity')}${r['clock_in'] != null ? ' h · ${clockLabel(r, 'clock_in')}–${clockLabel(r, 'clock_out')} · Pausa ${val(r, 'break_minutes')} min · Tardanza ${val(r, 'late_minutes')} min' : ''}${eventHolidayLabel(r)}\n${val(r, 'notes')}',
    trailing: const Icon(Icons.edit_outlined),
    onTap: () => event(r, worker),
  );

  Future<void> exportWorkerStatement(HrRow worker) async {
    final owner = uid;
    final defaultFrom = hrRestControlStart(
      val(worker, 'hired_on'),
      val(automationSettings, 'starts_on'),
    );
    final defaultEnd = benefitCutoff(worker);
    const yesNo = {'true': 'Sí', 'false': 'No'};
    final d = await form(
      'Estado laboral para entregar',
      [
        HrField(
          'from',
          'Fecha inicial',
          defaultFrom.compareTo(defaultEnd) <= 0 ? defaultFrom : defaultEnd,
          date: true,
        ),
        HrField('through', 'Fecha final (corte)', defaultEnd, date: true),
        const HrField(
          'format',
          'Formato',
          'pdf',
          options: {'pdf': 'PDF para imprimir', 'xlsx': 'Excel'},
        ),
        const HrField(
          'payments',
          'Pagos y deducciones',
          'true',
          options: yesNo,
          boolean: true,
        ),
        const HrField(
          'vacation',
          'Vacaciones acumuladas, disfrutadas y saldo',
          'true',
          options: yesNo,
          boolean: true,
        ),
        const HrField(
          'attendance',
          'Asistencia, feriados y descansos',
          'true',
          options: yesNo,
          boolean: true,
        ),
        const HrField(
          'benefits',
          'Anualidad y aguinaldo',
          'true',
          options: yesNo,
          boolean: true,
        ),
        const HrField(
          'loans',
          'Préstamos y anticipos',
          'true',
          options: yesNo,
          boolean: true,
        ),
        const HrField(
          'salary',
          'Historial de salarios',
          'true',
          options: yesNo,
          boolean: true,
        ),
        const HrField(
          'details',
          'Incluir detalle por fechas',
          'true',
          options: yesNo,
          boolean: true,
        ),
        const HrField(
          'drafts',
          'Incluir borradores (no pagados)',
          'false',
          options: yesNo,
          boolean: true,
        ),
        const HrField(
          'signature',
          'Espacio de firma de recibido',
          'true',
          options: yesNo,
          boolean: true,
        ),
      ],
      info:
          'Reporte informativo para entregar al trabajador, sin documentos privados, identificaciones ni datos de cuentas. Los saldos se reconstruyen al corte y los desembolsos se toman por fecha de pago. No certifica obligaciones legales.',
    );
    if (d == null || !mounted || supabase.auth.currentUser?.id != owner) return;
    final from = val(d, 'from'), through = val(d, 'through');
    if (from.compareTo(through) > 0 || through.compareTo(today) > 0) {
      message(
        'Selecciona un período válido con fecha final de hoy o anterior.',
      );
      return;
    }
    setState(() => saving = true);
    try {
      final report = hrWorkerStatement(
        worker: worker,
        company: company,
        opening: effectiveVacationOpening(worker),
        automation: automationSettings,
        from: from,
        through: through,
        today: today,
        events: events,
        payments: payments,
        policies: policies,
        salaries: salaries,
        plans: benefitPlans,
        holidays: holidays,
        loans: loans,
        receipts: loanReceipts,
        includePayments: d['payments'] == true,
        includeVacation: d['vacation'] == true,
        includeAttendance: d['attendance'] == true,
        includeBenefits: d['benefits'] == true,
        includeLoans: d['loans'] == true,
        includeSalary: d['salary'] == true,
        includeDetail: d['details'] == true,
        includeDrafts: d['drafts'] == true,
        includeSignature: d['signature'] == true,
      );
      final pdf = d['format'] == 'pdf';
      final bytes = await hrReportBytes(report, pdf);
      if (!mounted || supabase.auth.currentUser?.id != owner) return;
      final name = val(
        worker,
        'full_name',
      ).replaceAll(RegExp(r'[^a-zA-Z0-9_-]'), '_');
      await hrSaveReport(bytes, 'estado_laboral_${name}_${from}_$through', pdf);
      if (mounted) message('Reporte del trabajador preparado.');
    } catch (e) {
      if (mounted) message('No se pudo generar el reporte: $e');
    } finally {
      if (mounted) setState(() => saving = false);
    }
  }

  Future<void> exportWorker(HrRow worker) async {
    final d = await form(
      'Exportar expediente individual',
      [
        HrField('from', 'Desde', val(worker, 'hired_on'), date: true),
        HrField('through', 'Hasta', today, date: true),
        const HrField(
          'format',
          'Formato',
          'pdf',
          options: {'pdf': 'PDF', 'xlsx': 'Excel'},
        ),
      ],
      info:
          'Incluye información privada del trabajador; el saldo de vacaciones es al día de consulta.',
    );
    if (d == null || !mounted) return;
    final from = val(d, 'from'), through = val(d, 'through'), owner = uid;
    if (from.compareTo(through) > 0) {
      message('Período inválido.');
      return;
    }
    bool inside(dynamic date) =>
        date != null &&
        date.toString().compareTo(from) >= 0 &&
        date.toString().compareTo(through) <= 0;
    final id = worker['id'], name = val(worker, 'full_name');
    final ev = hrWorkerRows(
      events,
      id,
    ).where((r) => inside(r['event_on'])).toList();
    final ps = hrWorkerRows(
      payments,
      id,
    ).where((r) => inside(r['period_end'])).toList();
    final base = hrReport(
      company: val(company, 'name'),
      period: '$from a $through',
      rows: ps,
      employee: (_) => name,
    );
    final report = ExportReport(
      title: 'Expediente individual de trabajador',
      period: base.period,
      generatedAt: DateTime.now(),
      scopeLabel: '${val(company, 'name')} · $name',
      tables: [
        ReportTable(
          'Datos y saldo actual',
          ['Concepto', 'Detalle'],
          [
            ['Trabajador', name],
            ['Cargo', worker['job_title']],
            ['Sucursal', worker['branch']],
            ['Ingreso', worker['hired_on']],
            ['Salida', worker['ended_on']],
            [
              'Salario mensual vigente',
              amount(worker['monthly_salary'], val(worker, 'currency')),
            ],
            ['Saldo de vacaciones al $today', vacationText(worker)],
            [
              'Método',
              effectiveVacationOpening(worker) == null
                  ? 'Manual'
                  : 'Devengo estimado',
            ],
          ],
        ),
        ReportTable(
          'Asistencia e incidencias',
          [
            'Fecha',
            'Concepto',
            'Cantidad',
            'Entrada',
            'Salida',
            'Pausa min',
            'Tardanza min',
            'Detalle',
          ],
          [
            for (final r in ev)
              [
                r['event_on'],
                eventKinds[r['kind']] ?? r['kind'],
                r['quantity'],
                clockLabel(r, 'clock_in'),
                clockLabel(r, 'clock_out'),
                r['break_minutes'],
                r['late_minutes'],
                r['notes'],
              ],
          ],
        ),
        ...base.tables,
        ReportTable(
          'Historial salarial',
          ['Vigencia', 'Salario', 'Moneda', 'Motivo'],
          [
            for (final r in salaryRows(
              worker,
            ).where((r) => inside(r['effective_on'])))
              [
                r['effective_on'],
                r['monthly_salary'],
                r['currency'],
                r['reason'],
              ],
          ],
        ),
        ReportTable(
          'Préstamos (saldo actual)',
          ['Entrega', 'Tipo', 'Moneda', 'Capital', 'Saldo real', 'Estado'],
          [
            for (final r in hrWorkerRows(
              loans,
              id,
            ).where((r) => inside(r['loan_on'])))
              [
                r['loan_on'],
                r['kind'],
                r['currency'],
                r['principal'],
                number(r['principal']) - hrLoanPaid(r, loanReceipts, payments),
                r['status'],
              ],
          ],
        ),
        ReportTable(
          'Documentos (solo referencias)',
          ['Fecha', 'Tipo', 'Nombre'],
          [
            for (final r in hrWorkerRows(
              workerDocuments,
              id,
            ).where((r) => inside(r['document_on'])))
              [r['document_on'], documentKinds[r['kind']], r['title']],
          ],
        ),
      ],
      totals: base.totals,
      notes: [
        ...base.notes,
        'Los saldos de vacaciones y préstamos son al momento de la consulta. No contiene archivos adjuntos.',
      ],
    );
    setState(() => saving = true);
    try {
      final pdf = d['format'] == 'pdf';
      final bytes = await hrReportBytes(report, pdf);
      if (mounted && supabase.auth.currentUser?.id == owner) {
        await hrSaveReport(bytes, 'expediente_${val(worker, 'id')}_$from', pdf);
        if (mounted) message('Expediente preparado.');
      }
    } catch (e) {
      if (mounted) message('Error al exportar: $e');
    } finally {
      if (mounted) setState(() => saving = false);
    }
  }

  String freeDayText(double days) => days == days.roundToDouble()
      ? days.toStringAsFixed(0)
      : days.toStringAsFixed(2);

  String freeDateLabel(String iso) {
    final date = hrUtc(iso);
    const weekdays = ['Lun', 'Mar', 'Mié', 'Jue', 'Vie', 'Sáb', 'Dom'];
    return '${weekdays[date.weekday - 1]} · ${date.day.toString().padLeft(2, '0')}/${date.month.toString().padLeft(2, '0')}/${date.year}';
  }

  String freeReasons(
    Map<String, double> reasons, {
    String? holidayName,
  }) => reasons.entries
      .map(
        (p) =>
            '${p.key == 'holiday' ? holidayName ?? hrFreeLabels[p.key] : hrFreeLabels[p.key]} (${freeDayText(p.value)} d)',
      )
      .join(' · ');

  Widget freeDateTile(
    HrFreeDay day, {
    required bool confirmed,
    bool automatic = false,
    VoidCallback? onConfirm,
  }) => ListTile(
    dense: true,
    contentPadding: EdgeInsets.zero,
    leading: Icon(
      confirmed
          ? Icons.check_circle_outline
          : automatic
          ? Icons.event_repeat
          : Icons.event_available_outlined,
      color: confirmed ? Colors.green.shade700 : Colors.blue.shade700,
    ),
    title: Text(freeDateLabel(day.date)),
    subtitle: Text(
      freeReasons(
            confirmed
                ? day.confirmed
                : automatic
                ? day.automatic
                : day.expected,
            holidayName: day.holidayName,
          ) +
          (automatic ? ' · Calculado automáticamente' : '') +
          (day.conflict ? ' · Revisar incidencias superpuestas' : ''),
    ),
    trailing: onConfirm == null
        ? Text(
            '${freeDayText(confirmed
                ? day.confirmedDays
                : automatic
                ? day.automaticDays
                : day.expectedDays)} d',
          )
        : IconButton(
            tooltip: 'Registrar descanso disfrutado',
            icon: const Icon(Icons.check_circle_outline),
            onPressed: onConfirm,
          ),
    onTap: onConfirm,
  );

  Future<void> showFreeDates(
    List<HrFreeDay> dates, {
    required bool confirmed,
    bool automatic = false,
    HrRow? worker,
  }) async {
    final selected = await showDialog<HrFreeDay>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(
          confirmed
              ? 'Fechas libres registradas'
              : automatic
              ? 'Descansos automáticos'
              : 'Fechas libres previstas',
        ),
        content: SizedBox(
          width: 560,
          height: 420,
          child: ListView.separated(
            primary: false,
            itemCount: dates.length,
            separatorBuilder: (_, _) => const Divider(height: 1),
            itemBuilder: (_, i) => freeDateTile(
              dates[i],
              confirmed: confirmed,
              automatic: automatic,
              onConfirm: !confirmed && !automatic && worker != null && !saving
                  ? () => Navigator.pop(context, dates[i])
                  : null,
            ),
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('Cerrar'),
          ),
        ],
      ),
    );
    if (mounted && selected != null && worker != null) {
      await event(
        null,
        worker,
        selected.date,
        'rest',
        freeDayText(selected.expectedDays),
      );
    }
  }

  Widget workerVacationYear(HrRow worker) {
    final o = effectiveVacationOpening(worker);
    final balance = workerVacation(worker);
    final data = o == null || balance == null
        ? null
        : hrVacationYearProjection(
            opening: val(o, 'starts_on'),
            asOf: benefitCutoff(worker),
            employmentEnd: worker['ended_on'] == null
                ? null
                : val(worker, 'ended_on'),
            actualBalance: balance,
            policies: policies,
          );
    if (data == null) return const SizedBox.shrink();
    String days(double n) => '${freeDayText(n)} días';
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              'Plan anual de vacaciones · ${data.year}',
              style: Theme.of(context).textTheme.titleMedium,
            ),
            const SizedBox(height: 8),
            AdaptiveColumns(
              minColumnWidth: 170,
              maxColumns: 3,
              children: [
                tile('Vacaciones previstas del año', days(data.annualAccrual)),
                tile('Acumuladas en el año a la fecha', days(data.earned)),
                tile('Saldo devengado a la fecha', days(data.actualBalance)),
                tile(
                  'Días disfrutados o pagados por anticipado (saldo faltante)',
                  days(data.advanced),
                ),
                tile('Por acumular hasta el cierre', days(data.futureAccrual)),
                tile(
                  'Saldo proyectado al ${data.end}',
                  days(data.projectedBalance),
                ),
              ],
            ),
            const Text(
              'El saldo proyectado incluye el saldo anterior y el devengo futuro. '
              'Puedes registrar vacaciones anticipadas; el saldo devengado puede ser negativo '
              'y se compensa con nuevas acumulaciones. Los días programados sin confirmar no están descontados.',
            ),
          ],
        ),
      ),
    );
  }

  Widget workerFreeSummary(HrRow worker, List<HrRow> ev) {
    final hire = DateTime.tryParse(val(worker, 'hired_on')) ?? DateTime.now();
    final cutoff = DateTime.parse(benefitCutoff(worker));
    final first = DateTime(hire.year, hire.month, hire.day);
    final last = DateTime(cutoff.year, cutoff.month, cutoff.day);
    final control = hrRestControlStart(
      hrDate(first),
      val(automationSettings, 'starts_on'),
    );
    final autoRest =
        automationSettings?['enabled'] == true &&
        automationSettings?['rest_mode'] == 'auto' &&
        worker['automation_enabled'] != false;
    final anchor = hrMin(hrMax(workerFreeAnchor, first), last);
    var from = workerFreePeriod == 'all' ? DateTime.parse(control) : first,
        through = last;
    if (workerFreePeriod == 'month') {
      from = DateTime(anchor.year, anchor.month);
      through = DateTime(anchor.year, anchor.month + 1, 0);
    } else if (workerFreePeriod == 'year') {
      from = DateTime(anchor.year);
      through = DateTime(anchor.year, 12, 31);
    } else if (workerFreePeriod == 'custom' && workerFreeRange != null) {
      from = workerFreeRange!.start;
      through = workerFreeRange!.end;
    }
    from = hrMax(from, first);
    through = hrMin(through, last);
    final startDate = hrDate(from), endDate = hrDate(through);
    final opening = effectiveVacationOpening(worker);
    final accrualStart = val(opening, 'starts_on');
    final validRange = !through.isBefore(from);
    final rawWeekdays =
        worker['automation_weekdays'] ?? automationSettings?['weekdays'];
    final weekdays = rawWeekdays is List
        ? rawWeekdays
              .map((v) => int.tryParse('$v'))
              .whereType<int>()
              .where((v) => v >= 1 && v <= 7)
              .toSet()
        : <int>{};
    final data = hrFreeDaysSummary(
      from: startDate,
      through: endDate,
      events: ev,
      holidays: holidays,
      company: company,
      branch: worker['branch'],
      weekdays: weekdays,
      policies: policies,
      accrualStart: accrualStart.isEmpty ? null : accrualStart,
      controlStart: control,
      autoRest: autoRest,
    );
    final double? accrued = !validRange
        ? 0
        : opening == null
        ? ev
              .where(
                (r) =>
                    r['kind'] == 'vacation_accrual' &&
                    val(r, 'event_on').compareTo(startDate) >= 0 &&
                    val(r, 'event_on').compareTo(endDate) <= 0,
              )
              .fold<double>(0, (sum, r) => sum + number(r['quantity']))
        : hrAutomaticVacationAccrual(
            from: startDate.compareTo(accrualStart) < 0
                ? accrualStart
                : startDate,
            through: endDate,
            policies: policies,
          );
    final confirmed = data.days.where((d) => d.confirmedDays > 0).toList();
    final expected = data.days.where((d) => d.expectedDays > 0).toList();
    final automatic = data.days.where((d) => d.automaticDays > 0).toList();
    final conflicts = data.days.where((d) => d.conflict).toList();
    Future<void> chooseDates() async {
      if (last.isBefore(first)) return;
      if (workerFreePeriod == 'custom') {
        final selected = await showDateRangePicker(
          context: context,
          firstDate: first,
          lastDate: last,
          initialDateRange: validRange
              ? DateTimeRange(start: from, end: through)
              : null,
        );
        if (mounted && selected != null)
          setState(() => workerFreeRange = selected);
      } else {
        final selected = await showDatePicker(
          context: context,
          firstDate: first,
          lastDate: last,
          initialDate: anchor,
          initialDatePickerMode: workerFreePeriod == 'year'
              ? DatePickerMode.year
              : DatePickerMode.day,
        );
        if (mounted && selected != null)
          setState(() => workerFreeAnchor = selected);
      }
    }

    return Card(
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              'Resumen de vacaciones y días libres',
              style: Theme.of(context).textTheme.titleMedium,
            ),
            const SizedBox(height: 8),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [
                DropdownButton<String>(
                  value: workerFreePeriod,
                  items: const [
                    DropdownMenuItem(
                      value: 'all',
                      child: Text('Desde inicio de control'),
                    ),
                    DropdownMenuItem(
                      value: 'history',
                      child: Text('Desde ingreso (histórico)'),
                    ),
                    DropdownMenuItem(value: 'month', child: Text('Mes')),
                    DropdownMenuItem(value: 'year', child: Text('Año')),
                    DropdownMenuItem(
                      value: 'custom',
                      child: Text('Rango de fechas'),
                    ),
                  ],
                  onChanged: (v) {
                    if (v != null) setState(() => workerFreePeriod = v);
                  },
                ),
                if (workerFreePeriod != 'all' && workerFreePeriod != 'history')
                  OutlinedButton.icon(
                    onPressed: last.isBefore(first) ? null : chooseDates,
                    icon: const Icon(Icons.date_range_outlined),
                    label: Text(
                      workerFreePeriod == 'month'
                          ? 'Elegir mes'
                          : workerFreePeriod == 'year'
                          ? 'Elegir año'
                          : 'Elegir fechas',
                    ),
                  ),
              ],
            ),
            Text(
              validRange
                  ? '$startDate al $endDate'
                  : 'Sin días en la relación laboral para este rango',
            ),
            AdaptiveColumns(
              minColumnWidth: 170,
              maxColumns: 3,
              children: [
                tile(
                  'Vacaciones acumuladas en el período',
                  accrued == null
                      ? 'No calculable'
                      : '${freeDayText(accrued)} días',
                ),
                tile(
                  'Vacaciones descontadas del saldo',
                  '${freeDayText(data.chargedVacation)} días',
                ),
                tile(
                  'Saldo devengado de vacaciones al $today',
                  '${vacationText(worker)} días',
                ),
                tile(
                  'Vacaciones libres registradas',
                  '${freeDayText(data.confirmed('vacation'))} días',
                ),
                tile(
                  'Feriados remunerados',
                  '${freeDayText(data.confirmed('holiday'))} registrados · ${freeDayText(data.automatic('holiday'))} automáticos · ${freeDayText(data.expected('holiday'))} previstos',
                ),
                tile(
                  'Descansos semanales',
                  '${freeDayText(data.confirmed('weekly'))} registrados · ${freeDayText(data.automatic('weekly'))} automáticos · ${freeDayText(data.expected('weekly'))} previstos',
                ),
                tile(
                  'Permisos y otros descansos',
                  '${freeDayText(data.confirmed('permission') + data.confirmed('rest'))} días registrados',
                ),
              ],
            ),
            const Divider(),
            AdaptiveColumns(
              minColumnWidth: 170,
              maxColumns: 3,
              children: [
                tile(
                  'Total libre registrado',
                  '${freeDayText(data.confirmedTotal)} días',
                ),
                tile(
                  'Descansos automáticos',
                  '${freeDayText(data.automaticTotal)} días',
                ),
                tile(
                  'Calendario sin confirmación',
                  '${freeDayText(data.expectedTotal)} días',
                ),
                tile(
                  'Total libre estimado',
                  '${freeDayText(data.estimatedTotal)} días',
                ),
              ],
            ),
            Text(
              autoRest
                  ? 'Descansos semanales y feriados remunerados calculados automáticamente desde $control. No requieren confirmación y no descuentan vacaciones. Si trabajó, registra la asistencia real o feriado trabajado. Los cálculos no son marcaciones reales y se actualizan según el calendario y jornada configurados.'
                  : 'Los días previstos se calculan con el calendario y la jornada actual desde $control. Puedes confirmar manualmente el descanso disfrutado. Las asistencias reales excluyen descansos previstos.',
            ),
            if (weekdays.isEmpty)
              const Text(
                'Sin jornada semanal configurada: no se infieren descansos semanales.',
              ),
            if (accrualStart.isNotEmpty &&
                startDate.compareTo(accrualStart) < 0)
              Text(
                'El devengo y descuentos del saldo se muestran desde $accrualStart; el detalle libre incluye también incidencias anteriores registradas.',
              ),
            if (data.legacyExtra > 0)
              Text(
                'Hay ${freeDayText(data.legacyExtra)} días de registros antiguos agrupados sin fecha individual. No se inventan fechas para el total libre.',
              ),
            if (conflicts.isNotEmpty)
              Text(
                '${conflicts.length} fecha(s) tienen incidencias superpuestas; revisa el historial.',
              ),
            const Divider(),
            Text(
              'Fechas libres registradas (${confirmed.length})',
              style: Theme.of(context).textTheme.titleSmall,
            ),
            if (confirmed.isEmpty)
              const Text('No hay días libres registrados en el período.'),
            for (final day in confirmed.take(7))
              freeDateTile(day, confirmed: true),
            if (confirmed.length > 7)
              OutlinedButton(
                onPressed: () => showFreeDates(confirmed, confirmed: true),
                child: const Text('Ver todas las fechas registradas'),
              ),
            if (automatic.isNotEmpty) ...[
              const Divider(),
              Text(
                'Fechas libres automáticas (${automatic.length})',
                style: Theme.of(context).textTheme.titleSmall,
              ),
              for (final day in automatic.take(3))
                freeDateTile(day, confirmed: false, automatic: true),
              if (automatic.length > 3)
                OutlinedButton(
                  onPressed: () => showFreeDates(
                    automatic,
                    confirmed: false,
                    automatic: true,
                  ),
                  child: const Text('Ver todas las fechas automáticas'),
                ),
            ],
            if (expected.isNotEmpty) ...[
              const Divider(),
              Text(
                'Fechas previstas sin confirmar (${expected.length})',
                style: Theme.of(context).textTheme.titleSmall,
              ),
              const Text(
                'Toca una fecha prevista para registrar el descanso realmente disfrutado, sin descontar vacaciones.',
              ),
              for (final day in expected.take(3))
                freeDateTile(
                  day,
                  confirmed: false,
                  onConfirm: saving
                      ? null
                      : () => event(
                          null,
                          worker,
                          day.date,
                          'rest',
                          freeDayText(day.expectedDays),
                        ),
                ),
              if (expected.length > 3)
                OutlinedButton(
                  onPressed: () =>
                      showFreeDates(expected, confirmed: false, worker: worker),
                  child: const Text('Ver todas las fechas previstas'),
                ),
            ],
          ],
        ),
      ),
    );
  }

  static const historyKinds = {
    'all': 'Todos los conceptos',
    'payroll': 'Mensualidad / nómina',
    'annuality': 'Anualidad',
    'aguinaldo': 'Aguinaldo',
    'vacation': 'Vacaciones pagadas',
    'settlement': 'Liquidación',
    'bonus': 'Bonificación',
  };

  String historyKindLabel(String kind) =>
      historyKinds[kind] ?? paymentKinds[kind] ?? kind;

  Widget historyFilter(
    String label,
    String value,
    Map<String, String> options,
    ValueChanged<String> change,
  ) => DropdownButtonFormField<String>(
    key: ValueKey('history-filter-$label-$value'),
    initialValue: value,
    isExpanded: true,
    decoration: InputDecoration(labelText: label),
    items: [
      for (final item in options.entries)
        DropdownMenuItem(
          value: item.key,
          child: Text(item.value, overflow: TextOverflow.ellipsis),
        ),
    ],
    onChanged: saving
        ? null
        : (v) {
            if (v != null)
              setState(() {
                change(v);
                workerHistoryLimit = 30;
              });
          },
  );

  Future<void> chooseHistoryDates() async {
    final first = DateTime(1900), last = DateTime(2100, 12, 31);
    if (workerHistoryPeriod == 'custom') {
      final range = await showDateRangePicker(
        context: context,
        firstDate: first,
        lastDate: last,
        initialDateRange: workerHistoryRange,
      );
      if (mounted && range != null)
        setState(() {
          workerHistoryRange = range;
          workerHistoryLimit = 30;
        });
    } else {
      final date = await showDatePicker(
        context: context,
        firstDate: first,
        lastDate: last,
        initialDate: workerHistoryAnchor,
        initialDatePickerMode: workerHistoryPeriod == 'year'
            ? DatePickerMode.year
            : DatePickerMode.day,
      );
      if (mounted && date != null)
        setState(() {
          workerHistoryAnchor = date;
          workerHistoryLimit = 30;
        });
    }
  }

  Widget historyPaymentCard(HrHistoryPayment row) {
    final p = row.payment;
    final color = switch (row.status) {
      'paid' => Colors.green.shade700,
      'draft' => Colors.orange.shade800,
      'void' => Colors.red.shade700,
      _ => Theme.of(context).colorScheme.onSurfaceVariant,
    };
    return Card(
      key: ValueKey('history-payment-${p['id']}'),
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Wrap(
              alignment: WrapAlignment.spaceBetween,
              runSpacing: 6,
              spacing: 12,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [
                Text(
                  freeDateLabel(row.date),
                  style: Theme.of(context).textTheme.titleMedium,
                ),
                Text(
                  states[row.status] ?? row.status,
                  style: TextStyle(color: color, fontWeight: FontWeight.w700),
                ),
              ],
            ),
            Text(
              'Período del comprobante: ${val(p, 'period_start')} al ${val(p, 'period_end')}'
              '${p['paid_on'] == null ? '' : ' · Fecha de pago: ${val(p, 'paid_on')}'}',
            ),
            const Divider(),
            for (final component in row.components)
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 4),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            historyKindLabel(component.kind),
                            style: const TextStyle(fontWeight: FontWeight.w600),
                          ),
                          if (component.included)
                            Text(
                              'Cuota incluida en nómina · ${component.from} al ${component.through}',
                            ),
                        ],
                      ),
                    ),
                    const SizedBox(width: 8),
                    Flexible(
                      child: Text(
                        amount(component.amount, row.currency),
                        textAlign: TextAlign.end,
                      ),
                    ),
                  ],
                ),
              ),
            const Divider(),
            Text(
              workerHistoryKind == 'all'
                  ? 'Neto del comprobante: ${amount(row.net, row.currency)}'
                  : 'Bruto del concepto seleccionado: ${amount(row.matchingGross, row.currency)}',
              style: Theme.of(context).textTheme.titleSmall,
            ),
            if (row.status == 'void')
              const Text('Anulado: no representa un desembolso vigente.'),
            Wrap(
              spacing: 8,
              runSpacing: 4,
              children: [
                if (row.status == 'draft')
                  FilledButton.tonal(
                    onPressed: saving ? null : () => pay(p),
                    child: Text(
                      workerHistoryKind == 'all'
                          ? 'Confirmar pago'
                          : 'Confirmar comprobante completo',
                    ),
                  ),
                if (row.status == 'paid')
                  OutlinedButton.icon(
                    onPressed: saving ? null : () => exportHr(receipt: p),
                    icon: const Icon(Icons.picture_as_pdf_outlined),
                    label: const Text('Comprobante'),
                  ),
              ],
            ),
            ExpansionTile(
              tilePadding: EdgeInsets.zero,
              title: const Text('Ver comprobante completo'),
              children: [paymentCard(p)],
            ),
          ],
        ),
      ),
    );
  }

  List<Widget> workerPaymentHistory(HrRow worker, List<HrRow> ps) {
    String? from, through;
    final anchor = workerHistoryAnchor;
    if (workerHistoryPeriod == 'month') {
      from = hrDate(DateTime(anchor.year, anchor.month));
      through = hrDate(DateTime(anchor.year, anchor.month + 1, 0));
    } else if (workerHistoryPeriod == 'year') {
      from = hrDate(DateTime(anchor.year));
      through = hrDate(DateTime(anchor.year, 12, 31));
    } else if (workerHistoryPeriod == 'custom' && workerHistoryRange != null) {
      from = hrDate(workerHistoryRange!.start);
      through = hrDate(workerHistoryRange!.end);
    }
    final allConcepts = workerHistoryKind == 'all';
    final groups = hrPaymentHistory(
      ps,
      from: from,
      through: through,
      kind: workerHistoryKind,
      status: workerHistoryStatus,
      byPeriod: workerHistoryByPeriod,
    );
    final totals = hrHistoryTotals(groups, allConcepts: allConcepts);
    final concepts = hrHistoryConceptTotals(groups);
    final plans = workerBenefitPlans(
      worker,
    ).where((p) => allConcepts || p['kind'] == workerHistoryKind).toList();
    const periodOptions = {
      'all': 'Todo el historial',
      'month': 'Mes',
      'year': 'Año',
      'custom': 'Rango de fechas',
    };
    const statusOptions = {
      'all': 'Todos los estados',
      'paid': 'Pagado',
      'draft': 'Borrador',
      'void': 'Anulado',
    };
    String label(String status) => switch (status) {
      'paid' => allConcepts ? 'Neto pagado' : 'Bruto del concepto pagado',
      'draft' =>
        allConcepts ? 'Neto pendiente en borrador' : 'Bruto en borrador',
      'void' => allConcepts ? 'Neto anulado (sin efecto)' : 'Bruto anulado',
      _ => status,
    };
    return [
      action('Preparar pago', () => newPayment(worker)),
      Card(
        child: Padding(
          padding: const EdgeInsets.all(12),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              AdaptiveColumns(
                minColumnWidth: 185,
                maxColumns: 3,
                children: [
                  historyFilter(
                    'Período',
                    workerHistoryPeriod,
                    periodOptions,
                    (v) => workerHistoryPeriod = v,
                  ),
                  historyFilter(
                    'Concepto',
                    workerHistoryKind,
                    historyKinds,
                    (v) => workerHistoryKind = v,
                  ),
                  historyFilter(
                    'Estado',
                    workerHistoryStatus,
                    statusOptions,
                    (v) => workerHistoryStatus = v,
                  ),
                  historyFilter(
                    'Fecha de referencia',
                    workerHistoryByPeriod ? 'period' : 'payment',
                    const {
                      'payment': 'Fecha de pago / cierre',
                      'period': 'Fin del período',
                    },
                    (v) => workerHistoryByPeriod = v == 'period',
                  ),
                ],
              ),
              const SizedBox(height: 8),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                crossAxisAlignment: WrapCrossAlignment.center,
                children: [
                  if (workerHistoryPeriod != 'all')
                    OutlinedButton.icon(
                      onPressed: saving ? null : chooseHistoryDates,
                      icon: const Icon(Icons.date_range_outlined),
                      label: Text(
                        workerHistoryPeriod == 'month'
                            ? 'Elegir mes'
                            : workerHistoryPeriod == 'year'
                            ? 'Elegir año'
                            : 'Elegir fechas',
                      ),
                    ),
                  Text(
                    from == null
                        ? (workerHistoryPeriod == 'custom'
                              ? 'Selecciona un rango'
                              : 'Todas las fechas')
                        : '$from al $through',
                  ),
                ],
              ),
              const SizedBox(height: 6),
              const Text(
                'Pagado = desembolso confirmado. Borrador = pago preparado, no desembolsado. Si no existe un borrador, no se presume una deuda. Los anulados no cuentan como pagados.',
              ),
            ],
          ),
        ),
      ),
      if (workerHistoryPeriod == 'custom' && workerHistoryRange == null)
        const Text(
          'Selecciona las fechas para acotar el historial; mientras tanto se muestran todas.',
        ),
      Text(
        '${groups.length} comprobante(s)',
        style: Theme.of(context).textTheme.titleMedium,
      ),
      AdaptiveColumns(
        minColumnWidth: 180,
        maxColumns: 3,
        children: [
          for (final currency in totals.entries)
            for (final status in ['paid', 'draft', 'void'])
              if (currency.value.containsKey(status))
                tile(
                  '${label(status)} · ${currency.key}',
                  amount(currency.value[status], currency.key),
                ),
        ],
      ),
      if (concepts.isNotEmpty) ...[
        const Text(
          'Desglose por concepto · importes brutos (sin duplicar cuotas)',
        ),
        AdaptiveColumns(
          minColumnWidth: 185,
          maxColumns: 3,
          children: [
            for (final currency in concepts.entries)
              for (final concept in currency.value.entries)
                tile(
                  '${historyKindLabel(concept.key)} · ${currency.key}',
                  [
                    for (final status in ['paid', 'draft', 'void'])
                      if (concept.value.containsKey(status))
                        '${states[status]}: ${amount(concept.value[status], currency.key)}',
                  ].join('\n'),
                ),
          ],
        ),
      ],
      if (allConcepts)
        const Text(
          'El total neto se calcula una vez por comprobante. El bruto de mensualidad excluye las cuotas de anualidad y aguinaldo que aparecen por separado; incluye extras y otros conceptos propios de la nómina.',
        )
      else
        const Text(
          'El total filtrado es bruto del concepto. Las deducciones se consultan en el comprobante completo; no se suman de nuevo los netos de las nóminas que incluyen cuotas.',
        ),
      if (allConcepts || ['annuality', 'aguinaldo'].contains(workerHistoryKind))
        Card(
          child: ExpansionTile(
            key: ValueKey('history-plans-$workerHistoryKind'),
            initiallyExpanded: !allConcepts,
            title: const Text('Anualidad y aguinaldo: acumulado y pendiente'),
            subtitle: const Text(
              'Saldo actual de los planes (no depende del filtro de fechas o estado).',
            ),
            children: [
              if (plans.isEmpty)
                empty(
                  'Sin plan configurado para este concepto. Los pagos separados se muestran en el historial; no se infiere un saldo pendiente sin plan.',
                ),
              for (final plan in plans) benefitPlanCard(plan),
              Padding(
                padding: const EdgeInsets.all(8),
                child: OutlinedButton.icon(
                  onPressed: saving ? null : () => configureBenefitPlan(worker),
                  icon: const Icon(Icons.settings_outlined),
                  label: const Text('Configurar plan de prestaciones'),
                ),
              ),
            ],
          ),
        ),
      if (groups.isEmpty) empty('No hay pagos que coincidan con los filtros.'),
      for (final row in groups.take(workerHistoryLimit))
        historyPaymentCard(row),
      if (groups.length > workerHistoryLimit)
        OutlinedButton(
          onPressed: () => setState(() => workerHistoryLimit += 30),
          child: Text(
            'Mostrar más (${groups.length - workerHistoryLimit} restantes)',
          ),
        ),
    ];
  }

  void openWorkerMonth(int tab, String date) {
    final day = DateTime.tryParse(date) ?? DateTime.now();
    setState(() {
      workerTab = tab;
      workerMonth = DateTime(day.year, day.month);
      workerDay = day;
    });
  }

  List<HrRow> quickDayRows(HrRow worker, String date) => events
      .where((r) => r['employee_id'] == worker['id'] && r['event_on'] == date)
      .toList();

  List<HrRow> quickPaidHolidays(HrRow worker, String date) =>
      hrQuickPaidHolidays(
        date,
        holidays,
        company: company,
        branch: worker['branch'],
      );

  Future<void> quickDayOff(HrRow worker, {String? initialDate}) async {
    final id = companyId;
    if (id == null) return;
    final d = await form(
      'Dar día libre',
      [
        HrField('event_on', 'Fecha', initialDate ?? today, date: true),
        const HrField(
          'deduct',
          '¿Descontar del saldo de vacaciones?',
          'true',
          options: {
            'true': 'Sí, a cuenta de vacaciones',
            'false': 'No, permiso concedido',
          },
          boolean: true,
        ),
        const HrField(
          'quantity',
          'Duración',
          '1',
          options: {'1': 'Día completo', '0.5': 'Medio día'},
          numeric: true,
        ),
        const HrField('notes', 'Motivo (opcional)', '', required: false),
      ],
      info:
          'Con descuento: los días futuros quedan programados y se descuentan al confirmar el disfrute. Sin descuento: se registra un permiso concedido, no una ausencia. No se aplica ninguna deducción salarial automática.',
    );
    if (d == null || !mounted || companyId != id) return;
    final date = val(d, 'event_on');
    if (!hrQuickEmployed(worker, date)) {
      message('La fecha está fuera de la relación laboral.');
      return;
    }
    if (quickPaidHolidays(worker, date).isNotEmpty) {
      openWorkerMonth(2, date);
      message(
        'Es un feriado remunerado. Ya corresponde como descanso sin descontar vacaciones.',
      );
      return;
    }
    final rawWeekdays =
        worker['automation_weekdays'] ?? automationSettings?['weekdays'];
    final weekdays = rawWeekdays is List
        ? rawWeekdays
              .map((v) => int.tryParse('$v'))
              .whereType<int>()
              .where((v) => v >= 1 && v <= 7)
              .toSet()
        : <int>{};
    if (weekdays.isNotEmpty &&
        !weekdays.contains(DateTime.parse(date).weekday)) {
      openWorkerMonth(2, date);
      message(
        'La fecha es un descanso semanal según la jornada. No descuenta vacaciones.',
      );
      return;
    }
    final qty = number(d['quantity']);
    final conflict = hrQuickDayOffConflict(
      quickDayRows(worker, date),
      qty,
      number(hrEffective(policies, date)?['daily_hours']),
    );
    if (conflict != null) {
      openWorkerMonth(2, date);
      message(conflict);
      return;
    }
    final kind = hrQuickDayOffKind(
      deduct: d['deduct'] == true,
      date: date,
      today: today,
    );
    // The date and impact are explicit before an actual vacation balance is reduced.
    final yes = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(
          kind == 'vacation_taken'
              ? 'Confirmar disfrute'
              : 'Conceder día libre',
        ),
        content: Text(
          '${val(worker, 'full_name')} · $date · ${freeDayText(qty)} día(s).\n\n${kind == 'vacation_taken'
              ? 'Confirma que disfrutó el descanso. Se descontará del saldo de vacaciones.'
              : kind == 'vacation_planned'
              ? 'Quedará programado. Todavía no se descontará de las vacaciones.'
              : 'Permiso concedido. No descuenta vacaciones. Si la fecha es futura, figurará como permiso otorgado para esa fecha.'}',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Cancelar'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Confirmar'),
          ),
        ],
      ),
    );
    if (yes != true || !mounted || companyId != id) return;
    await run(
      () => saveRecord('hr_events', {
        'company_id': id,
        'employee_id': worker['id'],
        'event_on': date,
        'kind': kind,
        'quantity': qty,
        'notes': d['notes'],
      }),
    );
  }

  Future<void> quickWorkerWork(
    HrRow worker,
    String kind, {
    String? initialDate,
  }) async {
    final id = companyId;
    if (id == null) return;
    final holiday = kind == 'holiday_work';
    final d = await form(
      holiday ? 'Registrar feriado trabajado' : 'Registrar horas extras',
      [
        HrField(
          'event_on',
          'Fecha trabajada',
          initialDate ?? today,
          date: true,
        ),
        if (holiday)
          const HrField(
            'quantity',
            'Tiempo trabajado en el feriado',
            '1',
            options: {'1': 'Día completo', '0.5': 'Medio día'},
            numeric: true,
          )
        else
          const HrField(
            'quantity',
            'Horas extraordinarias',
            '1',
            numeric: true,
            decimals: 2,
          ),
        const HrField('notes', 'Detalle (opcional)', '', required: false),
      ],
      info: holiday
          ? 'Solo feriados remunerados aplicables al trabajador. Si ya registraste asistencia real ese día, la nómina calcula el feriado y no debes duplicarlo.'
          : 'Registra las horas extraordinarias efectivamente trabajadas. Se tendrán en cuenta al preparar la nómina.',
    );
    if (d == null || !mounted || companyId != id) return;
    final date = val(d, 'event_on');
    final qty = number(d['quantity']);
    if (!hrQuickEmployed(worker, date) || date.compareTo(today) > 0) {
      message('Selecciona una fecha trabajada dentro de la relación laboral.');
      return;
    }
    if (qty <= 0 || (holiday ? ![0.5, 1].contains(qty) : qty > 24)) {
      message('Cantidad inválida.');
      return;
    }
    final rows = quickDayRows(worker, date);
    if (holiday && quickPaidHolidays(worker, date).isEmpty) {
      openWorkerMonth(2, date);
      message(
        'La fecha no es un feriado remunerado aplicable. Revisa el calendario.',
      );
      return;
    }
    if (rows.any((r) => r['kind'] == kind)) {
      openWorkerMonth(2, date);
      message(
        'Ya existe un registro para esta fecha. Edítalo desde el calendario.',
      );
      return;
    }
    if (holiday &&
        rows.any(
          (r) => r['kind'] == 'attendance' && number(r['quantity']) > 0,
        )) {
      openWorkerMonth(2, date);
      message(
        'Ya existe asistencia real. El feriado se calcula en nómina sin duplicar el registro.',
      );
      return;
    }
    if (holiday &&
        rows.any(
          (r) => const {
            'rest',
            'vacation_taken',
            'vacation_planned',
            'permission',
            'absence',
            'sick_leave',
          }.contains(r['kind']),
        )) {
      openWorkerMonth(2, date);
      message(
        'Hay un descanso o ausencia registrado. Revisa y corrige ese registro antes de registrar el feriado trabajado.',
      );
      return;
    }
    await run(
      () => saveRecord('hr_events', {
        'company_id': id,
        'employee_id': worker['id'],
        'event_on': date,
        'kind': kind,
        'quantity': qty,
        'notes': d['notes'],
      }),
    );
  }

  List<Widget> workerQuickOverview(
    HrRow worker,
    List<HrRow> ev,
    List<HrRow> ps,
  ) {
    final o = effectiveVacationOpening(worker);
    final balance = workerVacation(worker);
    final projected = o == null || balance == null
        ? null
        : hrVacationYearProjection(
            opening: val(o, 'starts_on'),
            asOf: benefitCutoff(worker),
            employmentEnd: worker['ended_on'] == null
                ? null
                : val(worker, 'ended_on'),
            actualBalance: balance,
            policies: policies,
          );
    final yearStart = '${DateTime.parse(today).year}-01-01';
    final opening = val(o, 'starts_on');
    final trackedFrom = opening.compareTo(yearStart) > 0 ? opening : yearStart;
    final taken = ev
        .where(
          (r) =>
              r['kind'] == 'vacation_taken' &&
              val(r, 'event_on').compareTo(trackedFrom) >= 0 &&
              val(r, 'event_on').compareTo(benefitCutoff(worker)) <= 0,
        )
        .fold<double>(
          0,
          (sum, r) => sum + hrVacationTakenDays(r, company: company),
        );
    final planned = ev.where((r) => r['kind'] == 'vacation_planned').toList()
      ..sort((a, b) => val(a, 'event_on').compareTo(val(b, 'event_on')));
    final drafts = ps.where((r) => r['status'] == 'draft').toList()
      ..sort((a, b) => val(a, 'period_end').compareTo(val(b, 'period_end')));
    final policy = hrEffective(policies, today);
    final day = employeeMonthlyDay(worker);
    final freq = employeePayFrequency(worker, policy);
    final active =
        worker['ended_on'] == null ||
        val(worker, 'ended_on').compareTo(today) >= 0;
    final now = DateTime.parse(today);
    DateTime? next;
    if (active && freq == 'monthly' && day != null) {
      for (var i = 0; i < 13; i++) {
        final due = hrMonthlyDue(DateTime(now.year, now.month + i), day);
        if (due.isBefore(now)) continue;
        final cycle = hrMonthlyCycle(due, day);
        final alreadyPaid = ps.any(
          (p) =>
              p['kind'] == 'payroll' &&
              p['status'] == 'paid' &&
              val(p, 'period_start').compareTo(hrDate(cycle.start)) <= 0 &&
              val(p, 'period_end').compareTo(hrDate(cycle.end)) >= 0,
        );
        if (!alreadyPaid) {
          next = due;
          break;
        }
      }
    }
    final nextDate = next == null ? null : hrDate(next);
    String displayDate(String date, {bool year = false}) {
      final d = DateTime.tryParse(date);
      if (d == null) return date;
      return '${d.day} de ${HrCalendar.months[d.month - 1].toLowerCase()}${year ? ' de ${d.year}' : ''}';
    }

    final theme = Theme.of(context);
    final green = theme.brightness == Brightness.dark
        ? const Color(0xff82d6a3)
        : const Color(0xff237548);
    final planColor = projected == null
        ? null
        : (projected.projectedBalance < 0 ? theme.colorScheme.error : green);
    Widget quick(String label, IconData icon, VoidCallback callback) =>
        HrDashboardAction(
          label: label,
          icon: icon,
          onPressed: saving ? null : callback,
        );
    Widget pendingTile(
      String label,
      String detail,
      IconData icon,
      String action,
      VoidCallback? callback,
    ) => HrDashboardPending(
      label: label,
      detail: detail,
      icon: icon,
      action: action,
      onPressed: saving ? null : callback,
    );
    return [
      HrWorkerDashboard(
        header: workerHeader(worker),
        asOf: 'Resumen al ${displayDate(today, year: true)}',
        metrics: [
          HrDashboardMetric(
            label: 'Vacaciones restantes del año',
            value: projected == null
                ? 'Sin proyección'
                : '${freeDayText(projected.projectedBalance)} días',
            detail: [
              if (projected != null)
                'Proyección al ${displayDate(projected.end)}',
              balance == null
                  ? 'Saldo devengado no calculable'
                  : 'Devengadas disponibles: ${freeDayText(balance)} días',
            ].join('\n'),
            valueColor: planColor,
            onTap: saving ? null : () => setState(() => workerTab = 3),
          ),
          HrDashboardMetric(
            label: 'Vacaciones disfrutadas',
            value: '${freeDayText(taken)} días',
            detail: 'Este año · Confirmadas',
            onTap: saving ? null : () => setState(() => workerTab = 3),
          ),
          HrDashboardMetric(
            label: 'Salario mensual',
            value: amount(worker['monthly_salary'], val(worker, 'currency')),
            onTap: saving ? null : () => setState(() => workerTab = 7),
          ),
          HrDashboardMetric(
            label: 'Próxima mensualidad',
            value: nextDate == null ? 'Consultar pagos' : displayDate(nextDate),
            detail: nextDate == null
                ? null
                : (drafts.any(
                        (p) =>
                            p['kind'] == 'payroll' &&
                            val(p, 'period_end') == nextDate,
                      )
                      ? 'Borrador preparado'
                      : 'Fecha del ciclo salarial'),
            onTap: saving ? null : () => openWorkerMonth(4, nextDate ?? today),
          ),
        ],
        pending: [
          for (final p in drafts.take(4))
            pendingTile(
              paymentKinds[p['kind']] ?? 'Pago',
              '${displayDate(val(p, 'period_end'), year: true)} · ${amount(p['net_amount'], val(p, 'currency'))} · Borrador, no desembolsado',
              Icons.payments_outlined,
              'Revisar pago',
              () => openWorkerMonth(4, val(p, 'period_end')),
            ),
          if (drafts.length > 4)
            quick(
              'Ver todos los pagos',
              Icons.receipt_long_outlined,
              () => setState(() => workerTab = 10),
            ),
          for (final r in planned.take(4))
            pendingTile(
              'Vacaciones programadas',
              '${displayDate(val(r, 'event_on'), year: true)} · ${freeDayText(number(r['quantity']))} día(s) · Sin descontar',
              Icons.beach_access_outlined,
              val(r, 'event_on').compareTo(today) <= 0
                  ? 'Confirmar disfrute'
                  : 'Ver programación',
              val(r, 'event_on').compareTo(today) <= 0
                  ? () => confirmPlannedVacation(r, worker)
                  : () => openWorkerMonth(2, val(r, 'event_on')),
            ),
          if (planned.length > 4)
            quick(
              'Ver todas las vacaciones',
              Icons.calendar_month_outlined,
              () => setState(() => workerTab = 3),
            ),
          if (nextDate != null &&
              nextDate == today &&
              !drafts.any(
                (p) =>
                    p['kind'] == 'payroll' && val(p, 'period_end') == nextDate,
              ))
            pendingTile(
              'Mensualidad prevista para hoy',
              '$nextDate · Salario base de referencia, revisar incidencias al cierre',
              Icons.calendar_today_outlined,
              'Ver nómina',
              () => openWorkerMonth(4, nextDate),
            ),
        ],
        actions: [
          quick(
            'Ver días libres',
            Icons.event_available_outlined,
            () => setState(() => workerTab = 3),
          ),
          quick(
            'Dar día libre',
            Icons.beach_access_outlined,
            () => quickDayOff(worker),
          ),
          quick(
            'Registrar horas extras',
            Icons.more_time,
            () => quickWorkerWork(worker, 'overtime'),
          ),
          quick(
            'Registrar feriado trabajado',
            Icons.flag_outlined,
            () => quickWorkerWork(worker, 'holiday_work'),
          ),
          quick(
            'Ver pagos',
            Icons.payments_outlined,
            () => openWorkerMonth(4, today),
          ),
          quick(
            'Calendario',
            Icons.calendar_month_outlined,
            () => openWorkerMonth(2, today),
          ),
          quick(
            'Estado laboral',
            Icons.description_outlined,
            () => exportWorkerStatement(worker),
          ),
        ],
      ),
      ExpansionTile(
        title: const Text('Detalle de vacaciones y días libres'),
        children: [workerVacationYear(worker), workerFreeSummary(worker, ev)],
      ),
      ExpansionTile(
        title: const Text('Últimas incidencias'),
        children: [
          if (ev.isEmpty) empty('Sin incidencias.'),
          for (final r in ev.take(5)) workerEventTile(r, worker),
        ],
      ),
    ];
  }

  Widget workerHeader(HrRow worker) => HrWorkerHeader(
    name: val(worker, 'full_name'),
    subtitle: [
      val(worker, 'job_title', 'Sin cargo'),
      val(company, 'name'),
      if (val(worker, 'branch').isNotEmpty) val(worker, 'branch'),
    ].where((s) => s.isNotEmpty).join(' · '),
    hireDate: val(worker, 'hired_on'),
    active:
        worker['ended_on'] == null ||
        val(worker, 'ended_on').compareTo(today) > 0,
    onEdit: saving ? null : () => employee(worker),
  );

  List<Widget> workerContent(HrRow worker) {
    final id = worker['id'];
    final ev = hrWorkerRows(events, id),
        ps = hrWorkerRows(payments, id),
        docs = hrWorkerRows(workerDocuments, id);
    final start = val(effectiveVacationOpening(worker), 'starts_on');
    final vacEvents = ev
        .where(
          (r) => [
            'vacation_taken',
            'vacation_planned',
            'vacation_cancelled',
            'vacation_paid',
            'vacation_adjustment',
            'vacation_accrual',
          ].contains(r['kind']),
        )
        .toList();
    final taken = vacEvents
        .where(
          (r) =>
              r['kind'] == 'vacation_taken' &&
              val(r, 'event_on').compareTo(today) <= 0 &&
              (start.isEmpty || val(r, 'event_on').compareTo(start) >= 0),
        )
        .fold<double>(
          0,
          (s, r) => s + hrVacationTakenDays(r, company: company),
        );
    final paidDays =
        vacEvents
            .where(
              (r) =>
                  r['kind'] == 'vacation_paid' &&
                  val(r, 'event_on').compareTo(today) <= 0 &&
                  (start.isEmpty || val(r, 'event_on').compareTo(start) >= 0),
            )
            .fold<double>(0, (s, r) => s + number(r['quantity'])) +
        paidVacationDays(worker, start: start.isEmpty ? null : start);
    final accrued = effectiveVacationOpening(worker) == null
        ? vacEvents
              .where(
                (r) =>
                    r['kind'] == 'vacation_accrual' &&
                    val(r, 'event_on').compareTo(today) <= 0,
              )
              .fold<double>(0, (s, r) => s + number(r['quantity']))
        : hrAutomaticVacationAccrual(
            from: start,
            through: benefitCutoff(worker),
            policies: policies,
          );
    final planned = vacEvents
        .where((r) => r['kind'] == 'vacation_planned')
        .fold<double>(0, (s, r) => s + number(r['quantity']));
    final monthPayments = ps
        .where((r) => hrInMonth(r['period_end'], workerMonth))
        .toList();
    List<Widget> body = [];
    switch (workerTab) {
      case 0:
        body = workerQuickOverview(worker, ev, ps);
        break;
      case 1:
        body = [
          action('Editar datos', () => employee(worker)),
          OutlinedButton.icon(
            onPressed: saving ? null : () => correctHireDate(worker),
            icon: const Icon(Icons.edit_calendar_outlined),
            label: const Text('Corregir fecha de ingreso'),
          ),
          for (final pair in {
            'full_name': 'Nombre',
            'identity_number': 'Identificación',
            'inss_number': 'Número INSS',
            'phone': 'Teléfono',
            'email': 'Correo',
            'address': 'Dirección',
            'emergency_contact': 'Contacto de emergencia',
            'job_title': 'Cargo',
            'department': 'Departamento',
            'branch': 'Sucursal',
            'hired_on': 'Ingreso',
            'ended_on': 'Salida',
            'contract_type': 'Contrato',
            'notes': 'Observaciones',
          }.entries)
            tile(
              pair.value,
              pair.key == 'contract_type'
                  ? ({
                          'indefinite': 'Indefinido',
                          'fixed': 'Determinado',
                          'other': 'Otro',
                        }[worker[pair.key]] ??
                        'Sin dato')
                  : val(worker, pair.key, 'Sin dato'),
            ),
        ];
        break;
      case 2:
        final date = hrDate(workerDay);
        final dayRows = ev.where((r) => r['event_on'] == date).toList();
        final attendance = dayRows
            .where((r) => r['kind'] == 'attendance')
            .toList();
        final scopedHolidays =
            hrCalendarRows(workerMonth.year, holidays, company: company)
                .where(
                  (r) =>
                      hrBranchKey(r['scope_branch']).isEmpty ||
                      hrBranchKey(r['scope_branch']) ==
                          hrBranchKey(worker['branch']),
                )
                .toList();
        final plannedDay = dayRows
            .where((r) => r['kind'] == 'vacation_planned')
            .toList();
        final takenDay = dayRows
            .where((r) => r['kind'] == 'vacation_taken')
            .toList();
        final future = date.compareTo(today) > 0;
        final validDay =
            date.compareTo(val(worker, 'hired_on')) >= 0 &&
            (worker['ended_on'] == null ||
                date.compareTo(val(worker, 'ended_on')) <= 0);
        final paidHoliday = scopedHolidays.any(
          (h) =>
              h['holiday_on'] == date &&
              h['pay_rule'] == 'paid' &&
              (h['calendar_reference'] != true || h['legal_reference'] == true),
        );
        final rawWeekdays =
            worker['automation_weekdays'] ?? automationSettings?['weekdays'];
        final weekdays = rawWeekdays is List
            ? rawWeekdays
                  .map((v) => int.tryParse('$v'))
                  .whereType<int>()
                  .where((n) => n >= 1 && n <= 7)
                  .toSet()
            : <int>{};
        void incidence(String kind) {
          final existing = dayRows.where((r) => r['kind'] == kind).toList();
          if (existing.length > 1) {
            message(
              'Hay varios registros; selecciona el que deseas editar en el detalle del día.',
            );
            return;
          }
          event(existing.firstOrNull, worker, date, kind);
        }
        body = [
          workerMonthBar(),
          HrEmployeeCalendar(
            month: workerMonth,
            selectedDay: workerDay,
            events: ev,
            holidays: scopedHolidays,
            company: company,
            weekdays: weekdays,
            controlStart: hrRestControlStart(
              val(worker, 'hired_on'),
              val(automationSettings, 'starts_on'),
            ),
            employmentEnd: val(worker, 'ended_on'),
            onDay: (d) => setState(() => workerDay = d),
          ),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              FilledButton.icon(
                onPressed:
                    saving || !validDay || future || attendance.length > 1
                    ? null
                    : () => attendanceClock(
                        worker: worker,
                        original: attendance.firstOrNull,
                        date: date,
                      ),
                icon: const Icon(Icons.schedule),
                label: Text(
                  attendance.isEmpty ? 'Entrada y salida' : 'Editar horario',
                ),
              ),
              if (plannedDay.isEmpty && takenDay.isEmpty)
                OutlinedButton.icon(
                  onPressed: saving || !validDay || paidHoliday
                      ? null
                      : () => quickDayOff(worker, initialDate: date),
                  icon: const Icon(Icons.beach_access),
                  label: const Text('Dar día libre'),
                ),
              if (!future) ...[
                OutlinedButton.icon(
                  onPressed: saving || !validDay
                      ? null
                      : () => incidence('absence'),
                  icon: const Icon(Icons.person_off_outlined),
                  label: const Text('Ausencia'),
                ),
                OutlinedButton.icon(
                  onPressed: saving || !validDay
                      ? null
                      : () => dayRows.any((r) => r['kind'] == 'overtime')
                            ? incidence('overtime')
                            : quickWorkerWork(
                                worker,
                                'overtime',
                                initialDate: date,
                              ),
                  icon: const Icon(Icons.more_time),
                  label: const Text('Horas extras'),
                ),
                if (paidHoliday)
                  OutlinedButton.icon(
                    onPressed: saving || !validDay
                        ? null
                        : () => dayRows.any((r) => r['kind'] == 'holiday_work')
                              ? incidence('holiday_work')
                              : quickWorkerWork(
                                  worker,
                                  'holiday_work',
                                  initialDate: date,
                                ),
                    icon: const Icon(Icons.flag_outlined),
                    label: const Text('Feriado trabajado'),
                  ),
                OutlinedButton.icon(
                  onPressed: saving || !validDay
                      ? null
                      : () => event(null, worker, date, 'permission'),
                  icon: const Icon(Icons.add),
                  label: const Text('Otra incidencia'),
                ),
              ],
            ],
          ),
          if (attendance.length > 1)
            const Text(
              'Hay varias asistencias en esta fecha. Revisa las incidencias sin duplicar horas.',
            ),
          if (paidHoliday)
            const Text(
              'Feriado remunerado: no descuenta vacaciones. Si registra entrada y salida, no duplique el feriado trabajado.',
            ),
          for (final r in plannedDay) ...[
            FilledButton.tonal(
              onPressed: saving || future
                  ? null
                  : () => confirmPlannedVacation(r, worker),
              child: Text('Confirmar disfrute · $date'),
            ),
            TextButton(
              onPressed: saving ? null : () => cancelPlannedVacation(r),
              child: const Text('Cancelar programación'),
            ),
          ],
          for (final r in dayRows) workerEventTile(r, worker),
          ExpansionTile(
            title: const Text('Historial del mes (otras fechas)'),
            children: [
              for (final r in ev.where(
                (r) =>
                    hrInMonth(r['event_on'], workerMonth) &&
                    r['event_on'] != date,
              ))
                workerEventTile(r, worker),
            ],
          ),
        ];
        break;
      case 3:
        body = [
          workerVacationYear(worker),
          workerFreeSummary(worker, ev),
          const Text('Totales históricos y programación'),
          AdaptiveColumns(
            minColumnWidth: 180,
            maxColumns: 3,
            children: [
              tile('Saldo devengado', '${vacationText(worker)} días'),
              tile(
                'Acumulados${start.isEmpty ? '' : ' desde apertura'}',
                accrued == null
                    ? 'Sin política histórica'
                    : '${accrued.toStringAsFixed(2)} días',
              ),
              tile(
                'Programados sin descontar',
                '${planned.toStringAsFixed(2)} días',
              ),
              tile(
                'Disfrutados${start.isEmpty ? '' : ' desde apertura'}',
                '${taken.toStringAsFixed(2)} días',
              ),
              tile(
                'Liquidados${start.isEmpty ? '' : ' desde apertura'}',
                '${paidDays.toStringAsFixed(2)} días',
              ),
            ],
          ),
          if (effectiveVacationOpening(worker) != null)
            tile(
              'Saldo inicial y devengo',
              '${val(effectiveVacationOpening(worker), 'opening_days')} días desde $start · Proyección a ${benefitCutoff(worker)}',
            )
          else
            const Text(
              'Hay acumulaciones manuales históricas. Configura el saldo inicial para continuar automáticamente sin duplicar días.',
            ),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              OutlinedButton(
                onPressed: saving ? null : () => planWorkerVacation(worker),
                child: const Text('Programar vacaciones por rango'),
              ),
              FilledButton(
                onPressed: saving ? null : () => configureVacation(worker),
                child: const Text('Configurar saldo y devengo'),
              ),
              OutlinedButton(
                onPressed: saving
                    ? null
                    : () => event(null, worker, today, 'vacation_taken'),
                child: const Text('Registrar días disfrutados'),
              ),
              OutlinedButton(
                onPressed: saving
                    ? null
                    : () => event(null, worker, today, 'vacation_adjustment'),
                child: const Text('Ajustar saldo'),
              ),
              OutlinedButton(
                onPressed: saving ? null : () => newPayment(worker, 'vacation'),
                child: const Text('Preparar pago de vacaciones'),
              ),
            ],
          ),
          const Text(
            'Historial de días. Los programados no descuentan hasta confirmar el disfrute.',
          ),
          for (final r in vacEvents) ...[
            workerEventTile(r, worker),
            if (r['kind'] == 'vacation_planned')
              Align(
                alignment: Alignment.centerRight,
                child: TextButton(
                  onPressed: saving ? null : () => cancelPlannedVacation(r),
                  child: const Text('Cancelar programación'),
                ),
              ),
            if (r['kind'] == 'vacation_planned')
              OutlinedButton(
                onPressed: saving || val(r, 'event_on').compareTo(today) > 0
                    ? null
                    : () => confirmPlannedVacation(r, worker),
                child: Text('Confirmar disfrute · ${val(r, 'event_on')}'),
              ),
          ],
          for (final p in ps.where((r) => r['kind'] == 'vacation'))
            paymentCard(p),
        ];
        break;
      case 4:
        body = [
          workerMonthBar(),
          Text(
            'Frecuencia: ${frequencies[employeePayFrequency(worker, hrEffective(policies, today))]} · Día fijo mensual: ${employeeMonthlyDay(worker) ?? 'Sin configurar'}',
          ),
          OutlinedButton.icon(
            onPressed: saving ? null : () => configureEmployeePayment(worker),
            icon: const Icon(Icons.settings_outlined),
            label: const Text('Configurar ciclo de pago'),
          ),
          action('Preparar pago', () => newPayment(worker)),
          const Text(
            'Pagos por fecha final del período. Un borrador no representa dinero desembolsado; si no existe nómina no se infiere una deuda.',
          ),
          AdaptiveColumns(
            minColumnWidth: 180,
            maxColumns: 2,
            children: [
              for (final c in ['NIO', 'USD'])
                if (monthPayments.any((p) => p['currency'] == c)) ...[
                  tile(
                    'Neto pagado · $c',
                    amount(
                      monthPayments
                          .where(
                            (p) => p['status'] == 'paid' && p['currency'] == c,
                          )
                          .fold<double>(
                            0,
                            (s, p) => s + number(p['net_amount']),
                          ),
                      c,
                    ),
                  ),
                  tile(
                    'Neto en borradores · $c',
                    amount(
                      monthPayments
                          .where(
                            (p) => p['status'] == 'draft' && p['currency'] == c,
                          )
                          .fold<double>(
                            0,
                            (s, p) => s + number(p['net_amount']),
                          ),
                      c,
                    ),
                  ),
                ],
            ],
          ),
          if (monthPayments.isEmpty)
            empty('Sin pagos registrados en este mes.'),
          for (final p in monthPayments) paymentCard(p),
        ];
        break;
      case 5:
        body = [
          ...benefitPlanContent(worker),
          action(
            'Simular prestaciones o liquidación',
            () => benefitSimulation(worker),
          ),
          action('Preparar pago', () => newPayment(worker)),
          const Text(
            'Las estimaciones utilizan las políticas vigentes y no representan un pago hasta confirmarlo.',
          ),
          for (final p in ps.where(
            (r) => [
              'aguinaldo',
              'annuality',
              'settlement',
              'bonus',
            ].contains(r['kind']),
          ))
            paymentCard(p),
        ];
        break;
      case 6:
        body = loanContent(worker);
        break;
      case 7:
        body = [
          action('Registrar cambio de salario', () => salaryHistory(worker)),
          for (final r in salaryRows(worker))
            tile(
              amount(r['monthly_salary'], val(r, 'currency')),
              '${val(r, 'effective_on')} · ${val(r, 'reason')}',
            ),
        ];
        break;
      case 8:
        body = [
          action(
            'Adjuntar documento privado',
            () => uploadWorkerDocument(worker),
          ),
          if (docs.isEmpty)
            empty('No hay documentos. PDF, JPG o PNG de hasta 10 MB.'),
          for (final d in docs)
            Card(
              child: ListTile(
                title: Text(val(d, 'title')),
                subtitle: Text(
                  '${documentKinds[d['kind']]} · ${val(d, 'document_on')}\n${val(d, 'file_name')} · ${val(d, 'notes')}',
                ),
                trailing: Wrap(
                  spacing: 0,
                  children: [
                    IconButton(
                      tooltip: 'Descargar',
                      onPressed: saving
                          ? null
                          : () => downloadWorkerDocument(d),
                      icon: const Icon(Icons.download_outlined),
                    ),
                    IconButton(
                      tooltip: 'Eliminar',
                      onPressed: saving ? null : () => deleteWorkerDocument(d),
                      icon: const Icon(Icons.delete_outline),
                    ),
                  ],
                ),
              ),
            ),
        ];
        break;
      case 10:
        body = workerPaymentHistory(worker, ps);
        break;
      case 9:
        body = [
          action(
            'Estado laboral para entregar',
            () => exportWorkerStatement(worker),
          ),
          const Text(
            'Resumen parametrizable por fechas para compartir con el trabajador.',
          ),
          action('Exportar expediente PDF / Excel', () => exportWorker(worker)),
          const Text(
            'Incluye asistencia, vacaciones, pagos, historial salarial, préstamos y referencias de documentación. No incluye los archivos privados adjuntos.',
          ),
        ];
        break;
    }
    return [
      Align(
        alignment: Alignment.centerLeft,
        child: TextButton.icon(
          onPressed: saving ? null : () => setState(() => workerId = null),
          icon: const Icon(Icons.arrow_back),
          label: const Text('Todos los trabajadores'),
        ),
      ),
      HrWorkerNavigation(
        selected: workerTab,
        enabled: !saving,
        onSelected: (value) {
          if (!saving && workerTab != value) {
            setState(() => workerTab = value);
          }
        },
      ),
      if (workerTab != 0)
        Card(
          child: Padding(
            padding: const EdgeInsets.all(14),
            child: workerHeader(worker),
          ),
        ),
      if (workerTab != 0)
        Padding(
          padding: const EdgeInsets.only(top: 8),
          child: Text(
            hrWorkerSections[workerTab].label,
            style: Theme.of(context).textTheme.headlineSmall,
          ),
        ),
      ...body,
    ];
  }

  Widget paymentCard(HrRow p) => Card(
    child: Padding(
      padding: const EdgeInsets.all(14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            '${paymentKinds[p['kind']]} · ${employeeName(p['employee_id'])}',
            style: Theme.of(context).textTheme.titleMedium,
          ),
          Text(
            '${val(p, 'period_start')} — ${val(p, 'period_end')} · ${states[p['status']]}',
          ),
          const SizedBox(height: 8),
          Text(
            'Neto: ${amount(p['net_amount'], val(p, 'currency'))}',
            style: Theme.of(context).textTheme.titleLarge,
          ),
          Text('Bruto: ${amount(p['gross_amount'], val(p, 'currency'))}'),
          for (final detail in hrBenefitDetails(p))
            Text(
              '${paymentKinds[detail['kind']]}: ${amount(detail['amount'], val(p, 'currency'))} · ${detail['period_start']} a ${detail['period_end']}${number(detail['advance']) > 0 ? ' · Anticipo sobre cuota programada: ${amount(detail['advance'], val(p, 'currency'))}' : ''}',
            ),

          Text(
            'Extras: ${amount(p['overtime_amount'], val(p, 'currency'))} · Feriados: ${amount(p['holiday_amount'], val(p, 'currency'))}',
          ),
          if (p['kind'] == 'payroll' && p['holiday_detail'] is List)
            for (final raw in (p['holiday_detail'] as List))
              if (raw is Map && number(raw['days']) > 0)
                Text(
                  'Feriado: ${raw['date'] ?? 'Manual'} · ${raw['name'] ?? ''} · ${number(raw['days']).toStringAsFixed(2)} día(s) ×${raw['factor']}${raw['requires_review'] == true ? ' · Revisar' : ''}',
                ),
          if (number(p['inss_employee']) > 0 ||
              number(p['ir_amount']) > 0 ||
              number(p['loan_deduction']) > 0 ||
              number(p['deductions']) > 0)
            Text(
              'Total de deducciones: ${amount(number(p['inss_employee']) + number(p['ir_amount']) + number(p['loan_deduction']) + number(p['deductions']), val(p, 'currency'))}',
            ),
          ExpansionTile(
            tilePadding: EdgeInsets.zero,
            childrenPadding: EdgeInsets.zero,
            expandedCrossAxisAlignment: CrossAxisAlignment.start,
            title: const Text('Desglose de aportes y deducciones'),
            children: [
              Text(
                'INSS laboral: ${amount(p['inss_employee'], val(p, 'currency'))} · IR: ${amount(p['ir_amount'], val(p, 'currency'))}',
              ),
              Text(
                'IR: ${p['ir_method'] == 'projection' ? 'Proyección revisable' : 'Manual'} · Cuota de préstamo: ${amount(p['loan_deduction'], val(p, 'currency'))}',
              ),
              Text(
                'INATEC estimado: ${amount(p['inatec_amount'], val(p, 'currency'))} · Costo empresa: ${amount(number(p['gross_amount']) + number(p['inss_employer']) + number(p['inatec_amount']), val(p, 'currency'))}',
              ),
              Text(
                'Otras deducciones: ${amount(p['deductions'], val(p, 'currency'))}',
              ),
              Text(
                'INSS patronal estimado: ${amount(p['inss_employer'], val(p, 'currency'))}',
              ),
            ],
          ),
          if (number(p['vacation_days_paid']) > 0)
            Text(
              'Días de vacaciones liquidados: ${val(p, 'vacation_days_paid')}',
            ),
          if (p['automation_origin'] != null)
            Text(
              p['automation_origin'] == 'scheduled_record'
                  ? 'Registro contable automático por programación'
                  : 'Borrador automático',
            ),
          if (p['paid_on'] != null) Text('Pago: ${val(p, 'paid_on')}'),
          if (p['notes'] != null) Text(val(p, 'notes')),
          if (p['void_reason'] != null)
            Text('Anulación: ${val(p, 'void_reason')}'),
          Wrap(
            spacing: 8,
            children: [
              if (p['status'] == 'draft')
                FilledButton(
                  onPressed: saving ? null : () => pay(p),
                  child: const Text('Confirmar pago'),
                ),
              if (p['status'] == 'paid')
                OutlinedButton.icon(
                  onPressed: saving ? null : () => exportHr(receipt: p),
                  icon: const Icon(Icons.picture_as_pdf_outlined),
                  label: const Text('Comprobante'),
                ),
              if (p['status'] != 'void')
                TextButton(
                  onPressed: saving ? null : () => voidPayment(p),
                  child: const Text('Anular'),
                ),
            ],
          ),
        ],
      ),
    ),
  );

  Future<void> configureAutomation() async {
    final company = companyId;
    if (company == null) return;
    final a = automationSettings;
    List<HrRow> accounts = [], categories = [];
    try {
      accounts = List<HrRow>.from(
        await supabase
            .from('accounts')
            .select('id,name,currency')
            .eq('user_id', uid)
            .eq('is_active', true)
            .order('name'),
      );
      categories = List<HrRow>.from(
        await supabase
            .from('categories')
            .select('id,name')
            .eq('user_id', uid)
            .eq('is_active', true)
            .eq('category_type', 'expense')
            .order('name'),
      );
    } catch (e) {
      if (mounted) message('No se pudieron cargar las cuentas: $e');
      return;
    }
    if (!mounted) return;
    Map<String, String> accountOptions(String currency) => {
      'none': 'Sin cuenta',
      for (final r in accounts.where((r) => r['currency'] == currency))
        val(r, 'id'): val(r, 'name'),
    };
    final d = await form(
      'Automatización de Recursos Humanos',
      [
        HrField(
          'enabled',
          'Habilitar procesos',
          val(a, 'enabled', 'false'),
          options: const {'true': 'Sí', 'false': 'No'},
          boolean: true,
        ),
        HrField(
          'run_on_open',
          'Procesar al entrar al módulo',
          val(a, 'run_on_open', 'true'),
          options: const {'true': 'Sí', 'false': 'No'},
          boolean: true,
        ),
        HrField(
          'background_enabled',
          'Procesar con la app cerrada (requiere Cron)',
          val(a, 'background_enabled', 'false'),
          options: const {'true': 'Sí', 'false': 'No'},
          boolean: true,
        ),
        HrField(
          'starts_on',
          'Automatizar desde',
          val(a, 'starts_on', today),
          date: true,
        ),
        HrField(
          'weekdays',
          'Días laborables (1=Lun, 7=Dom, separados por coma)',
          (a?['weekdays'] as List?)?.join(',') ?? '1,2,3,4,5',
        ),
        HrField(
          'attendance_mode',
          'Asistencias',
          val(a, 'attendance_mode', 'manual'),
          options: const {
            'manual': 'Registrar manualmente',
            'assume': 'Generar asistencia esperada automáticamente',
          },
        ),
        HrField(
          'rest_mode',
          'Descansos semanales y feriados remunerados',
          val(a, 'rest_mode', 'auto'),
          options: const {
            'auto': 'Contabilizar automáticamente según calendario',
            'manual': 'Confirmar descansos individualmente',
          },
        ),
        HrField(
          'absence_mode',
          'Ausencias',
          val(a, 'absence_mode', 'manual'),
          options: const {
            'manual': 'Registrar manualmente',
            'suggest': 'Sugerir ausencia si falta marcación',
          },
        ),
        HrField(
          'vacation_mode',
          'Descuento de vacaciones concedidas',
          val(a, 'vacation_mode', 'manual'),
          options: const {
            'manual': 'Confirmar individualmente',
            'planned': 'Confirmar programación al terminar el día',
            'company':
                'Confirmar programación y asuetos a cuenta de vacaciones',
          },
        ),
        HrField(
          'pay_mode',
          'Nómina ordinaria',
          val(a, 'pay_mode', 'manual'),
          options: const {
            'manual': 'Preparar y pagar manualmente',
            'draft': 'Generar borradores automáticamente',
            'record': 'Registrar pagos recurrentes externos autorizados',
          },
        ),
        HrField(
          'monthly_cycle_day',
          'Día fijo de pago mensual (opcional, 1–31)',
          val(a, 'monthly_cycle_day'),
          numeric: true,
          decimals: 0,
          required: false,
        ),
        HrField(
          'pay_delay',
          'Días después del cierre para preparar/pagar (1–15)',
          val(a, 'pay_delay', '1'),
          numeric: true,
          decimals: 0,
        ),
        HrField(
          'pay_anchor',
          'Inicio del ciclo semanal/catorcenal',
          val(a, 'pay_anchor', today),
          date: true,
        ),
        HrField(
          'apply_inss',
          'Aplicar INSS por defecto en nómina',
          val(a, 'apply_inss', 'true'),
          options: const {'true': 'Sí', 'false': 'No'},
          boolean: true,
        ),
        HrField(
          'apply_inatec',
          'Aplicar INATEC por defecto en nómina',
          val(a, 'apply_inatec', 'true'),
          options: const {'true': 'Sí', 'false': 'No'},
          boolean: true,
        ),
        HrField(
          'usd_fx',
          'Tipo de cambio C\$ por USD para IR (opcional)',
          val(a, 'usd_fx'),
          numeric: true,
          decimals: 6,
          required: false,
        ),
        HrField(
          'account_nio',
          'Cuenta de pagos automáticos NIO',
          val(a, 'account_nio', 'none'),
          options: accountOptions('NIO'),
        ),
        HrField(
          'account_usd',
          'Cuenta de pagos automáticos USD',
          val(a, 'account_usd', 'none'),
          options: accountOptions('USD'),
        ),
        HrField(
          'category_id',
          'Categoría de gasto',
          val(a, 'category_id', 'none'),
          options: {
            'none': 'Sin categoría',
            for (final r in categories) val(r, 'id'): val(r, 'name'),
          },
        ),
        HrField(
          'external_paid_authorized',
          'Autorizo registrar desembolsos que mi negocio paga externamente en la fecha recurrente',
          val(a, 'external_paid_authorized', 'false'),
          options: const {
            'false': 'No; solo borradores',
            'true': 'Sí, autorización recurrente',
          },
          boolean: true,
        ),
      ],
      info:
          'Las vacaciones acumulan automáticamente 2.5 días por mes completo como mínimo. Los feriados nacionales no descuentan. Las asistencias esperadas y ausencias sugeridas son provisionales. El registro de pago autorizado solo registra contabilidad, no transfiere dinero; se limita a nóminas ordinarias sin incidencias que requieran revisión, y a la fecha exacta programada. Los períodos parciales, cambios salariales, préstamos y ausencias requieren revisión manual.',
    );
    if (d == null || !mounted) return;
    final days = hrParseWeekdays(val(d, 'weekdays'));
    if (days == null ||
        (d['monthly_cycle_day'] != null &&
            (number(d['monthly_cycle_day']) < 1 ||
                number(d['monthly_cycle_day']) > 31)) ||
        number(d['pay_delay']) < 1 ||
        number(d['pay_delay']) > 15 ||
        d['usd_fx'] != null && number(d['usd_fx']) <= 0) {
      message('Verifica días laborables, plazo de pago y tipo de cambio.');
      return;
    }
    if (d['attendance_mode'] == 'assume' && d['absence_mode'] == 'suggest') {
      message(
        'No es posible presumir asistencia y ausencia a la vez. Elige una de las dos modalidades automáticas.',
      );
      return;
    }
    for (final key in ['account_nio', 'account_usd', 'category_id'])
      if (d[key] == 'none') d[key] = null;
    if (d['pay_mode'] == 'record') {
      if (d['external_paid_authorized'] != true ||
          (d['account_nio'] == null && d['account_usd'] == null)) {
        message(
          'Para el registro automático autoriza los desembolsos externos y selecciona una cuenta.',
        );
        return;
      }
      final ok = await showDialog<bool>(
        context: context,
        builder: (ctx) => AlertDialog(
          title: const Text('Autorizar registro contable automático'),
          content: const Text(
            'Esto creará egresos recurrentes únicamente cuando el proceso cumpla las condiciones de nómina ordinaria y se ejecute en la fecha prevista. Actívalo solo si el negocio realiza esos pagos por fuera de Mi Billete. No envía dinero al banco. Si no tienes esa certeza, selecciona borradores.',
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx, false),
              child: const Text('Cancelar'),
            ),
            FilledButton(
              onPressed: () => Navigator.pop(ctx, true),
              child: const Text('Autorizar'),
            ),
          ],
        ),
      );
      if (ok != true || !mounted) return;
    } else {
      d['external_paid_authorized'] = false;
    }
    d['monthly_cycle_day'] = d['monthly_cycle_day'] == null
        ? null
        : number(d['monthly_cycle_day']).toInt();
    d['weekdays'] = days;
    d['pay_delay'] = number(d['pay_delay']).toInt();
    final owner = uid;
    await run(() async {
      if (a == null) {
        await supabase.from('hr_automation_settings').insert({
          ...d,
          'company_id': company,
          'user_id': owner,
        });
      } else {
        await supabase
            .from('hr_automation_settings')
            .update(d)
            .eq('company_id', company)
            .eq('user_id', owner);
      }
    });
  }

  Future<void> executeAutomation() async {
    final company = companyId;
    if (company == null) return;
    if (automationSettings?['enabled'] != true) {
      message('Primero habilita la automatización en configuración.');
      return;
    }
    await run(() async {
      await supabase.rpc('hr_run_automation', params: {'p_company': company});
    });
  }

  List<Widget> automationContent() {
    final a = automationSettings;
    final raw = a?['last_result'];
    final result = raw is Map ? raw : <String, dynamic>{};
    return [
      Card(
        child: Padding(
          padding: const EdgeInsets.all(14),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'Automatización',
                style: Theme.of(context).textTheme.titleMedium,
              ),
              Text(a?['enabled'] == true ? 'Habilitada' : 'Deshabilitada'),
              const Text(
                'Vacaciones: 2.5 días/mes completo, proporcionales; los feriados nacionales no descuentan.',
              ),
              Text(
                'Asistencia: ${a?['attendance_mode'] == 'assume' ? 'Esperada automática' : 'Manual'} · Ausencia: ${a?['absence_mode'] == 'suggest' ? 'Sugerida automática' : 'Manual'}',
              ),
              Text(
                'Descansos y feriados: ${a?['rest_mode'] == 'auto' ? 'Cálculo automático' : 'Confirmación manual'}',
              ),
              Text(
                'Vacaciones otorgadas: ${a?['vacation_mode'] == 'planned'
                    ? 'Programación automática'
                    : a?['vacation_mode'] == 'company'
                    ? 'Programación y asuetos concedidos'
                    : 'Confirmación manual'}',
              ),
              Text(
                'Nómina: ${a?['pay_mode'] == 'record'
                    ? 'Registro externo autorizado'
                    : a?['pay_mode'] == 'draft'
                    ? 'Borrador automático'
                    : 'Manual'}',
              ),
              Text(
                'Al abrir: ${a?['run_on_open'] == false ? 'No' : 'Sí'} · En segundo plano: ${a?['background_enabled'] == true ? 'Solicitado (requiere Cron)' : 'No'}',
              ),
              if (a?['last_run_on'] != null)
                Text('Procesado hasta ${a?['last_run_on']}'),
              if (result['status'] == 'ok')
                Text(
                  'Último lote · Asistencias ${result['attendance']} · Ausencias ${result['absence']} · Vacaciones ${result['vacations']} · Borradores ${result['drafts']} · Pagos registrados ${result['posted']} · Revisiones ${result['reviews']}',
                ),
              if (result['more'] == true)
                const Text('Quedan fechas por procesar. Ejecuta otro lote.'),
              if (automationError != null)
                Text(
                  automationError!,
                  style: TextStyle(color: Theme.of(context).colorScheme.error),
                ),
              Wrap(
                spacing: 8,
                runSpacing: 6,
                children: [
                  FilledButton.icon(
                    onPressed: saving ? null : configureAutomation,
                    icon: const Icon(Icons.settings_outlined),
                    label: const Text('Parametrizar'),
                  ),
                  OutlinedButton.icon(
                    onPressed: saving || a?['enabled'] != true
                        ? null
                        : executeAutomation,
                    icon: const Icon(Icons.play_arrow),
                    label: const Text('Ejecutar ahora'),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
      if (automationReviews.isNotEmpty)
        const Text('Incidencias de automatización (últimas 50)'),
      for (final r in automationReviews)
        tile(
          '${val(r, 'review_on')} · ${val(r, 'rule')} · ${r['employee_id'] == null ? 'Empresa' : employeeName(r['employee_id'])}',
          val(r, 'detail'),
        ),
    ];
  }

  List<Widget> content() {
    switch (section) {
      case 0:
        return summary();
      case 1:
        if (selectedWorker != null) return workerContent(selectedWorker!);
        return [
          action('Nuevo trabajador', () => employee()),
          OutlinedButton.icon(
            onPressed: saving ? null : salaryHistory,
            icon: const Icon(Icons.history),
            label: const Text('Historial salarial'),
          ),
          TextFormField(
            initialValue: workerSearch,
            decoration: const InputDecoration(
              labelText: 'Buscar trabajador',
              prefixIcon: Icon(Icons.search),
            ),
            onChanged: (v) =>
                setState(() => workerSearch = v.trim().toLowerCase()),
          ),
          if (employees.isEmpty) empty('Sin trabajadores registrados.'),
          for (final e in employees.where(
            (e) =>
                '${val(e, 'full_name')} ${val(e, 'job_title')} ${val(e, 'branch')}'
                    .toLowerCase()
                    .contains(workerSearch),
          ))
            tile(
              val(e, 'full_name'),
              '${val(e, 'job_title', 'Sin cargo')} · ${val(e, 'branch', 'Sin sucursal')}\n${amount(e['monthly_salary'], val(e, 'currency'))} / mes · Ingreso ${val(e, 'hired_on')}${e['ended_on'] == null ? '' : ' · Salida ${val(e, 'ended_on')}'}',
              trailing: const Icon(Icons.chevron_right),
              onTap: () => openWorker(e),
            ),
        ];
      case 2:
        return [
          action('Preparar pago', newPayment),
          OutlinedButton.icon(
            onPressed: saving ? null : bulkPay,
            icon: const Icon(Icons.payments_outlined),
            label: const Text('Confirmar pagos masivos'),
          ),
          const Text(
            'Los borradores no afectan el saldo. Revisa las prestaciones, retenciones y montos antes de confirmar.',
          ),
          if (payments.isEmpty) empty('Sin nóminas ni pagos registrados.'),
          for (final p in payments) paymentCard(p),
        ];
      case 3:
        return [
          action('Registrar incidencia', () => event()),
          action('Asistencia masiva', () => attendanceClock()),
          OutlinedButton(
            onPressed: saving ? null : configureAutomation,
            child: const Text('Parametrizar automatización'),
          ),
          const Text(
            'Control de asistencia, vacaciones y permisos. Registra las horas de asistencia reales: si coinciden con un feriado remunerado del trabajador se detectan automáticamente sin crear otra incidencia. Los préstamos nuevos se registran en su sección propia. Revisa las incidencias al preparar la nómina.',
          ),
          if (events.isEmpty) empty('Sin incidencias.'),
          for (final r in events)
            tile(
              '${employeeName(r['employee_id'])} · ${eventKinds[r['kind']]}${eventHolidayLabel(r)}',
              '${val(r, 'event_on')} · ${val(r, 'quantity')}\n${val(r, 'notes')}',
              trailing: const Icon(Icons.edit_outlined),
              onTap: () => event(r),
            ),
        ];
      case 4:
        return [
          action('Generar feriados del año', generateHolidays),
          OutlinedButton.icon(
            onPressed: saving ? null : () => holiday(),
            icon: const Icon(Icons.add),
            label: const Text('Nuevo feriado o asueto'),
          ),
          tile(
            'Ubicación del calendario',
            hrCompanyLocation(company) +
                (hrCompanyIsNicaragua(company) &&
                        (val(company, 'location_municipality').isEmpty)
                    ? '\nConfigura el municipio para reconocer asuetos locales.'
                    : ''),
            onTap: () => editCompany(company),
            trailing: const Icon(Icons.edit_location_alt_outlined),
          ),
          const Text(
            'Los feriados legales de Nicaragua se reconocen por ubicación sin importarlos. Los asuetos opcionales requieren registro y confirmación.',
          ),
          HrCalendar(
            month: calendarMonth,
            selectedDay: calendarDay,
            rows: hrCalendarRows(
              calendarMonth.year,
              holidays,
              company: company,
            ),
            disabled: saving,
            onMonth: (date) => setState(() {
              calendarMonth = DateTime(date.year, date.month);
              calendarDay = calendarMonth;
            }),
            onDay: (date) => setState(() {
              calendarMonth = DateTime(date.year, date.month);
              calendarDay = date;
            }),
            onRow: holiday,
            onAdd: (date) => holiday({
              'calendar_reference': true,
              'holiday_on': hrDate(date),
              'holiday_type': 'special',
            }),
            onConfirm: confirmHolidayVacation,
          ),
        ];
      case 6:
        return [...benefitPlanContent(), ...benefitContent()];
      case 7:
        return loanContent();
      case 9:
        return closureContent();
      case 8:
        return [
          action('Exportar nómina PDF / Excel', () => exportHr()),
          const Text(
            'Los totales se calculan por moneda y solo para pagos confirmados. Los comprobantes individuales están en cada pago.',
          ),
        ];
      default:
        return [
          action('Nueva empresa', () => editCompany()),
          if (company != null)
            OutlinedButton.icon(
              onPressed: saving ? null : () => editCompany(company),
              icon: const Icon(Icons.edit_outlined),
              label: const Text('Editar empresa seleccionada'),
            ),
          if (company != null)
            tile(
              'País, departamento y municipio',
              hrCompanyLocation(company),
              onTap: () => editCompany(company),
              trailing: const Icon(Icons.edit_location_alt_outlined),
            ),
          ...automationContent(),
          action('Nueva política', policy),
          const Text(
            'Las políticas tienen fecha de vigencia y se guardan en cada borrador. Crea una versión para cambiar valores.',
          ),
          if (policies.isEmpty)
            empty('Configura los parámetros antes de preparar pagos.'),
          for (final p in policies)
            tile(
              'Vigencia: ${val(p, 'effective_on')}',
              '${frequencies[p['pay_frequency']]} · Jornada ${val(p, 'daily_hours')} h\nVacaciones: ${(number(p['vacation_days_year']) < 30 ? 30 : number(p['vacation_days_year'])) / 12} días/mes · Extra ×${val(p, 'overtime_factor')} · Feriado ×${val(p, 'holiday_factor')}\nINSS: ${val(p, 'employee_inss_pct')}% laboral / ${val(p, 'employer_inss_pct')}% patronal · INATEC ${val(p, 'inatec_pct')}%\nAguinaldo: ${val(p, 'annual_bonus_months')} mes(es) · Anualidad: ${val(p, 'seniority_months_per_year')} mes(es)/año\n${val(p, 'notes')}',
            ),
        ];
    }
  }

  void selectHrSection(int value) {
    if (saving) return;
    setState(() {
      section = value;
      workerId = null;
    });
  }

  Widget hrMenu({required bool drawer, required VoidCallback close}) =>
      HrNavigation(
        section: section,
        expanded: drawer || menuExpanded,
        enabled: !saving && !loading && error == null && companies.isNotEmpty,
        drawer: drawer,
        onToggle: close,
        onSection: (value) {
          if (drawer) close();
          selectHrSection(value);
        },
      );

  Widget hrBody() {
    if (loading) return const Center(child: CircularProgressIndicator());
    if (error != null) {
      return Center(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(20),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Text(
                'No se pudieron cargar los datos de Recursos Humanos. Revisa el detalle del error e inténtalo nuevamente.',
              ),
              Text(error!, textAlign: TextAlign.center),
              TextButton(onPressed: load, child: const Text('Reintentar')),
            ],
          ),
        ),
      );
    }
    return PageFrame(
      maxWidth: 1280,
      child: ListView(
        key: ValueKey('hr/$companyId/$section/$workerId/$workerTab'),
        padding: EdgeInsets.all(pageGutter(context)),
        children: [
          if (saving) const LinearProgressIndicator(),
          if (companies.isEmpty) ...[
            const Text(
              'Crea una empresa para configurar sus trabajadores y prestaciones.',
            ),
            const SizedBox(height: 12),
            action('Crear empresa', () => editCompany()),
          ] else ...[
            DropdownButtonFormField<String>(
              key: ValueKey(companyId),
              initialValue: companyId,
              isExpanded: true,
              decoration: const InputDecoration(labelText: 'Empresa'),
              items: [
                for (final c in companies)
                  DropdownMenuItem(
                    value: val(c, 'id'),
                    child: Text(
                      '${val(c, 'name')}${c['active'] == false ? ' (inactiva)' : ''}',
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
              ],
              onChanged: saving
                  ? null
                  : (v) {
                      if (v != null && v != companyId) {
                        setState(() {
                          companyId = v;
                          workerId = null;
                          workerSearch = '';
                        });
                        load();
                      }
                    },
            ),
            const SizedBox(height: 16),
            if (selectedWorker == null) ...[
              Text(
                hrSections[section].label,
                style: Theme.of(context).textTheme.headlineSmall,
              ),
              const SizedBox(height: 12),
            ],
            for (final w in content())
              Padding(padding: const EdgeInsets.only(bottom: 8), child: w),
          ],
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final media = MediaQuery.of(context);
    final wide = hrUseSidebar(
      media.size.width,
      media.textScaler.scale(16) / 16,
    );
    final workerOpen = selectedWorker != null;
    void goBack() {
      if (workerOpen) {
        setState(() => workerId = null);
      } else {
        Navigator.maybePop(context);
      }
    }

    return Scaffold(
      drawer: wide
          ? null
          : Drawer(
              width: (media.size.width - 48).clamp(0.0, 320.0),
              child: Builder(
                builder: (drawerContext) => hrMenu(
                  drawer: true,
                  close: () => Navigator.pop(drawerContext),
                ),
              ),
            ),
      appBar: responsiveAppBar(
        context,
        title: Text(
          workerOpen ? 'Expediente del trabajador' : 'Recursos Humanos',
        ),
        leading: wide
            ? BackButton(onPressed: goBack)
            : Builder(
                builder: (ctx) => IconButton(
                  tooltip: 'Abrir menú de RRHH',
                  icon: const Icon(Icons.menu),
                  onPressed: () => Scaffold.of(ctx).openDrawer(),
                ),
              ),
        actions: [
          if (!wide)
            IconButton(
              tooltip: workerOpen
                  ? 'Volver a trabajadores'
                  : 'Salir de Recursos Humanos',
              onPressed: saving ? null : goBack,
              icon: const Icon(Icons.arrow_back),
            ),
          IconButton(
            onPressed: loading || saving ? null : load,
            icon: const Icon(Icons.refresh),
            tooltip: 'Actualizar',
          ),
        ],
      ),
      body: wide
          ? Row(
              children: [
                SizedBox(
                  width: menuExpanded ? 262 : 64,
                  child: hrMenu(
                    drawer: false,
                    close: () => setState(() => menuExpanded = !menuExpanded),
                  ),
                ),
                const VerticalDivider(width: 1),
                Expanded(child: hrBody()),
              ],
            )
          : hrBody(),
    );
  }
}

/// Campos de empresa y ubicación guardados juntos.
List<HrField> hrCompanyFields(HrRow? r) {
  final ni = val(r, 'country_code', 'NI') == 'NI';
  return [
    HrField('name', 'Nombre comercial', val(r, 'name')),
    HrField(
      'country_code',
      'País',
      val(r, 'country_code', 'NI'),
      options: hrCountries,
    ),
    HrField(
      'country_name',
      'Nombre del país',
      val(r, 'country_name'),
      visibleWhen: (choices) => choices['country_code'] == 'OT',
      resetOn: 'country_code',
    ),
    HrField(
      'location_department',
      'Departamento / región',
      ni ? val(r, 'location_department') : '',
      required: false,
      options: {
        '': 'Sin definir',
        for (final x in hrNicaraguaDepartments) x: x,
      },
      visibleWhen: (choices) => choices['country_code'] == 'NI',
      resetOn: 'country_code',
    ),
    HrField(
      'location_region',
      'Departamento / región',
      ni ? '' : val(r, 'location_department'),
      required: false,
      visibleWhen: (choices) => choices['country_code'] != 'NI',
      resetOn: 'country_code',
    ),
    HrField(
      'location_municipality',
      'Municipio / ciudad',
      val(r, 'location_municipality'),
      required: false,
      resetOn: 'country_code',
    ),
    HrField(
      'legal_id',
      'RUC / identificación',
      val(r, 'legal_id'),
      required: false,
    ),
    HrField('notes', 'Observaciones', val(r, 'notes'), required: false),
    HrField(
      'active',
      'Estado',
      val(r, 'active', 'true'),
      options: const {'true': 'Activa', 'false': 'Inactiva'},
      boolean: true,
    ),
  ];
}

class HrField {
  const HrField(
    this.key,
    this.label,
    this.initial, {
    this.required = true,
    this.numeric = false,
    this.signed = false,
    this.date = false,
    this.boolean = false,
    this.decimals = 3,
    this.options,
    this.visibleWhen,
    this.resetOn,
    this.advanced = false,
  });
  final bool advanced;
  final String key, label, initial;
  final bool required, numeric, signed, date, boolean;
  final int decimals;
  final Map<String, String>? options;
  final bool Function(Map<String, String>)? visibleWhen;
  final String? resetOn;
}

class HrForm extends StatefulWidget {
  const HrForm({
    super.key,
    required this.title,
    required this.fields,
    this.info,
    this.advancedInfo,
  });
  final String title;
  final List<HrField> fields;
  final String? info, advancedInfo;
  @override
  State<HrForm> createState() => _HrFormState();
}

class _HrFormState extends State<HrForm> {
  final key = GlobalKey<FormState>();
  bool advancedOpen = false;
  late final Map<String, TextEditingController> controllers;
  late final Map<String, String> choices;
  @override
  void initState() {
    super.initState();
    controllers = {
      for (final f in widget.fields)
        if (f.options == null) f.key: TextEditingController(text: f.initial),
    };
    choices = {
      for (final f in widget.fields)
        if (f.options != null)
          f.key: f.options!.containsKey(f.initial)
              ? f.initial
              : f.options!.keys.first,
    };
  }

  @override
  void dispose() {
    for (final c in controllers.values) c.dispose();
    super.dispose();
  }

  String? validate(HrField f, String? raw) {
    final v = (raw ?? '').trim();
    if (v.isEmpty) return f.required ? 'Campo obligatorio' : null;
    if (f.numeric) {
      final n = double.tryParse(v.replaceAll(',', '.'));
      if (n == null ||
          !n.isFinite ||
          (!f.signed && n < 0) ||
          n.abs() > 1000000000)
        return 'Número inválido';
      if (!RegExp(
        f.decimals == 0
            ? r'^-?\d+$'
            : r'^-?\d+([.,]\d{1,' + f.decimals.toString() + r'})?$',
      ).hasMatch(v))
        return 'Usa hasta ${f.decimals} decimales';
    }
    if (f.date) {
      final d = DateTime.tryParse(v);
      if (d == null || hrDate(d) != v || d.year < 1900 || d.year > 2100)
        return 'Usa AAAA-MM-DD';
    }
    return null;
  }

  bool isVisible(HrField f) => f.visibleWhen?.call(choices) ?? true;

  void changeChoice(HrField field, String value) {
    if (choices[field.key] == value) return;
    setState(() {
      choices[field.key] = value;
      for (final dependent in widget.fields.where(
        (f) => f.resetOn == field.key,
      )) {
        if (dependent.options != null) {
          choices[dependent.key] = dependent.options!.keys.first;
        } else {
          controllers[dependent.key]!.clear();
        }
      }
    });
  }

  void submit() {
    if (!key.currentState!.validate()) {
      if (!advancedOpen && widget.fields.any((f) => f.advanced)) {
        setState(() => advancedOpen = true);
      }
      return;
    }
    final result = <String, dynamic>{};
    for (final f in widget.fields.where(isVisible)) {
      final v = (choices[f.key] ?? controllers[f.key]!.text).trim();
      result[f.key] = v.isEmpty
          ? null
          : f.boolean
          ? v == 'true'
          : f.numeric
          ? double.parse(v.replaceAll(',', '.'))
          : v;
    }
    Navigator.pop(context, result);
  }

  Future<void> pick(HrField f) async {
    final c = controllers[f.key]!;
    final raw = DateTime.tryParse(c.text) ?? DateTime.now();
    final selected = await showDatePicker(
      context: context,
      initialDate: raw.year >= 1900 && raw.year <= 2100 ? raw : DateTime.now(),
      firstDate: DateTime(1900),
      lastDate: DateTime(2100, 12, 31),
    );
    if (mounted && selected != null) c.text = hrDate(selected);
  }

  @override
  Widget build(BuildContext context) {
    final media = MediaQuery.of(context);
    final compact = media.size.width < 600 || media.size.height < 480;
    Widget field(HrField f) => Padding(
      key: ValueKey((f.key, f.resetOn == null ? null : choices[f.resetOn])),
      padding: const EdgeInsets.only(bottom: 12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (compact)
            Padding(
              padding: const EdgeInsets.only(bottom: 5),
              child: Text(
                f.label,
                style: Theme.of(context).textTheme.labelLarge,
              ),
            ),
          f.options != null
              ? DropdownButtonFormField<String>(
                  initialValue: choices[f.key],
                  isExpanded: true,
                  decoration: InputDecoration(
                    labelText: compact ? null : f.label,
                    helperMaxLines: 3,
                    errorMaxLines: 3,
                  ),
                  itemHeight: null,
                  items: [
                    for (final e in f.options!.entries)
                      DropdownMenuItem(
                        value: e.key,
                        child: Text(
                          e.value,
                          maxLines: 3,
                          softWrap: true,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                  ],
                  onChanged: (v) {
                    if (v != null) changeChoice(f, v);
                  },
                )
              : TextFormField(
                  controller: controllers[f.key],
                  validator: (v) => validate(f, v),
                  keyboardType: f.numeric
                      ? TextInputType.numberWithOptions(
                          decimal: true,
                          signed: f.signed,
                        )
                      : f.date
                      ? TextInputType.datetime
                      : TextInputType.text,
                  decoration: InputDecoration(
                    labelText: compact ? null : f.label,
                    errorMaxLines: 3,
                    hintText: f.date ? 'AAAA-MM-DD' : null,
                    suffixIcon: f.date
                        ? IconButton(
                            onPressed: () => pick(f),
                            icon: const Icon(Icons.calendar_today_outlined),
                          )
                        : null,
                  ),
                ),
        ],
      ),
    );
    final fields = Form(
      key: key,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        mainAxisSize: MainAxisSize.min,
        children: [
          if (widget.info != null)
            Padding(
              padding: const EdgeInsets.only(bottom: 14),
              child: Text(widget.info!),
            ),
          for (final f in widget.fields.where(
            (f) => isVisible(f) && !f.advanced,
          ))
            field(f),
          if (widget.fields.any((f) => f.advanced)) ...[
            OutlinedButton.icon(
              onPressed: () => setState(() => advancedOpen = !advancedOpen),
              icon: Icon(advancedOpen ? Icons.expand_less : Icons.expand_more),
              label: Text(
                advancedOpen
                    ? 'Ocultar opciones avanzadas'
                    : 'Opciones avanzadas de cálculo',
              ),
            ),
            Visibility(
              visible: advancedOpen,
              maintainState: true,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  if (widget.advancedInfo != null)
                    Padding(
                      padding: const EdgeInsets.symmetric(vertical: 10),
                      child: Text(widget.advancedInfo!),
                    ),
                  for (final f in widget.fields.where(
                    (f) => isVisible(f) && f.advanced,
                  ))
                    field(f),
                ],
              ),
            ),
          ],
        ],
      ),
    );
    final actions = [
      TextButton(
        onPressed: () => Navigator.pop(context),
        child: const Text('Cancelar'),
      ),
      FilledButton(onPressed: submit, child: const Text('Guardar')),
    ];
    if (compact) {
      return Dialog.fullscreen(
        child: Scaffold(
          appBar: AppBar(
            automaticallyImplyLeading: false,
            title: Text(
              widget.title,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
            ),
            leading: IconButton(
              tooltip: 'Cancelar',
              icon: const Icon(Icons.close),
              onPressed: () => Navigator.pop(context),
            ),
          ),
          body: SafeArea(
            top: false,
            child: SingleChildScrollView(
              padding: const EdgeInsets.all(16),
              child: fields,
            ),
          ),
          bottomNavigationBar: SafeArea(
            top: false,
            child: Padding(
              padding: const EdgeInsets.fromLTRB(16, 6, 16, 12),
              child: OverflowBar(
                alignment: MainAxisAlignment.end,
                spacing: 8,
                overflowSpacing: 8,
                children: actions,
              ),
            ),
          ),
        ),
      );
    }
    return AlertDialog(
      title: Text(widget.title),
      scrollable: true,
      content: SizedBox(width: 590, child: fields),
      actions: actions,
    );
  }
}
