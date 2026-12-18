import 'package:flutter/material.dart';
import '../../core/supabase_client.dart';
import '../../data/productivity_repository.dart';
import '../../utils/money.dart';
import '../credit_cards/credit_cards_page.dart';
import '../debts/debts_page.dart';
import '../receivable_loans/receivable_loans_page.dart';
import '../recurring_expenses/recurring_expenses_page.dart';

class PushInboxPage extends StatefulWidget {
  const PushInboxPage({super.key});
  @override
  State<PushInboxPage> createState() => _PushInboxPageState();
}

class _PushInboxPageState extends State<PushInboxPage> {
  List<Map<String, dynamic>> rows = [];
  bool busy = true;
  String? error;
  @override
  void initState() {
    super.initState();
    load();
  }

  Future<void> load() async {
    setState(() => busy = true);
    try {
      final uid = productivityUser(), today = DateTime.now();
      final result = await supabase.rpc(
        'app_reminders_v1',
        params: {
          'p_today':
              '${today.year}-${today.month.toString().padLeft(2, '0')}-${today.day.toString().padLeft(2, '0')}',
        },
      );
      checkProductivityUser(uid);
      if (mounted)
        setState(() {
          rows = [
            for (final r in result as List) Map<String, dynamic>.from(r as Map),
          ];
          busy = false;
          error = null;
        });
    } catch (e) {
      if (mounted)
        setState(() {
          error = '$e';
          busy = false;
        });
    }
  }

  Future<void> open(Map<String, dynamic> row) async {
    final kind = row['kind'];
    final Widget page = kind == 'card_cut' || kind == 'card_due'
        ? CreditCardsPage(initialCardId: '${row['entity_id']}')
        : kind == 'receivable'
        ? const ReceivableLoansPage()
        : kind == 'service'
        ? const RecurringExpensesPage()
        : const DebtsPage();
    await Navigator.push(context, MaterialPageRoute(builder: (_) => page));
    if (mounted) load();
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(
      title: const Text('Recordatorios pendientes'),
      actions: [
        IconButton(
          onPressed: busy ? null : load,
          icon: const Icon(Icons.refresh),
        ),
      ],
    ),
    body: busy
        ? const Center(child: CircularProgressIndicator())
        : ListView(
            padding: const EdgeInsets.all(16),
            children: [
              if (error != null) Text(error!),
              if (error == null && rows.isEmpty)
                const Padding(
                  padding: EdgeInsets.all(24),
                  child: Text(
                    'No hay recordatorios pendientes con tus filtros actuales.',
                  ),
                ),
              for (final row in rows)
                Card(
                  child: ListTile(
                    title: Text('${row['title']}'),
                    subtitle: Text(
                      '${row['due_date']}${row['amount'] == null ? '' : ' · ' + formatMoneyCents(moneyCents(row['amount']), '${row['currency']}')}',
                    ),
                    trailing: const Icon(Icons.chevron_right),
                    onTap: () => open(row),
                  ),
                ),
            ],
          ),
  );
}
