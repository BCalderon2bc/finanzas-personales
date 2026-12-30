import '../../core/design_tokens.dart';
import 'package:flutter/material.dart';
import 'package:fl_chart/fl_chart.dart';
import '../../core/supabase_client.dart';
import '../../utils/money.dart';
import '../help/app_help.dart';
import 'tools_repository.dart';
import 'tools_page.dart' show ToolCollectionPage;

class NetworthPage extends StatefulWidget {
  const NetworthPage({super.key});
  @override
  State<NetworthPage> createState() => _NetworthPageState();
}

class _NetworthPageState extends State<NetworthPage> {
  List<ToolRow> current = [], history = [];
  String currency = 'USD';
  String? error;
  bool busy = false;
  @override
  void initState() {
    super.initState();
    load();
  }

  Future<void> load() async {
    setState(() => busy = true);
    try {
      final uid = supabase.auth.currentUser!.id;
      final c = toolRows(await toolRpc('app_networth_current_v1'));
      final h = await supabase
          .from('app_networth_snapshots')
          .select()
          .eq('user_id', uid)
          .order('day', ascending: false)
          .order('id')
          .limit(730);
      if (supabase.auth.currentUser?.id != uid)
        throw StateError('La sesión cambió.');
      if (mounted)
        setState(() {
          current = c;
          history = toolRows(h);
          error = null;
        });
    } catch (e) {
      if (mounted) setState(() => error = '$e');
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  Future<void> capture() async {
    setState(() => busy = true);
    try {
      await toolRpc('app_networth_capture_v1', {
        'p_day': toolDay(DateTime.now()),
      });
      await load();
    } catch (e) {
      if (mounted) setState(() => error = '$e');
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final row = current.where((r) => r['currency'] == currency).firstOrNull;
    final h = history.where((r) => r['currency'] == currency).toList()
      ..sort((a, b) => '${a['day']}'.compareTo('${b['day']}'));
    return GuideScope(
      topic: 'tools_networth',
      ready: !busy,
      child: Scaffold(
        appBar: AppBar(
          title: const Text('Patrimonio histórico'),
          actions: [
            const AppHelpButton(topic: 'tools_networth'),
            IconButton(
              onPressed: busy ? null : load,
              icon: const Icon(Icons.refresh),
            ),
          ],
        ),
        body: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 1000),
            child: ListView(
              padding: const EdgeInsets.all(AppSpace.md),
              children: [
                const GuideAnchor(
                  id: 'intro',
                  child: Text(
                    'Patrimonio = cuentas + bienes estimados + capital por cobrar + saldo neto con personas − tarjetas − capital de préstamos. Los saldos a favor de tarjeta cuentan como activo. Las monedas se mantienen separadas. Los bienes son estimaciones tuyas; no dupliques cuentas ni préstamos por cobrar.',
                  ),
                ),
                if (busy) const LinearProgressIndicator(),
                if (error != null)
                  SelectableText(
                    error!,
                    style: const TextStyle(color: Colors.red),
                  ),
                GuideAnchor(
                  id: 'controls',
                  child: Wrap(
                    spacing: AppSpace.md,
                    runSpacing: AppSpace.sm,
                    crossAxisAlignment: WrapCrossAlignment.center,
                    children: [
                      SegmentedButton<String>(
                        segments: const [
                          ButtonSegment(value: 'USD', label: Text('USD')),
                          ButtonSegment(value: 'NIO', label: Text('C\$')),
                        ],
                        selected: {currency},
                        onSelectionChanged: (s) =>
                            setState(() => currency = s.first),
                      ),
                      FilledButton(
                        onPressed: busy ? null : capture,
                        child: const Text('Guardar situación de hoy'),
                      ),
                      OutlinedButton(
                        onPressed: busy
                            ? null
                            : () async {
                                await Navigator.push(
                                  context,
                                  MaterialPageRoute(
                                    builder: (_) =>
                                        const ToolCollectionPage(kind: 'asset'),
                                  ),
                                );
                                if (mounted) await load();
                              },
                        child: const Text('Mis bienes y activos'),
                      ),
                    ],
                  ),
                ),
                GuideAnchor(
                  id: 'results',
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      if (row != null)
                        Card(
                          child: Padding(
                            padding: const EdgeInsets.all(AppSpace.lg),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.stretch,
                              children: [
                                const Text('Patrimonio actual'),
                                Text(
                                  formatMoneyCents(
                                    moneyCents(row['net']),
                                    currency,
                                  ),
                                  style: const TextStyle(
                                    fontSize: AppType.amount,
                                    fontWeight: FontWeight.bold,
                                  ),
                                ),
                                for (final e in {
                                  'cash': 'Cuentas y efectivo',
                                  'assets': 'Bienes estimados',
                                  'receivable': 'Préstamos por cobrar',
                                  'people': 'Saldo neto con personas',
                                  'cards': 'Saldo de tarjetas',
                                  'loans': 'Capital de préstamos',
                                }.entries)
                                  ListTile(
                                    dense: false,
                                    title: Text(e.value),
                                    trailing: Text(
                                      formatMoneyCents(
                                        moneyCents(row[e.key]),
                                        currency,
                                      ),
                                    ),
                                  ),
                              ],
                            ),
                          ),
                        ),
                      if (h.isEmpty)
                        const Padding(
                          padding: EdgeInsets.all(AppSpace.lg),
                          child: Text(
                            'Guarda la primera captura. No se inventan saldos de meses anteriores.',
                          ),
                        ),
                      if (h.isNotEmpty)
                        Card(
                          child: Padding(
                            padding: const EdgeInsets.all(AppSpace.md),
                            child: Column(
                              children: [
                                const Text(
                                  'Capturas guardadas · hasta 365 capturas por moneda',
                                ),
                                const SizedBox(height: AppSpace.md),
                                SizedBox(
                                  height: 240,
                                  child: LineChart(
                                    LineChartData(
                                      lineTouchData: LineTouchData(
                                        touchTooltipData: LineTouchTooltipData(
                                          getTooltipItems: (spots) => spots
                                              .map(
                                                (s) => LineTooltipItem(
                                                  '${h[s.x.toInt()]['day']}\n${formatMoneyCents(moneyCents((h[s.x.toInt()]['data'] as Map)['net']), currency)}',
                                                  const TextStyle(
                                                    color: Colors.white,
                                                  ),
                                                ),
                                              )
                                              .toList(),
                                        ),
                                      ),
                                      titlesData: const FlTitlesData(
                                        show: false,
                                      ),
                                      borderData: FlBorderData(show: false),
                                      lineBarsData: [
                                        LineChartBarData(
                                          spots: [
                                            for (var i = 0; i < h.length; i++)
                                              FlSpot(
                                                i.toDouble(),
                                                moneyCents(
                                                      (h[i]['data']
                                                          as Map)['net'],
                                                    ) /
                                                    moneyScale,
                                              ),
                                          ],
                                          isCurved: false,
                                          dotData: FlDotData(
                                            show: h.length < 3,
                                          ),
                                          belowBarData: BarAreaData(
                                            show: true,
                                            color: Theme.of(
                                              context,
                                            ).colorScheme.primary.withAlpha(20),
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                ),
                                for (final r in h.reversed.take(12))
                                  ListTile(
                                    title: Text('${r['day']}'),
                                    trailing: Text(
                                      formatMoneyCents(
                                        moneyCents((r['data'] as Map)['net']),
                                        currency,
                                      ),
                                    ),
                                  ),
                              ],
                            ),
                          ),
                        ),
                    ],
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
