import '../../core/design_tokens.dart';
import 'package:flutter/material.dart';
import '../../core/supabase_client.dart';
import '../../data/productivity_repository.dart';
import '../../data/exchange_rate.dart';
import '../../utils/money.dart';
import '../accounts/account_form_dialog.dart';
import '../dashboard/dashboard_page.dart';

class PersonalSetupGate extends StatefulWidget {
  const PersonalSetupGate({super.key});
  @override
  State<PersonalSetupGate> createState() => _PersonalSetupGateState();
}

class _PersonalSetupGateState extends State<PersonalSetupGate> {
  late Future<Map<String, dynamic>> status;
  @override
  void initState() {
    super.initState();
    status = read();
  }

  Future<Map<String, dynamic>> read() async {
    final uid = productivityUser();
    final result = await supabase.rpc('app_setup_status_v1');
    checkProductivityUser(uid);
    return Map<String, dynamic>.from(result as Map);
  }

  @override
  Widget build(BuildContext context) => FutureBuilder<Map<String, dynamic>>(
    future: status,
    builder: (context, snapshot) {
      if (snapshot.hasError)
        return Scaffold(
          body: Center(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                const Text('No se pudo comprobar la configuración.'),
                Text('${snapshot.error}'),
                TextButton(
                  onPressed: () => setState(() => status = read()),
                  child: const Text('Reintentar'),
                ),
                TextButton(
                  onPressed: () => supabase.auth.signOut(),
                  child: const Text('Cerrar sesión'),
                ),
              ],
            ),
          ),
        );
      final data = snapshot.data;
      if (data == null)
        return const Scaffold(body: Center(child: CircularProgressIndicator()));
      if (data['done'] == true || data['existing'] == true)
        return DashboardPage(initialCurrency: '${data['currency'] ?? 'NIO'}');
      return InitialSetupPage(
        onCompleted: () => setState(() => status = read()),
      );
    },
  );
}

class InitialSetupPage extends StatefulWidget {
  const InitialSetupPage({super.key, required this.onCompleted});
  final VoidCallback onCompleted;
  @override
  State<InitialSetupPage> createState() => _InitialSetupPageState();
}

class _InitialSetupPageState extends State<InitialSetupPage> {
  final rate = TextEditingController();
  String currency = 'NIO';
  bool suggestions = false, saving = false;
  Map<String, dynamic>? account;
  String? error;
  @override
  void dispose() {
    rate.dispose();
    super.dispose();
  }

  Future<void> finish() async {
    final parsed = ExchangeRate.tryParse(rate.text);
    if (account == null || parsed == null) {
      setState(() => error = 'Completa la tasa y tu primera cuenta.');
      return;
    }
    setState(() {
      saving = true;
      error = null;
    });
    try {
      final uid = productivityUser();
      await supabase.rpc(
        'app_finish_setup_v1',
        params: {
          'p_currency': currency,
          'p_rate': parsed.decimal,
          'p_account': account,
          'p_categories': suggestions,
        },
      );
      checkProductivityUser(uid);
      if (mounted) widget.onCompleted();
    } catch (e) {
      if (mounted) setState(() => error = '$e');
    } finally {
      if (mounted) setState(() => saving = false);
    }
  }

  @override
  Widget build(BuildContext context) => PopScope(
    canPop: !saving,
    child: Scaffold(
      appBar: AppBar(
        title: const Text('Prepara tus finanzas'),
        actions: [
          TextButton(
            onPressed: saving ? null : () => supabase.auth.signOut(),
            child: const Text('Salir'),
          ),
        ],
      ),
      body: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 700),
          child: ListView(
            padding: const EdgeInsets.all(AppSpace.lg),
            children: [
              Text(
                'Empieza con tus propios datos',
                style: Theme.of(context).textTheme.headlineSmall,
              ),
              const Text(
                'No copiamos cuentas, nombres ni saldos de otras personas. Puedes agregar tarjetas y préstamos después.',
              ),
              const SizedBox(height: AppSpace.lg),
              const Text(
                '1. Moneda y tasa',
                style: TextStyle(
                  fontSize: AppType.section,
                  fontWeight: FontWeight.bold,
                ),
              ),
              DropdownButtonFormField<String>(
                initialValue: currency,
                decoration: const InputDecoration(
                  labelText: 'Moneda principal',
                ),
                items: const [
                  DropdownMenuItem(value: 'USD', child: Text('Dólares')),
                  DropdownMenuItem(value: 'NIO', child: Text('Córdobas')),
                ],
                onChanged: saving ? null : (v) => setState(() => currency = v!),
              ),
              const SizedBox(height: AppSpace.md),
              TextField(
                controller: rate,
                enabled: !saving,
                keyboardType: const TextInputType.numberWithOptions(
                  decimal: true,
                ),
                decoration: const InputDecoration(
                  labelText: r'Córdobas por $1',
                  helperText:
                      'Escribe tu tasa. Admitimos hasta seis decimales; podrás cambiarla en Configuraciones.',
                ),
              ),
              const SizedBox(height: AppSpace.lg),
              const Text(
                '2. Primera cuenta',
                style: TextStyle(
                  fontSize: AppType.section,
                  fontWeight: FontWeight.bold,
                ),
              ),
              const Text(
                'Usa el saldo que tienes al empezar. No vuelvas a registrarlo como ingreso.',
              ),
              if (account != null)
                ListTile(
                  title: Text('${account!['name']}'),
                  subtitle: Text(
                    'Saldo inicial: ${formatMoneyCents(moneyCents(account!['opening_balance']), '${account!['currency']}')}',
                  ),
                ),
              OutlinedButton.icon(
                onPressed: saving
                    ? null
                    : () async {
                        final result = await showDialog<Map<String, dynamic>>(
                          context: context,
                          builder: (_) => const AccountFormDialog(),
                        );
                        if (result != null && mounted)
                          setState(() => account = result);
                      },
                icon: const Icon(Icons.account_balance_wallet_outlined),
                label: Text(
                  account == null
                      ? 'Configurar primera cuenta'
                      : 'Reemplazar datos de la cuenta',
                ),
              ),
              const SizedBox(height: AppSpace.lg),
              const Text(
                '3. Categorías opcionales',
                style: TextStyle(
                  fontSize: AppType.section,
                  fontWeight: FontWeight.bold,
                ),
              ),
              CheckboxListTile(
                value: suggestions,
                onChanged: saving
                    ? null
                    : (v) => setState(() => suggestions = v == true),
                title: const Text('Crear categorías sugeridas'),
                subtitle: const Text(
                  'Alimentación, Transporte, Servicios y Salario. Si no las eliges, empiezas sin categorías.',
                ),
              ),
              if (error != null)
                Text(
                  error!,
                  style: TextStyle(color: Theme.of(context).colorScheme.error),
                ),
              const SizedBox(height: AppSpace.md),
              FilledButton(
                onPressed: saving ? null : finish,
                child: Text(
                  saving ? 'Configurando…' : 'Crear mi cuenta y comenzar',
                ),
              ),
            ],
          ),
        ),
      ),
    ),
  );
}
