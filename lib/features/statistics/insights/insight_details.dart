import '../../../core/design_tokens.dart';
import 'package:flutter/material.dart';
import '../../../utils/money.dart';
import 'insight_logic.dart';
import 'insight_repository.dart';

class InsightDetails extends StatefulWidget {
  const InsightDetails({
    super.key,
    required this.repository,
    required this.month,
    required this.currency,
    this.day,
  });
  final InsightRepository repository;
  final DateTime month;
  final DateTime? day;
  final String currency;
  @override
  State<InsightDetails> createState() => _InsightDetailsState();
}

class _InsightDetailsState extends State<InsightDetails> {
  final rows = <InsightRow>[];
  bool busy = false, more = false;
  String? error;
  InsightRow? cursor;
  @override
  void initState() {
    super.initState();
    load();
  }

  Future<void> load() async {
    if (busy) return;
    setState(() {
      busy = true;
      error = null;
    });
    try {
      final data = await widget.repository.day(
        widget.month,
        widget.day,
        widget.currency,
        cursor: cursor,
      );
      if (!mounted) return;
      setState(() {
        rows.addAll(insightRows(data['rows']));
        more = data['has_more'] == true;
        busy = false;
        if (rows.isNotEmpty)
          cursor = {'date': rows.last['date'], 'key': rows.last['key']};
      });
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
    title: Text(
      widget.day == null
          ? 'Movimientos · ${insightMonthLabel(widget.month)}'
          : 'Movimientos · ${insightDay(widget.day!)}',
    ),
    content: SizedBox(
      width: 650,
      height: MediaQuery.sizeOf(context).height * .65,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const Text(
            'Importes en su moneda original. Los totales del resumen usan la moneda seleccionada. Solo ingresos y gastos financieros; no incluye transferencias ni capital.',
          ),
          if (busy) const LinearProgressIndicator(),
          if (error != null)
            TextButton(
              onPressed: load,
              child: Text('No se pudo cargar. Reintentar: $error'),
            ),
          Expanded(
            child: ListView.separated(
              itemCount: rows.length + (more ? 1 : 0),
              separatorBuilder: (_, __) => const Divider(),
              itemBuilder: (context, i) {
                if (i == rows.length)
                  return OutlinedButton(
                    onPressed: busy ? null : load,
                    child: const Text('Cargar 25 más'),
                  );
                final r = rows[i];
                final income = moneyCents(r['income']);
                final expense = moneyCents(r['expense']);
                return Padding(
                  padding: const EdgeInsets.symmetric(vertical: AppSpace.sm),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        '${r['title']}',
                        style: const TextStyle(fontWeight: FontWeight.w600),
                      ),
                      Text(
                        '${DateTime.tryParse('${r['date']}')?.toLocal().toString().substring(0, 16) ?? r['date']} · ${r['category']}',
                      ),
                      Text(
                        '${income != 0 ? 'Ingreso' : 'Gasto neto'}: ${formatMoneyCents(income != 0 ? income : expense, '${r['currency']}')}',
                      ),
                      if (r['currency'] != widget.currency)
                        Text(
                          r['converted_income'] == null ||
                                  r['converted_expense'] == null
                              ? 'Sin tasa: importe fuera del total convertido.'
                              : 'Equivalente: ${formatMoneyCents(moneyCents(income != 0 ? r['converted_income'] : r['converted_expense']), widget.currency)} · Tasa C\$${r['rate']} / \$1',
                        ),
                    ],
                  ),
                );
              },
            ),
          ),
          if (!busy && rows.isEmpty && error == null)
            const Text('No hay movimientos financieros en esta fecha.'),
        ],
      ),
    ),
    actions: [
      TextButton(
        onPressed: () => Navigator.pop(context),
        child: const Text('Cerrar'),
      ),
    ],
  );
}
