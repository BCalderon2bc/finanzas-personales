import '../../widgets/responsive_app_bar.dart';
import '../accounts/cash_count_page.dart';
import '../../widgets/app_motion.dart';
import '../help/app_help.dart';
import 'package:flutter/material.dart';
import '../../core/supabase_client.dart';
import '../../data/productivity_repository.dart';
import '../../utils/money.dart';
import '../transactions/transactions_page.dart';

class ReconcileAccountPage extends StatefulWidget {
  const ReconcileAccountPage({
    super.key,
    required this.account,
    this.initialDate,
  });
  final DateTime? initialDate;
  final Map<String, dynamic> account;
  @override
  State<ReconcileAccountPage> createState() => _ReconcileAccountPageState();
}

class _ReconcileAccountPageState extends State<ReconcileAccountPage> {
  DateTime day = DateUtils.dateOnly(DateTime.now());
  final actual = TextEditingController(), notes = TextEditingController();
  List<Map<String, dynamic>> history = [];
  Map<String, dynamic>? preview;
  bool busy = true, saving = false;
  String? error;
  int request = 0;
  String get currency => '${widget.account['currency']}';
  String get until =>
      DateTime(day.year, day.month, day.day + 1).toUtc().toIso8601String();
  int? get actualUnits {
    try {
      return moneyCents(actual.text.trim());
    } catch (_) {
      return null;
    }
  }

  @override
  void initState() {
    super.initState();
    if (widget.initialDate != null) {
      final selected = DateUtils.dateOnly(widget.initialDate!);
      day = selected.isAfter(day) ? day : selected;
    }
    load();
  }

  @override
  void dispose() {
    request++;
    actual.dispose();
    notes.dispose();
    super.dispose();
  }

  Future<void> load() async {
    final token = ++request;
    setState(() => busy = true);
    try {
      final uid = productivityUser();
      final values = await Future.wait<Object>([
        supabase.rpc(
          'app_reconcile_preview_v1',
          params: {'p_account': widget.account['id'], 'p_until': until},
        ),
        supabase
            .from('app_account_reconciliations')
            .select()
            .eq('user_id', uid)
            .eq('account_id', widget.account['id'])
            .order('created_at', ascending: false)
            .limit(25),
      ]);
      checkProductivityUser(uid);
      if (mounted && token == request)
        setState(() {
          preview = Map<String, dynamic>.from(values[0] as Map);
          history = [
            for (final r in values[1] as List)
              Map<String, dynamic>.from(r as Map),
          ];
          busy = false;
          error = null;
        });
    } catch (e) {
      if (mounted && token == request)
        setState(() {
          error = '$e';
          busy = false;
          preview = null;
        });
    }
  }

  Future<void> save() async {
    if (actualUnits == null || busy || saving) return;
    setState(() => saving = true);
    try {
      final uid = productivityUser();
      await supabase.rpc(
        'app_save_reconciliation_v1',
        params: {
          'p_account': widget.account['id'],
          'p_until': until,
          'p_actual': actual.text.trim().replaceAll(',', '.'),
          'p_notes': notes.text.trim(),
        },
      );
      checkProductivityUser(uid);
      if (mounted) {
        showAppSuccess(
          context,
          'Verificación guardada. El saldo y los movimientos se conservaron.',
        );
        await load();
      }
    } catch (e) {
      if (mounted)
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text('$e')));
    } finally {
      if (mounted) setState(() => saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final book = preview == null ? null : moneyCents(preview!['book_balance']);
    final difference = book == null || actualUnits == null
        ? null
        : actualUnits! - book;
    return PopScope(
      canPop: !saving,
      child: GuideScope(
        topic: 'reconciliation',
        ready: !busy && !saving,
        child: Scaffold(
          appBar: responsiveAppBar(
            context,
            title: GuideAnchor(
              id: 'title',
              child: const Text('Conciliar saldo'),
            ),
            actions: const [AppHelpButton(topic: 'reconciliation')],
          ),
          body: GuideAnchor(
            id: 'overview',
            child: ListView(
              padding: EdgeInsets.symmetric(
                horizontal: ((MediaQuery.sizeOf(context).width - 800) / 2)
                    .clamp(20, 1000)
                    .toDouble(),
                vertical: 20,
              ),
              children: [
                Text(
                  '${widget.account['name']}',
                  style: Theme.of(context).textTheme.titleLarge,
                ),
                const Text(
                  'Compara el saldo del banco o el efectivo contado al finalizar la fecha elegida. No se crean ajustes automáticamente.',
                ),
                OutlinedButton.icon(
                  onPressed: saving
                      ? null
                      : () async {
                          final selected = await showDatePicker(
                            context: context,
                            initialDate: day,
                            firstDate: DateTime(2000),
                            lastDate: DateTime.now(),
                          );
                          if (selected != null && mounted) {
                            setState(() => day = selected);
                            await load();
                          }
                        },
                  icon: const Icon(Icons.calendar_month),
                  label: Text(
                    'Al cierre del ${day.day}/${day.month}/${day.year}',
                  ),
                ),
                if (busy) const LinearProgressIndicator(),
                if (error != null) Text(error!),
                if (book != null)
                  Text(
                    'Saldo registrado: ${formatMoneyCents(book, currency)}',
                    style: Theme.of(context).textTheme.titleMedium,
                  ),
                if (widget.account['account_type'] == 'cash')
                  OutlinedButton.icon(
                    onPressed: saving || busy
                        ? null
                        : () async {
                            await showCashCountDialog(
                              context,
                              widget.account,
                              initialDate: day,
                            );
                            if (mounted) await load();
                          },
                    icon: const Icon(Icons.payments_outlined),
                    label: const Text('Contar billetes y monedas'),
                  ),
                GuideAnchor(
                  id: 'actual',
                  child: TextField(
                    controller: actual,
                    enabled: !saving,
                    keyboardType: const TextInputType.numberWithOptions(
                      decimal: true,
                      signed: true,
                    ),
                    onChanged: (_) => setState(() {}),
                    decoration: InputDecoration(
                      labelText: 'Saldo real en $currency',
                      helperText:
                          'Hasta seis decimales. Usa el saldo contable del banco, sin retenciones pendientes.',
                    ),
                  ),
                ),
                if (difference != null)
                  Padding(
                    padding: const EdgeInsets.symmetric(vertical: 12),
                    child: Text(
                      difference == 0
                          ? 'Los saldos coinciden.'
                          : 'Diferencia por revisar: ${formatMoneyCents(difference, currency)}',
                      style: const TextStyle(fontWeight: FontWeight.bold),
                    ),
                  ),
                GuideAnchor(
                  id: 'movements',
                  child: OutlinedButton.icon(
                    icon: const Icon(Icons.receipt_long_outlined),
                    label: const Text('Revisar movimientos de la cuenta'),
                    onPressed: saving
                        ? null
                        : () async {
                            await Navigator.push(
                              context,
                              MaterialPageRoute(
                                builder: (_) => TransactionsPage(
                                  initialAccountId: '${widget.account['id']}',
                                ),
                              ),
                            );
                            if (mounted) load();
                          },
                  ),
                ),
                TextField(
                  controller: notes,
                  maxLength: 1000,
                  maxLines: 2,
                  decoration: const InputDecoration(
                    labelText: 'Notas de la verificación',
                  ),
                ),
                GuideAnchor(
                  id: 'save',
                  child: FilledButton(
                    onPressed:
                        busy || saving || preview == null || actualUnits == null
                        ? null
                        : save,
                    child: Text(saving ? 'Guardando…' : 'Guardar verificación'),
                  ),
                ),
                const SizedBox(height: 20),
                const Text(
                  'Últimas 25 verificaciones',
                  style: TextStyle(fontWeight: FontWeight.bold),
                ),
                const Text(
                  'Son fotografías del saldo al verificarse. Cambios posteriores o movimientos retroactivos requieren una nueva revisión.',
                ),
                for (final row in history)
                  Card(
                    child: ListTile(
                      title: Text(
                        moneyCents(row['difference']) == 0
                            ? 'Saldos coincidentes'
                            : 'Diferencia: ${formatMoneyCents(moneyCents(row['difference']), currency)}',
                      ),
                      subtitle: Text(
                        'Hasta ${row['until_at']}\nRegistrado: ${formatMoneyCents(moneyCents(row['book_balance']), currency)} · Real: ${formatMoneyCents(moneyCents(row['actual_balance']), currency)}\n${row['notes']}',
                      ),
                    ),
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
