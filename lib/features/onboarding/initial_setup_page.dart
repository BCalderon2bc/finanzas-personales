import '../../core/design_tokens.dart';
import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../../core/supabase_client.dart';
import '../../data/productivity_repository.dart'
    show productivityUser, checkProductivityUser;
import '../../widgets/responsive_app_bar.dart';
import '../accounts/accounts_page.dart';
import '../credit_cards/credit_cards_page.dart';
import '../debts/debts_page.dart';
import '../help/app_help.dart';
import 'setup_logic.dart';

class InitialSetupPage extends StatefulWidget {
  const InitialSetupPage({super.key});
  @override
  State<InitialSetupPage> createState() => _InitialSetupPageState();
}

class _InitialSetupPageState extends State<InitialSetupPage> {
  late final String owner;
  late SetupProgress progress;
  bool loading = true, saving = false, opening = false;
  Map<String, bool>? registered;
  String? error;
  String get key => 'initial_setup_v1_$owner';
  @override
  void initState() {
    super.initState();
    owner = productivityUser();
    progress = SetupProgress(date: DateUtils.dateOnly(DateTime.now()));
    initialize();
  }

  Future<void> initialize() async {
    try {
      final raw = await (await SharedPreferences.getInstance()).getString(key);
      checkProductivityUser(owner);
      if (raw != null) {
        final data = jsonDecode(raw);
        if (data is Map)
          progress = SetupProgress.fromJson(
            Map<String, dynamic>.from(data),
            DateTime.now(),
          );
      }
    } catch (_) {
      error =
          'No se pudo recuperar el avance local. Tus registros financieros se conservan.';
    }
    await refreshRecords();
    if (mounted) setState(() => loading = false);
  }

  Future<void> refreshRecords() async {
    try {
      checkProductivityUser(owner);
      final flags = await Future.wait([
        for (final table in ['accounts', 'credit_cards', 'debts'])
          supabase.from(table).select('id').eq('user_id', owner).limit(1),
      ]);
      checkProductivityUser(owner);
      if (mounted)
        setState(
          () => registered = {
            'accounts': flags[0].isNotEmpty,
            'credit_cards': flags[1].isNotEmpty,
            'debts': flags[2].isNotEmpty,
          },
        );
    } catch (_) {
      if (mounted) setState(() => registered = null);
    }
  }

  Future<void> persist(VoidCallback change) async {
    if (saving || loading || opening) return;
    final previous = progress.toJson();
    setState(() {
      saving = true;
      error = null;
      change();
    });
    try {
      checkProductivityUser(owner);
      final ok = await (await SharedPreferences.getInstance()).setString(
        key,
        jsonEncode(progress.toJson()),
      );
      checkProductivityUser(owner);
      if (!ok) throw StateError('No se guardó.');
    } catch (_) {
      if (mounted)
        setState(() {
          progress = SetupProgress.fromJson(previous, DateTime.now());
          error = 'No se pudo guardar el avance. Intenta de nuevo.';
        });
    } finally {
      if (mounted) setState(() => saving = false);
    }
  }

  Future<void> open(Widget page) async {
    if (opening || saving) return;
    setState(() => opening = true);
    try {
      checkProductivityUser(owner);
      await Navigator.push<void>(
        context,
        MaterialPageRoute(builder: (_) => page),
      );
      if (mounted) await refreshRecords();
    } catch (_) {
      if (mounted)
        setState(
          () => error =
              'No se pudo abrir el módulo. Revisa tu sesión e intenta de nuevo.',
        );
    } finally {
      if (mounted) setState(() => opening = false);
    }
  }

  Future<void> chooseDate() async {
    final value = await showDatePicker(
      context: context,
      initialDate: progress.date,
      firstDate: DateTime(2000),
      lastDate: DateTime.now(),
    );
    if (value != null &&
        mounted &&
        !DateUtils.isSameDay(value, progress.date)) {
      final confirmed = await showDialog<bool>(
        context: context,
        builder: (c) => AlertDialog(
          title: const Text('Cambiar el punto de partida'),
          content: const Text(
            'Se reinician las casillas de revisión del recorrido. No cambia ninguna cuenta, tarjeta, deuda ni movimiento.',
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(c, false),
              child: const Text('Cancelar'),
            ),
            FilledButton(
              onPressed: () => Navigator.pop(c, true),
              child: const Text('Cambiar'),
            ),
          ],
        ),
      );
      if (confirmed == true && mounted)
        await persist(() => progress.changeDate(value));
    }
  }

  String get date =>
      '${progress.date.day.toString().padLeft(2, '0')}/${progress.date.month.toString().padLeft(2, '0')}/${progress.date.year}';
  Widget paragraph(String text) => Padding(
    padding: const EdgeInsets.symmetric(vertical: AppSpace.sm),
    child: Text(
      text,
      style: const TextStyle(fontSize: AppType.body, height: 1.5),
    ),
  );
  Widget module(String table, String label, Widget page) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      if (registered == null)
        paragraph(
          'No se pudo comprobar si ya tienes registros. Abre el módulo y revísalo antes de agregar.',
        ),
      if (registered?[table] == true)
        paragraph(
          'Ya tienes registros en este módulo. Revísalos antes de crear otro; no necesitas volver a cargarlos.',
        ),
      OutlinedButton.icon(
        onPressed: saving || opening ? null : () => open(page),
        icon: const Icon(Icons.open_in_new),
        label: Text(label),
      ),
    ],
  );
  Widget contents() {
    switch (progress.step) {
      case 0:
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            paragraph(
              'Elige desde cuándo quieres comenzar a llevar el control. Usa los saldos reales de ese mismo día como punto de partida.',
            ),
            OutlinedButton.icon(
              onPressed: saving ? null : chooseDate,
              icon: const Icon(Icons.calendar_month_outlined),
              label: Text('Fecha de referencia: $date'),
            ),
            paragraph(
              'Esta fecha orienta el recorrido: no cambia las fechas ni limita los registros de la app. Al abrir un módulo, comprueba los datos antes de guardar.',
            ),
            paragraph(
              'Ejemplo: si ya tenías C\$400 en efectivo, registra C\$400 como saldo inicial. No lo registres además como ingreso. Si vas a reconstruir todo el historial, usa el saldo de antes de esos movimientos, no el saldo actual.',
            ),
          ],
        );
      case 1:
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            paragraph(
              'Crea una cuenta por cada banco, billetera o efectivo y moneda que quieras controlar. En Saldo inicial escribe lo que tenías en la fecha de referencia ($date).',
            ),
            paragraph(
              'El saldo inicial no es un ingreso. No crees un depósito para repetirlo. Si la cuenta ya tiene movimientos, revisa su saldo actual antes de cambiar el inicial: se volverán a sumar esos movimientos.',
            ),
            module(
              'accounts',
              'Abrir cuentas y efectivo',
              const AccountsPage(),
            ),
          ],
        );
      case 2:
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            paragraph(
              'Registra banco, terminación, límite compartido y fechas de corte/pago. La deuda inicial es lo que ya debías al comenzar; separa dólares y córdobas.',
            ),
            paragraph(
              'El límite de crédito no es dinero recibido ni ingreso. La deuda inicial no es una compra nueva. No vuelvas a registrar compras antiguas que ya están incluidas en ella.',
            ),
            paragraph(
              'Un corte organiza cuánto pagar; no es una deuda adicional. Al incorporar cuotas tasa cero, indica si ya están incluidas en la deuda para no duplicarlas.',
            ),
            module(
              'credit_cards',
              'Abrir tarjetas de crédito',
              const CreditCardsPage(),
            ),
          ],
        );
      case 3:
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            paragraph(
              'Para comenzar desde hoy con un préstamo anterior, registra el capital que queda por pagar. No incluyas intereses futuros como capital ni registres el desembolso antiguo como ingreso nuevo.',
            ),
            paragraph(
              'Si prefieres cargar el historial completo, registra el capital original y después sus pagos reales. Elige una sola forma: capital pendiente actual o capital original con su historial. No repitas pagos que ya descontaste del pendiente.',
            ),
            paragraph(
              'Registra los intereses, seguros y comisiones por separado cuando correspondan. Las cuotas programadas no son pagos realizados.',
            ),
            module('debts', 'Abrir préstamos por pagar', const DebtsPage()),
          ],
        );
      default:
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            paragraph(
              'Revisa los saldos con tus registros bancarios. Este recorrido confirma que revisaste la configuración; no certifica ni concilia automáticamente los importes.',
            ),
            for (int i = 0; i < 4; i++)
              ListTile(
                leading: Icon(
                  progress.reviewed.contains(i)
                      ? Icons.check_circle_outline
                      : Icons.radio_button_unchecked,
                ),
                title: Text(setupSteps[i]),
                trailing: TextButton(
                  onPressed: saving
                      ? null
                      : () => persist(() => progress.step = i),
                  child: const Text('Revisar'),
                ),
              ),
            paragraph(
              'Saldo inicial + entradas − salidas explica el saldo de una cuenta. Compras y pagos de tarjeta no son el mismo gasto; las transferencias entre tus cuentas no son ingresos nuevos.',
            ),
            if (progress.completed)
              const ListTile(
                leading: Icon(Icons.check_circle),
                title: Text('Configuración inicial revisada'),
                subtitle: Text(
                  'Puedes volver a los pasos cuando lo necesites.',
                ),
              ),
            FilledButton.icon(
              onPressed: !progress.ready || saving || progress.completed
                  ? null
                  : () => persist(() => progress.finish()),
              icon: const Icon(Icons.done_all),
              label: const Text('Finalizar revisión'),
            ),
          ],
        );
    }
  }

  @override
  Widget build(BuildContext context) => GuideScope(
    topic: 'initial_setup',
    ready: !loading,
    excludedTargets: {if (progress.step == 4) 'confirm'},
    child: Scaffold(
      appBar: responsiveAppBar(
        context,
        title: const GuideAnchor(
          id: 'title',
          child: Text('Configuración inicial'),
        ),
        actions: const [AppHelpButton(topic: 'initial_setup')],
      ),
      body: SafeArea(
        top: false,
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 850),
            child: loading
                ? const Center(child: CircularProgressIndicator())
                : ListView(
                    padding: const EdgeInsets.all(AppSpace.md),
                    children: [
                      GuideAnchor(
                        id: 'progress',
                        child: Card(
                          child: Padding(
                            padding: const EdgeInsets.all(AppSpace.md),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.stretch,
                              children: [
                                Text(
                                  'Paso ${progress.step + 1} de 5 · ${setupSteps[progress.step]}',
                                  style: const TextStyle(
                                    fontSize: AppType.section,
                                    fontWeight: FontWeight.w700,
                                  ),
                                ),
                                const SizedBox(height: AppSpace.md),
                                LinearProgressIndicator(
                                  value: progress.completed
                                      ? 1
                                      : progress.reviewed.length / 5,
                                ),
                                const SizedBox(height: AppSpace.sm),
                                const Text(
                                  'El avance se guarda por usuario en este dispositivo. Puedes salir y continuar después.',
                                ),
                              ],
                            ),
                          ),
                        ),
                      ),
                      if (error != null)
                        Padding(
                          padding: const EdgeInsets.all(AppSpace.md),
                          child: Text(error!),
                        ),
                      GuideAnchor(
                        id: 'instructions',
                        child: Card(
                          child: Padding(
                            padding: const EdgeInsets.all(AppSpace.lg),
                            child: contents(),
                          ),
                        ),
                      ),
                      if (progress.step < 4)
                        GuideAnchor(
                          id: 'confirm',
                          child: CheckboxListTile(
                            value: progress.reviewed.contains(progress.step),
                            onChanged: saving || opening
                                ? null
                                : (v) => persist(
                                    () => progress.review(
                                      progress.step,
                                      v == true,
                                    ),
                                  ),
                            title: Text(
                              progress.step == 0
                                  ? 'Entiendo el punto de partida y cómo evitar duplicados'
                                  : 'Ya revisé este módulo o no necesito registrarlo',
                            ),
                            subtitle: const Text(
                              'Abrir una pantalla no marca este paso automáticamente.',
                            ),
                          ),
                        ),
                      const SizedBox(height: AppSpace.md),
                      Wrap(
                        spacing: AppSpace.md,
                        runSpacing: AppSpace.sm,
                        children: [
                          if (progress.step > 0)
                            OutlinedButton(
                              onPressed: saving || opening
                                  ? null
                                  : () => persist(() => progress.step--),
                              child: const Text('Anterior'),
                            ),
                          if (progress.step < 4)
                            FilledButton(
                              onPressed:
                                  saving ||
                                      opening ||
                                      !progress.reviewed.contains(progress.step)
                                  ? null
                                  : () => persist(() => progress.step++),
                              child: const Text('Continuar'),
                            ),
                        ],
                      ),
                      if (saving) const LinearProgressIndicator(),
                      const SizedBox(height: AppSpace.lg),
                    ],
                  ),
          ),
        ),
      ),
    ),
  );
}
