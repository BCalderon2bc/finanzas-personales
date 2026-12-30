import '../../core/design_tokens.dart';
import '../help/app_help.dart';
import 'package:flutter/material.dart';
import '../../core/supabase_client.dart';
import '../../data/productivity_repository.dart';
import '../../utils/money.dart';
import '../credit_cards/credit_cards_page.dart';
import '../credit_cards/credit_card_statements_page.dart';
import '../debts/debts_page.dart';
import '../debts/debt_installments_page.dart';
import '../receivable_loans/receivable_loans_page.dart';
import '../recurring_expenses/recurring_expenses_page.dart';
import 'notification_digest.dart';

class PushInboxPage extends StatefulWidget {
  const PushInboxPage({super.key});
  @override
  State<PushInboxPage> createState() => _PushInboxPageState();
}

class _PushInboxPageState extends State<PushInboxPage> {
  List<Map<String, dynamic>> rows = [];
  bool busy = true, opening = false;
  String? error;
  String kind = 'all', period = 'all';
  DateTime today = DateTime.now();
  int request = 0;
  @override
  void initState() {
    super.initState();
    load();
  }

  @override
  void dispose() {
    request++;
    super.dispose();
  }

  Future<void> load() async {
    final token = ++request;
    setState(() => busy = true);
    try {
      final uid = productivityUser();
      final result = await supabase.rpc('app_push_status_v2');
      checkProductivityUser(uid);
      if (!mounted || token != request) return;
      final data = Map<String, dynamic>.from(result as Map);
      setState(() {
        rows = sortedNotifications([
          for (final r in data['reminders'] as List)
            Map<String, dynamic>.from(r as Map),
        ]);
        today = notificationDate(data['local_date']) ?? DateTime.now();
        busy = false;
        error = null;
      });
    } catch (e) {
      if (mounted && token == request)
        setState(() {
          error =
              'No se pudieron cargar los pendientes. Comprueba la actualización SQL y vuelve a intentar.';
          busy = false;
        });
    }
  }

  Future<void> open(Map<String, dynamic> row) async {
    if (opening) return;
    setState(() => opening = true);
    try {
      final uid = productivityUser(), id = '${row['entity_id']}';
      Widget page;
      if (row['kind'] == 'card_cut') {
        page = CreditCardsPage(initialCardId: id);
      } else if (row['kind'] == 'card_due') {
        final card = await supabase
            .from('credit_cards')
            .select('*,financial_institutions(name)')
            .eq('id', id)
            .eq('user_id', uid)
            .maybeSingle();
        checkProductivityUser(uid);
        if (card == null) throw StateError('La tarjeta ya no está disponible.');
        page = CreditCardStatementsPage(card: card);
      } else if (row['kind'] == 'installment' || row['kind'] == 'debt') {
        final debt = await supabase
            .from('debts')
            .select()
            .eq('id', id)
            .eq('user_id', uid)
            .maybeSingle();
        checkProductivityUser(uid);
        if (debt == null) throw StateError('La deuda ya no está disponible.');
        page = row['kind'] == 'installment'
            ? DebtInstallmentsPage(debt: debt)
            : DebtsPage(initialSearch: '${debt['description'] ?? ''}');
      } else {
        page = row['kind'] == 'receivable'
            ? const ReceivableLoansPage()
            : const RecurringExpensesPage();
      }
      checkProductivityUser(uid);
      if (!mounted) return;
      await Navigator.push(context, MaterialPageRoute(builder: (_) => page));
      if (mounted) await load();
    } catch (e) {
      if (mounted)
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('$e'.replaceFirst('Bad state: ', ''))),
        );
    } finally {
      if (mounted) setState(() => opening = false);
    }
  }

  String subtitle(Map<String, dynamic> row) {
    final days = notificationDays(row, today);
    final timing = days < 0
        ? 'Venció hace ${-days} días'
        : days == 0
        ? 'Vence hoy'
        : 'En $days días';
    final amount = row['amount'] == null
        ? 'Consulta el detalle'
        : formatMoneyCents(moneyCents(row['amount']), '${row['currency']}');
    return "${notificationKinds[row['kind']] ?? 'Compromiso'} · ${shortNotificationDate(row['due_date'])}\n$timing · ${row['amount'] == null ? '' : notificationAmountLabels[row['kind']] ?? 'Importe'}${row['amount'] == null ? '' : ': '}$amount";
  }

  bool inPeriod(Map<String, dynamic> row) {
    final days = notificationDays(row, today);
    return period == 'all' ||
        period == 'overdue' && days < 0 ||
        period == 'today' && days == 0 ||
        period == 'upcoming' && days > 0;
  }

  @override
  Widget build(BuildContext context) {
    final selected = rows
        .where((r) => (kind == 'all' || r['kind'] == kind) && inPeriod(r))
        .toList();
    final groups = <String, List<Map<String, dynamic>>>{
      'Vencidos': [],
      'Para hoy': [],
      'Próximos días': [],
    };
    for (final row in selected) {
      final days = notificationDays(row, today);
      groups[days < 0
              ? 'Vencidos'
              : days == 0
              ? 'Para hoy'
              : 'Próximos días']!
          .add(row);
    }
    return GuideScope(
      topic: 'reminders',
      ready: !busy && error == null,
      child: Scaffold(
        appBar: AppBar(
          title: const GuideAnchor(id: 'title', child: Text('Mis pendientes')),
          actions: [
            const AppHelpButton(topic: 'reminders'),
            IconButton(
              tooltip: 'Actualizar pendientes',
              onPressed: busy ? null : load,
              icon: const Icon(Icons.refresh),
            ),
          ],
        ),
        body: GuideAnchor(
          id: 'overview',
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 1000),
              child: busy
                  ? const Center(child: CircularProgressIndicator())
                  : ListView(
                      padding: const EdgeInsets.all(AppSpace.md),
                      children: [
                        if (opening) const LinearProgressIndicator(),
                        if (error != null) ...[
                          Text(error!),
                          TextButton(
                            onPressed: load,
                            child: const Text('Reintentar'),
                          ),
                        ] else ...[
                          Text(
                            '${rows.length} compromisos con tus filtros de recordatorios',
                            style: Theme.of(context).textTheme.titleMedium,
                          ),
                          const Text(
                            'Los pagos y cobros se muestran por separado. No se suman deudas y cuotas en un total que podría duplicarlas.',
                          ),
                          const SizedBox(height: AppSpace.md),
                          Wrap(
                            spacing: AppSpace.sm,
                            runSpacing: AppSpace.sm,
                            children: [
                              for (final entry in const {
                                'all': 'Todos',
                                'overdue': 'Vencidos',
                                'today': 'Hoy',
                                'upcoming': 'Próximos',
                              }.entries)
                                ChoiceChip(
                                  label: Text(entry.value),
                                  selected: period == entry.key,
                                  onSelected: (_) =>
                                      setState(() => period = entry.key),
                                ),
                            ],
                          ),
                          const SizedBox(height: AppSpace.md),
                          DropdownButtonFormField<String>(
                            initialValue: kind,
                            isExpanded: true,
                            decoration: const InputDecoration(
                              labelText: 'Tipo de compromiso',
                            ),
                            items: [
                              const DropdownMenuItem(
                                value: 'all',
                                child: Text('Todos los tipos'),
                              ),
                              for (final type in notificationKinds.entries)
                                DropdownMenuItem(
                                  value: type.key,
                                  child: Text(
                                    '${type.value} (${rows.where((r) => r['kind'] == type.key).length})',
                                  ),
                                ),
                            ],
                            onChanged: (v) => setState(() => kind = v ?? 'all'),
                          ),
                          const SizedBox(height: AppSpace.md),
                          if (selected.isEmpty)
                            const Padding(
                              padding: EdgeInsets.all(AppSpace.lg),
                              child: Text(
                                'No hay pendientes para esta selección. Revisa los tipos y la anticipación en Inicio y recordatorios si esperabas ver otro compromiso.',
                              ),
                            ),
                          for (final group in groups.entries)
                            if (group.value.isNotEmpty) ...[
                              Padding(
                                padding: const EdgeInsets.symmetric(
                                  vertical: AppSpace.md,
                                ),
                                child: Text(
                                  '${group.key} · ${group.value.length}',
                                  style: Theme.of(context).textTheme.titleLarge,
                                ),
                              ),
                              for (final row in group.value)
                                Card(
                                  child: ListTile(
                                    leading: Icon(
                                      row['kind'] == 'receivable'
                                          ? Icons.call_received
                                          : row['kind'] == 'card_cut'
                                          ? Icons.event_note
                                          : Icons.event_outlined,
                                    ),
                                    title: Text('${row['title']}'),
                                    subtitle: Text(subtitle(row)),
                                    trailing: const Icon(Icons.chevron_right),
                                    onTap: opening ? null : () => open(row),
                                  ),
                                ),
                            ],
                          if (rows.length >= 200)
                            const Text(
                              'Se muestran hasta 200 compromisos. Ajusta tipos y anticipación para acotar la lista.',
                            ),
                        ],
                      ],
                    ),
            ),
          ),
        ),
      ),
    );
  }
}
