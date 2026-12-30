import '../../core/design_tokens.dart';
import 'package:flutter/material.dart';
import '../../core/supabase_client.dart';
import '../../data/productivity_repository.dart'
    show productivityUser, checkProductivityUser;
import '../../utils/money.dart';
import '../../widgets/app_motion.dart';
import '../transactions/transactions_page.dart';
import '../credit_cards/credit_card_movements_page.dart';
import 'planning_logic.dart';

class MovementReviewPage extends StatefulWidget {
  const MovementReviewPage({super.key, this.initialMonth});
  final DateTime? initialMonth;
  @override
  State<MovementReviewPage> createState() => _MovementReviewPageState();
}

class _MovementReviewPageState extends State<MovementReviewPage> {
  late DateTime month;
  final List<Map<String, dynamic>> issues = [];
  Map<String, dynamic>? cursor;
  bool busy = true, more = false, acting = false;
  String? error;
  int revision = 0;
  @override
  void initState() {
    super.initState();
    final now = DateTime.now();
    month = widget.initialMonth == null
        ? DateTime(now.year, now.month)
        : DateTime(widget.initialMonth!.year, widget.initialMonth!.month);
    load();
  }

  @override
  void dispose() {
    revision++;
    super.dispose();
  }

  Future<void> load({bool next = false}) async {
    if (next && busy) return;
    final token = ++revision;
    setState(() {
      busy = true;
      error = null;
      if (!next) {
        issues.clear();
        cursor = null;
      }
    });
    try {
      final uid = productivityUser();
      final raw = Map<String, dynamic>.from(
        await supabase.rpc(
              'app_review_movements_v1',
              params: {
                'p_from': month.toUtc().toIso8601String(),
                'p_until': DateTime(
                  month.year,
                  month.month + 1,
                ).toUtc().toIso8601String(),
                'p_cursor': next ? cursor : null,
              },
            )
            as Map,
      );
      checkProductivityUser(uid);
      if (!mounted || token != revision) return;
      setState(() {
        issues.addAll([
          for (final r in raw['rows'] as List)
            Map<String, dynamic>.from(r as Map),
        ]);
        more = raw['has_more'] == true;
        if (issues.isNotEmpty)
          cursor = {
            'date': issues.last['transaction_date'],
            'key': issues.last['key'],
          };
        busy = false;
      });
    } catch (e) {
      if (mounted && token == revision)
        setState(() {
          busy = false;
          error = '$e';
        });
    }
  }

  Future<void> dismiss(Map<String, dynamic> issue) async {
    final ok = await showAppMotionDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('¿Este movimiento es correcto?'),
        content: const Text(
          'Solo se ocultará este aviso. No se borrarán ni modificarán movimientos. Si cambias los datos relevantes, podría aparecer un aviso nuevo.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Volver'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Marcar como correcto'),
          ),
        ],
      ),
    );
    if (ok != true || !mounted) return;
    setState(() => acting = true);
    try {
      final uid = productivityUser();
      await supabase.from('app_review_dismissals').upsert({
        'user_id': uid,
        'issue_key': issue['key'],
      });
      checkProductivityUser(uid);
      if (mounted)
        setState(() => issues.removeWhere((r) => r['key'] == issue['key']));
    } catch (e) {
      if (mounted)
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text('$e')));
    } finally {
      if (mounted) setState(() => acting = false);
    }
  }

  Future<void> restore() async {
    final ok = await showAppMotionDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Volver a revisar avisos'),
        content: const Text(
          'Se volverán a mostrar todos tus avisos marcados como correctos, en cualquier mes. No cambia movimientos.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Cancelar'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Restaurar avisos'),
          ),
        ],
      ),
    );
    if (ok != true || !mounted) return;
    setState(() => acting = true);
    try {
      final uid = productivityUser();
      await supabase.from('app_review_dismissals').delete().eq('user_id', uid);
      checkProductivityUser(uid);
      if (mounted) await load();
    } catch (e) {
      if (mounted)
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text('$e')));
    } finally {
      if (mounted) setState(() => acting = false);
    }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(
      title: const Text('Revisar movimientos'),
      actions: [
        IconButton(
          onPressed: busy || acting ? null : restore,
          icon: const Icon(Icons.restore),
          tooltip: 'Restaurar avisos descartados',
        ),
        IconButton(
          onPressed: busy || acting ? null : () => load(),
          icon: const Icon(Icons.refresh),
          tooltip: 'Actualizar',
        ),
      ],
    ),
    body: Center(
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 900),
        child: ListView(
          padding: const EdgeInsets.all(AppSpace.md),
          children: [
            const Text(
              'Son avisos para revisar, no pruebas de fraude. Una compra repetida puede ser correcta. No se eliminan movimientos ni se cambian resúmenes automáticamente.',
            ),
            const SizedBox(height: AppSpace.md),
            Row(
              children: [
                IconButton(
                  onPressed: busy || acting
                      ? null
                      : () {
                          setState(
                            () => month = DateTime(month.year, month.month - 1),
                          );
                          load();
                        },
                  icon: const Icon(Icons.chevron_left),
                ),
                Expanded(
                  child: Text(
                    '${month.month.toString().padLeft(2, '0')}/${month.year}',
                    textAlign: TextAlign.center,
                    style: const TextStyle(
                      fontWeight: FontWeight.w700,
                      fontSize: AppType.section,
                    ),
                  ),
                ),
                IconButton(
                  onPressed: busy || acting
                      ? null
                      : () {
                          setState(
                            () => month = DateTime(month.year, month.month + 1),
                          );
                          load();
                        },
                  icon: const Icon(Icons.chevron_right),
                ),
              ],
            ),
            const Text(
              'Posibles duplicados: mismo origen, tipo, moneda, importe y descripción normalizada dentro de 3 días. Categoría: ingresos/gastos normales y compras de tarjeta. Conversión: datos obligatorios ausentes. Se consultan 25 avisos por página.',
            ),
            if (busy) const LinearProgressIndicator(),
            if (error != null)
              Column(
                children: [
                  Text(error!),
                  TextButton(
                    onPressed: () => load(next: issues.isNotEmpty),
                    child: const Text('Reintentar'),
                  ),
                ],
              ),
            if (!busy && error == null && issues.isEmpty)
              const Padding(
                padding: EdgeInsets.all(AppSpace.xl),
                child: Column(
                  children: [
                    Icon(Icons.fact_check_outlined, size: 56),
                    SizedBox(height: AppSpace.md),
                    Text('No hay avisos pendientes en este mes.'),
                  ],
                ),
              ),
            for (final issue in issues)
              Card(
                child: Padding(
                  padding: const EdgeInsets.all(AppSpace.md),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Row(
                        children: [
                          Icon(
                            issue['kind'] == 'duplicate'
                                ? Icons.content_copy_outlined
                                : issue['kind'] == 'category'
                                ? Icons.category_outlined
                                : Icons.currency_exchange,
                          ),
                          const SizedBox(width: AppSpace.sm),
                          Expanded(
                            child: Text(
                              issue['kind'] == 'duplicate'
                                  ? 'Posible duplicado'
                                  : issue['kind'] == 'category'
                                  ? 'Sin categoría'
                                  : 'Conversión incompleta',
                              style: const TextStyle(
                                fontSize: AppType.section,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: AppSpace.sm),
                      Text('${issue['description'] ?? 'Sin descripción'}'),
                      Text(
                        '${planDateText(DateTime.parse('${issue['transaction_date']}').toLocal())} · ${formatMoneyCents(moneyCents(issue['amount']), '${issue['currency']}')}',
                      ),
                      if (issue['kind'] == 'duplicate')
                        for (final peer in issue['matches'] ?? [])
                          Padding(
                            padding: const EdgeInsets.only(top: AppSpace.sm),
                            child: Text(
                              'Se parece al registro del ${planDateText(DateTime.parse('${peer['date']}').toLocal())}: ${peer['description'] ?? 'Sin descripción'} (${peer['key']})',
                            ),
                          ),
                      if (issue['kind'] == 'conversion')
                        const Text(
                          'Revisa la tasa y el importe debitado o recibido en la otra moneda. No se inventa una tasa para corregirlo.',
                        ),
                      const SizedBox(height: AppSpace.sm),
                      SelectableText(
                        'Registro: ${issue['row_key']}',
                        style: const TextStyle(fontSize: AppType.caption),
                      ),
                      Wrap(
                        spacing: AppSpace.sm,
                        children: [
                          TextButton.icon(
                            onPressed: acting || busy
                                ? null
                                : () async {
                                    await Navigator.push(
                                      context,
                                      MaterialPageRoute<void>(
                                        builder: (_) =>
                                            issue['source'] == 'card'
                                            ? CreditCardMovementsPage(
                                                cardId: '${issue['scope']}',
                                              )
                                            : TransactionsPage(
                                                initialAccountId:
                                                    '${issue['scope']}',
                                              ),
                                      ),
                                    );
                                    if (mounted) await load();
                                  },
                            icon: const Icon(Icons.open_in_new),
                            label: const Text('Abrir movimientos'),
                          ),
                          TextButton(
                            onPressed: acting || busy
                                ? null
                                : () => dismiss(issue),
                            child: const Text('Es correcto'),
                          ),
                        ],
                      ),
                      const Text(
                        'En el historial, localiza la fecha y el registro indicados para editarlo o anularlo.',
                        style: TextStyle(fontSize: AppType.caption),
                      ),
                    ],
                  ),
                ),
              ),
            if (more)
              OutlinedButton(
                onPressed: busy || acting ? null : () => load(next: true),
                child: const Text('Cargar 25 avisos más'),
              ),
          ],
        ),
      ),
    ),
  );
}
