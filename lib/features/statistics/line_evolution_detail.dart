import '../../core/design_tokens.dart';
import 'package:flutter/material.dart';
import '../../core/app_theme.dart' show appMuted;
import '../../utils/money.dart';
import 'line_evolution_logic.dart';
import 'line_evolution_repository.dart';

class LineEvolutionDetail extends StatefulWidget {
  const LineEvolutionDetail({
    super.key,
    required this.query,
    required this.expected,
    required this.title,
  });
  final LineQuery query;
  final int expected;
  final String title;
  @override
  State<LineEvolutionDetail> createState() => _LineEvolutionDetailState();
}

class _LineEvolutionDetailState extends State<LineEvolutionDetail> {
  final List<Map<String, dynamic>> rows = [];
  Map<String, dynamic>? data, cursor;
  bool busy = true, more = false;
  String? error;
  @override
  void initState() {
    super.initState();
    load();
  }

  Future<void> load({bool next = false}) async {
    if (next && busy) return;
    setState(() {
      busy = true;
      error = null;
      if (!next) {
        rows.clear();
        cursor = null;
      }
    });
    try {
      final result = await loadLineData(
        widget.query,
        detail: true,
        cursor: next ? cursor : null,
      );
      if (!mounted) return;
      setState(() {
        data = result;
        rows.addAll([
          for (final r in result['rows'] as List)
            Map<String, dynamic>.from(r as Map),
        ]);
        more = result['has_more'] == true;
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
    insetPadding: const EdgeInsets.symmetric(
      horizontal: AppSpace.md,
      vertical: AppSpace.lg,
    ),
    title: Text(
      '${widget.title} · ${evolutionLongDay(widget.query.start)}–${evolutionLongDay(widget.query.end)}',
    ),
    content: SizedBox(
      width: 650,
      height: MediaQuery.sizeOf(context).height * 0.65,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (data != null) ...[
            Text(
              '${data!['count']} movimientos · Total: ${formatMoneyCents(moneyCents(data!['total']), widget.query.currency)}',
              style: const TextStyle(fontWeight: FontWeight.w700),
            ),
            const SizedBox(height: AppSpace.sm),
            const Text(
              'Cada fila conserva su moneda original. El total usa la moneda de la gráfica.',
            ),
            if (moneyCents(data!['total']) != widget.expected)
              const Padding(
                padding: EdgeInsets.only(top: AppSpace.sm),
                child: Text(
                  'Los datos cambiaron desde que se consultó la gráfica. Cierra este detalle y actualízala.',
                ),
              ),
            if ((data!['skipped'] as num) > 0)
              Text(
                '${data!['skipped']} movimientos sin tasa quedaron fuera del total y de esta lista.',
              ),
          ],
          if (busy) const LinearProgressIndicator(),
          if (error != null)
            Column(
              children: [
                Text(error!),
                TextButton(
                  onPressed: () => load(next: rows.isNotEmpty),
                  child: const Text('Reintentar'),
                ),
              ],
            ),
          const SizedBox(height: AppSpace.sm),
          Expanded(
            child: ListView.separated(
              itemCount: rows.length + (more ? 1 : 0),
              separatorBuilder: (_, __) => const Divider(height: 24),
              itemBuilder: (context, i) {
                if (i == rows.length)
                  return OutlinedButton(
                    onPressed: busy ? null : () => load(next: true),
                    child: const Text('Cargar 25 más'),
                  );
                final r = rows[i];
                final amount = moneyCents(r['amount']);
                final raw = moneyCents(r['raw_amount']);
                final original = '${r['currency']}';
                return Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Wrap(
                      alignment: WrapAlignment.spaceBetween,
                      spacing: AppSpace.md,
                      runSpacing: AppSpace.sm,
                      children: [
                        Text(
                          '${r['title']}',
                          style: const TextStyle(fontWeight: FontWeight.w600),
                        ),
                        Text(
                          formatMoneyCents(amount, original),
                          style: TextStyle(
                            fontWeight: FontWeight.w700,
                            color: amount < 0 ? const Color(0xFF397455) : null,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: AppSpace.micro),
                    Text(
                      '${evolutionDay(DateTime.parse('${r['date']}').toLocal())} · ${r['entity']}',
                      style: TextStyle(color: appMuted),
                    ),
                    if (raw != amount)
                      Text(
                        'Importe de la operación: ${formatMoneyCents(raw, original)}. La gráfica usa ${formatMoneyCents(amount, original)} de efecto neto o comisión.',
                        style: TextStyle(
                          color: appMuted,
                          fontSize: AppType.caption,
                        ),
                      ),
                    if (original != widget.query.currency)
                      Text(
                        'Equivalente: ${formatMoneyCents(moneyCents(r['converted']), widget.query.currency)}',
                        style: TextStyle(
                          color: appMuted,
                          fontSize: AppType.caption,
                        ),
                      ),
                  ],
                );
              },
            ),
          ),
          if (!busy && error == null && rows.isEmpty)
            const Text('No hay movimientos que formen este punto.'),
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
