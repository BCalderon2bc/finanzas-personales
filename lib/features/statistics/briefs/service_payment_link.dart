import '../../../core/design_tokens.dart';
import 'package:flutter/material.dart';
import '../../../core/supabase_client.dart';
import '../../../data/productivity_repository.dart'
    show productivityUser, checkProductivityUser;
import '../../../data/card_statement_logic.dart' show shortStatementDate;
import '../../../utils/money.dart';
import '../insights/insight_logic.dart';

Future<bool?> linkServicePayment(BuildContext context) => showDialog<bool>(
  context: context,
  builder: (_) => const _ServicePaymentLink(),
);

class _ServicePaymentLink extends StatefulWidget {
  const _ServicePaymentLink();
  @override
  State<_ServicePaymentLink> createState() => _ServicePaymentLinkState();
}

class _ServicePaymentLinkState extends State<_ServicePaymentLink> {
  List<InsightRow> services = [], movements = [];
  String? service, transaction, error, linkedTransaction;
  int lookupRevision = 0;
  DateTime period = insightMonth(DateTime.now());
  bool busy = true, more = false;
  int offset = 0;
  late final String owner;
  @override
  void initState() {
    super.initState();
    owner = productivityUser();
    load(true);
  }

  Future<void> load(bool first) async {
    setState(() {
      busy = true;
      error = null;
    });
    try {
      if (first) {
        services = insightRows(
          await supabase
              .from('recurring_expenses')
              .select('id,name')
              .eq('user_id', owner)
              .eq('is_active', true)
              .order('name')
              .limit(201),
        );
        if (services.length > 200)
          throw StateError(
            'Hay más de 200 servicios activos. Archiva los que no utilizas.',
          );
      }
      final page = insightRows(
        await supabase
            .from('transactions')
            .select('id,description,amount,currency,transaction_date')
            .eq('user_id', owner)
            .eq('transaction_type', 'expense')
            .lte('transaction_date', DateTime.now().toUtc().toIso8601String())
            .order('transaction_date', ascending: false)
            .order('id', ascending: false)
            .range(offset, offset + 25),
      );
      checkProductivityUser(owner);
      if (!mounted) return;
      setState(() {
        movements.addAll(page.take(25));
        more = page.length > 25;
        offset += 25;
        busy = false;
      });
    } catch (e) {
      if (mounted)
        setState(() {
          busy = false;
          error = '$e';
        });
    }
  }

  Future<void> lookup() async {
    final revision = ++lookupRevision;
    if (service == null) return;
    setState(() {
      busy = true;
      error = null;
      linkedTransaction = null;
    });
    try {
      final rows = insightRows(
        await supabase
            .from('recurring_expense_payments')
            .select('transaction_id')
            .eq('user_id', owner)
            .eq('recurring_expense_id', service!)
            .eq('period', insightDay(period))
            .limit(1),
      );
      checkProductivityUser(owner);
      if (!mounted || revision != lookupRevision) return;
      setState(() {
        linkedTransaction = rows.isEmpty
            ? null
            : '${rows.first['transaction_id']}';
        busy = false;
      });
    } catch (e) {
      if (mounted && revision == lookupRevision)
        setState(() {
          error = '$e';
          busy = false;
        });
    }
  }

  Future<void> unlink() async {
    setState(() {
      busy = true;
      error = null;
    });
    try {
      checkProductivityUser(owner);
      await supabase.rpc(
        'app_unlink_service_payment_v1',
        params: {
          'p_service': service,
          'p_period': insightDay(period),
          'p_transaction': linkedTransaction,
        },
      );
      checkProductivityUser(owner);
      if (mounted) Navigator.pop(context, true);
    } catch (e) {
      if (mounted)
        setState(() {
          busy = false;
          error = '$e';
        });
    }
  }

  Future<void> save() async {
    setState(() {
      busy = true;
      error = null;
    });
    try {
      checkProductivityUser(owner);
      await supabase.rpc(
        'app_link_service_payment_v1',
        params: {
          'p_service': service,
          'p_transaction': transaction,
          'p_period': insightDay(period),
        },
      );
      checkProductivityUser(owner);
      if (mounted) Navigator.pop(context, true);
    } catch (e) {
      if (mounted)
        setState(() {
          busy = false;
          error = '$e';
        });
    }
  }

  @override
  Widget build(BuildContext context) => AlertDialog(
    title: const Text('Vincular un pago real'),
    content: SizedBox(
      width: 520,
      height: MediaQuery.sizeOf(context).height * .6,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const Text(
            'Elige el servicio, el mes que pagaste y un gasto existente. No crea otro gasto. Cada mes admite un vínculo; no reemplaza pagos anteriores.',
          ),
          const SizedBox(height: AppSpace.md),
          DropdownButtonFormField<String>(
            initialValue: service,
            isExpanded: true,
            decoration: const InputDecoration(labelText: 'Servicio'),
            items: [
              for (final s in services)
                DropdownMenuItem(
                  value: '${s['id']}',
                  child: Text('${s['name']}', overflow: TextOverflow.ellipsis),
                ),
            ],
            onChanged: busy
                ? null
                : (v) {
                    setState(() => service = v);
                    lookup();
                  },
          ),
          TextButton.icon(
            icon: const Icon(Icons.calendar_month),
            label: Text('Mes pagado: ${period.month}/${period.year}'),
            onPressed: busy
                ? null
                : () async {
                    final d = await showDatePicker(
                      context: context,
                      initialDate: period,
                      firstDate: DateTime(2000),
                      lastDate: DateTime.now(),
                    );
                    if (d != null && mounted) {
                      setState(() => period = insightMonth(d));
                      lookup();
                    }
                  },
          ),
          if (linkedTransaction != null)
            TextButton.icon(
              onPressed: busy ? null : unlink,
              icon: const Icon(Icons.link_off),
              label: const Text(
                'Quitar vínculo de este mes (conserva el gasto)',
              ),
            ),
          if (error != null)
            Text(
              error!,
              style: TextStyle(color: Theme.of(context).colorScheme.error),
            ),
          if (busy) const LinearProgressIndicator(),
          Expanded(
            child: ListView(
              children: [
                if (!busy && movements.isEmpty)
                  const Text(
                    'No hay gastos registrados en cuentas o efectivo.',
                  ),
                for (final t in movements)
                  ListTile(
                    selected: transaction == '${t['id']}',
                    leading: Icon(
                      transaction == '${t['id']}'
                          ? Icons.radio_button_checked
                          : Icons.radio_button_off,
                    ),
                    title: Text('${t['description'] ?? 'Gasto'}'),
                    subtitle: Text(
                      '${shortStatementDate(t['transaction_date'])} · ${formatMoneyCents(moneyCents(t['amount']), '${t['currency']}')}',
                    ),
                    onTap: busy
                        ? null
                        : () => setState(() => transaction = '${t['id']}'),
                  ),
                if (more && !busy)
                  TextButton(
                    onPressed: () => load(false),
                    child: const Text('Cargar 25 más'),
                  ),
              ],
            ),
          ),
        ],
      ),
    ),
    actions: [
      TextButton(
        onPressed: busy ? null : () => Navigator.pop(context, false),
        child: const Text('Cancelar'),
      ),
      FilledButton(
        onPressed: busy || service == null || transaction == null ? null : save,
        child: const Text('Guardar vínculo'),
      ),
    ],
  );
}
