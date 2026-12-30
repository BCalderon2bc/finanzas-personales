import '../core/design_tokens.dart';
import 'package:flutter/material.dart';
import '../data/financial_payment_repository.dart' show paymentRpc;
import '../data/productivity_repository.dart'
    show productivityUser, checkProductivityUser;
import '../utils/money.dart';
import '../data/card_statement_logic.dart' show shortStatementDate;

Future<Map<String, dynamic>?> pickDebtCandidate(
  BuildContext context, {
  required String kind,
  required String currency,
  String? debtId,
}) => showDialog<Map<String, dynamic>>(
  context: context,
  builder: (_) =>
      _DebtCandidatePicker(kind: kind, currency: currency, debtId: debtId),
);

class _DebtCandidatePicker extends StatefulWidget {
  const _DebtCandidatePicker({
    required this.kind,
    required this.currency,
    this.debtId,
  });
  final String kind, currency;
  final String? debtId;
  @override
  State<_DebtCandidatePicker> createState() => _DebtCandidatePickerState();
}

class _DebtCandidatePickerState extends State<_DebtCandidatePicker> {
  final search = TextEditingController();
  List<Map<String, dynamic>> rows = [];
  Map<String, dynamic>? next;
  bool busy = true, more = false;
  String? error;
  String query = '';
  int request = 0;
  @override
  void initState() {
    super.initState();
    load();
  }

  @override
  void dispose() {
    search.dispose();
    super.dispose();
  }

  Future<void> load({bool append = false}) async {
    final token = ++request;
    if (!append) {
      query = search.text.trim();
      rows = [];
      next = null;
    }
    setState(() {
      busy = true;
      error = null;
    });
    try {
      final uid = productivityUser();
      final raw = Map<String, dynamic>.from(
        await paymentRpc('app_debt_candidates_v1', {
              'p_kind': widget.kind,
              'p_currency': widget.currency,
              'p_debt_id': widget.debtId,
              'p_query': query,
              'p_before': append ? next : null,
            })
            as Map,
      );
      checkProductivityUser(uid);
      if (!mounted || token != request) return;
      setState(() {
        rows.addAll([
          for (final r in raw['rows'] as List)
            Map<String, dynamic>.from(r as Map),
        ]);
        next = raw['next'] == null
            ? null
            : Map<String, dynamic>.from(raw['next'] as Map);
        more = raw['has_more'] == true;
        busy = false;
      });
    } catch (e) {
      if (mounted && token == request)
        setState(() {
          error = '$e';
          busy = false;
        });
    }
  }

  @override
  Widget build(BuildContext context) => AlertDialog(
    title: Text(
      widget.kind == 'expense'
          ? 'Elegir gasto existente'
          : 'Vincular abono existente',
    ),
    content: SizedBox(
      width: 520,
      height: MediaQuery.sizeOf(context).height * .55,
      child: Column(
        children: [
          TextField(
            controller: search,
            maxLength: 100,
            decoration: InputDecoration(
              labelText: 'Buscar concepto, referencia o importe',
              suffixIcon: IconButton(
                onPressed: busy ? null : load,
                icon: const Icon(Icons.search),
              ),
            ),
            onSubmitted: busy ? null : (_) => load(),
          ),
          const SizedBox(height: AppSpace.sm),
          Expanded(
            child: ListView(
              children: [
                ...rows.map(
                  (r) => ListTile(
                    title: Text(
                      formatMoneyCents(
                        moneyCents(r['amount']),
                        widget.currency,
                      ),
                    ),
                    subtitle: Text(
                      '${shortStatementDate(r['transaction_date'])} · ${r['description'] ?? ''}\n${r['reference'] ?? ''}',
                    ),
                    onTap: busy ? null : () => Navigator.pop(context, r),
                  ),
                ),
                if (busy)
                  const Padding(
                    padding: EdgeInsets.all(AppSpace.md),
                    child: Center(child: CircularProgressIndicator()),
                  ),
                if (error != null)
                  ListTile(
                    title: Text(error!),
                    trailing: IconButton(
                      onPressed: () => load(append: rows.isNotEmpty),
                      icon: const Icon(Icons.refresh),
                    ),
                  ),
                if (!busy && error == null && rows.isEmpty)
                  const Padding(
                    padding: EdgeInsets.all(AppSpace.md),
                    child: Text(
                      'No hay registros disponibles con este filtro.',
                    ),
                  ),
                if (!busy && error == null && more)
                  TextButton(
                    onPressed: () => load(append: true),
                    child: const Text('Cargar 50 más'),
                  ),
              ],
            ),
          ),
        ],
      ),
    ),
    actions: [
      TextButton(
        onPressed: () => Navigator.pop(context),
        child: const Text('Cancelar'),
      ),
    ],
  );
}
