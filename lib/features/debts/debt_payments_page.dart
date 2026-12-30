import '../../core/design_tokens.dart';
import '../help/app_help.dart';
import '../../widgets/collapsible_filters.dart';
import '../../widgets/adaptive_layout.dart';
import '../person_accounts/receipt_history.dart';
import 'package:flutter/material.dart';
import '../person_accounts/person_receipts_dialog.dart';
import '../../core/supabase_client.dart';
import '../../utils/money.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import '../../widgets/void_payment_dialog.dart';

class DebtPaymentsPage extends StatefulWidget {
  const DebtPaymentsPage({super.key, required this.debtId});

  final String debtId;

  @override
  State<DebtPaymentsPage> createState() => _DebtPaymentsPageState();
}

class _DebtPaymentsPageState extends State<DebtPaymentsPage> {
  List<Map<String, dynamic>> payments = [];

  String description = '';
  String currency = 'NIO';

  int original = 0;
  int principal = 0;
  int interest = 0;
  int fees = 0;
  int insurance = 0;

  bool loading = true;
  bool saving = false;

  String? error;

  int requestId = 0;
  int receiptRequest = 0;

  ReceiptFilter receiptFilter = ReceiptFilter.all;
  Map<String, int>? receiptCounts;

  @override
  void initState() {
    super.initState();
    loadData();
  }

  @override
  void dispose() {
    requestId++;
    receiptRequest++;
    super.dispose();
  }

  String money(int cents) => formatMoneyCents(cents, currency);

  int countFor(Map<String, dynamic> row) {
    return receiptCounts?['debt_payments/${row['id']}'] ?? 0;
  }

  Future<void> refreshReceiptCounts() async {
    final request = ++receiptRequest;
    final uid = supabase.auth.currentUser?.id;

    if (uid == null) return;

    try {
      final counts = await loadReceiptCounts(
        uid,
        'movement-receipts',
        payments.map((row) => 'debt_payments/${row['id']}'),
      );

      if (!mounted || request != receiptRequest) return;

      setState(() {
        receiptCounts = counts;
      });
    } catch (_) {
      if (!mounted || request != receiptRequest) return;

      setState(() {
        receiptCounts = null;
      });
    }
  }

  Future<void> loadData() async {
    final request = ++requestId;

    if (!mounted) return;

    setState(() {
      loading = true;
      error = null;
    });

    try {
      final user = supabase.auth.currentUser;

      if (user == null) {
        throw Exception('Debes iniciar sesión nuevamente.');
      }

      final debt = await supabase
          .from('debts')
          .select('description, currency, original_amount')
          .eq('id', widget.debtId)
          .eq('user_id', user.id)
          .single();

      final List<Map<String, dynamic>> rows = [];

      // Cargar todos los abonos por bloques de 500.
      for (var offset = 0; ; offset += 500) {
        final result = await supabase
            .from('debt_payments')
            .select(
              'id, principal_amount, interest_amount, fee_amount, '
              'insurance_amount, currency, payment_date, reference, '
              'linked_transaction_id, is_voided, void_reason, voided_at',
            )
            .eq('debt_id', widget.debtId)
            .eq('user_id', user.id)
            .order('payment_date', ascending: false)
            .order('id')
            .range(offset, offset + 499);

        final page = List<Map<String, dynamic>>.from(result);

        rows.addAll(page);

        if (page.length < 500) break;
      }

      int capital = 0;
      int interests = 0;
      int commissions = 0;
      int insuranceTotal = 0;

      final debtCurrency = debt['currency'].toString();

      for (final payment in rows) {
        if (payment['is_voided'] == true) continue;

        if (payment['currency'] != debtCurrency) {
          throw StateError('Hay un abono con moneda diferente a la deuda.');
        }

        capital += moneyCents(payment['principal_amount']);
        interests += moneyCents(payment['interest_amount']);
        commissions += moneyCents(payment['fee_amount']);

        insuranceTotal += moneyCents(payment['insurance_amount'] ?? 0);
      }

      final originalAmount = moneyCents(debt['original_amount']);

      if (!mounted || request != requestId) return;

      setState(() {
        description = debt['description']?.toString() ?? '';
        currency = debtCurrency;

        original = originalAmount;
        payments = rows;

        principal = capital;
        interest = interests;
        fees = commissions;
        insurance = insuranceTotal;

        loading = false;
      });

      await refreshReceiptCounts();
    } catch (e) {
      if (!mounted || request != requestId) return;

      setState(() {
        error = e.toString();
        loading = false;
      });
    }
  }

  Future<void> voidPayment(Map<String, dynamic> payment) async {
    if (loading || saving || payment['is_voided'] == true) return;

    final reason = await showDialog<String>(
      context: context,
      builder: (_) => const VoidPaymentDialog(),
    );

    if (reason == null || !mounted || loading || saving) return;

    setState(() {
      saving = true;
    });

    try {
      await supabase.rpc(
        'void_debt_payment',
        params: {
          'p_debt_id': widget.debtId,
          'p_payment_id': payment['id'],
          'p_reason': reason,
        },
      );

      if (!mounted) return;

      ScaffoldMessenger.of(
        context,
      ).showSnackBar(const SnackBar(content: Text('Abono anulado.')));

      await loadData();
    } on PostgrestException catch (e) {
      if (!mounted) return;

      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('No se pudo anular: ${e.message}')),
      );
    } catch (e) {
      if (!mounted) return;

      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text('No se pudo anular: $e')));
    } finally {
      if (mounted) {
        setState(() {
          saving = false;
        });
      }
    }
  }

  Future<void> deleteVoidedPayment(Map<String, dynamic> payment) async {
    if (loading || saving || payment['is_voided'] != true) return;

    final confirmed =
        await showDialog<bool>(
          context: context,
          builder: (c) => AlertDialog(
            title: const Text('Eliminar abono anulado'),
            content: const Text(
              'Este abono ya está anulado y no afecta los saldos. '
              '¿Deseas eliminarlo permanentemente del historial?',
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(c, false),
                child: const Text('Cancelar'),
              ),
              FilledButton(
                onPressed: () => Navigator.pop(c, true),
                child: const Text('Eliminar'),
              ),
            ],
          ),
        ) ??
        false;

    if (!confirmed || !mounted || loading || saving) return;

    final user = supabase.auth.currentUser;

    if (user == null) return;

    setState(() {
      saving = true;
    });

    try {
      final deletedId = await supabase.rpc(
        'app_delete_void_debt_payment_v1',
        params: {
          'p_payment_id': payment['id'],
          'p_debt_id': widget.debtId,
          'p_confirmation': 'ELIMINAR',
        },
      );
      if (supabase.auth.currentUser?.id != user.id) {
        throw StateError('La sesión cambió.');
      }
      if (deletedId != payment['id']) {
        throw StateError(
          'No se confirmó la eliminación. Actualiza el historial.',
        );
      }

      if (!mounted) return;

      ScaffoldMessenger.of(
        context,
      ).showSnackBar(const SnackBar(content: Text('Abono anulado eliminado.')));

      await loadData();
    } on PostgrestException catch (e) {
      if (!mounted) return;

      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('No se pudo eliminar: ${e.message}')),
      );
    } catch (e) {
      if (!mounted) return;

      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text('No se pudo eliminar: $e')));
    } finally {
      if (mounted) {
        setState(() {
          saving = false;
        });
      }
    }
  }

  Widget amountRow(String label, int amount, {bool bold = false}) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: AppSpace.micro),
      child: Row(
        children: [
          Expanded(child: Text(label)),
          const SizedBox(width: AppSpace.sm),
          Flexible(
            child: Text(
              money(amount),
              textAlign: TextAlign.right,
              style: TextStyle(
                fontWeight: bold ? FontWeight.bold : FontWeight.normal,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget paymentCard(Map<String, dynamic> payment) {
    final date = DateTime.tryParse('${payment['payment_date']}')?.toLocal();

    final dateText = date == null
        ? 'Fecha no disponible'
        : '${date.day.toString().padLeft(2, '0')}/'
              '${date.month.toString().padLeft(2, '0')}/'
              '${date.year}';

    final capital = moneyCents(payment['principal_amount']);
    final interests = moneyCents(payment['interest_amount']);
    final commissions = moneyCents(payment['fee_amount']);

    final insuranceAmount = moneyCents(payment['insurance_amount'] ?? 0);

    final reference = payment['reference']?.toString().trim() ?? '';

    final voided = payment['is_voided'] == true;

    return Card(
      child: Padding(
        padding: const EdgeInsets.all(AppSpace.md),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(dateText, style: Theme.of(context).textTheme.titleMedium),

            if (voided) ...[
              Text(
                'Abono anulado',
                style: TextStyle(
                  color: Theme.of(context).colorScheme.error,
                  fontWeight: FontWeight.bold,
                ),
              ),
              Text('Motivo: ${payment['void_reason'] ?? 'No especificado'}'),
              const Text('Sin efecto en los saldos ni en los totales.'),
            ],

            const SizedBox(height: AppSpace.sm),

            amountRow('Capital', capital),
            amountRow('Intereses', interests),
            amountRow('Seguro', insuranceAmount),

            amountRow(
              'Otros cargos y comisiones',
              commissions - insuranceAmount,
            ),

            const Divider(),

            amountRow(
              'Total del abono',
              capital + interests + commissions,
              bold: true,
            ),

            if (reference.isNotEmpty) ...[
              const SizedBox(height: AppSpace.sm),
              SelectableText('Referencia: $reference'),
            ],

            MovementReceiptsButton(
              table: 'debt_payments',
              record: payment,
              count: countFor(payment),
              onClosed: refreshReceiptCounts,
            ),

            if (payment['linked_transaction_id'] != null) ...[
              const Text('Movimiento existente asociado'),

              MovementReceiptsButton(
                table: 'transactions',
                record: {'id': payment['linked_transaction_id']},
              ),
            ],

            if (!voided)
              Align(
                alignment: Alignment.centerRight,
                child: TextButton.icon(
                  onPressed: saving ? null : () => voidPayment(payment),
                  icon: const Icon(Icons.cancel_outlined),
                  label: const Text('Anular abono'),
                  style: TextButton.styleFrom(
                    foregroundColor: Theme.of(context).colorScheme.error,
                  ),
                ),
              )
            else
              Align(
                alignment: Alignment.centerRight,
                child: TextButton.icon(
                  onPressed: saving ? null : () => deleteVoidedPayment(payment),
                  icon: const Icon(Icons.delete_outline),
                  label: const Text('Eliminar abono'),
                  style: TextButton.styleFrom(
                    foregroundColor: Theme.of(context).colorScheme.error,
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return GuideScope(
      topic: 'debt_payments',
      ready: !loading && !saving,
      child: Scaffold(
        appBar: AppBar(
          title: GuideAnchor(
            id: 'title',
            child: const Text('Historial de abonos'),
          ),
          actions: [
            const AppHelpButton(topic: 'debt_payments'),
            IconButton(
              tooltip: 'Actualizar',
              onPressed: loading || saving ? null : loadData,
              icon: const Icon(Icons.refresh),
            ),
          ],
        ),
        body: GuideAnchor(
          id: 'overview',
          child: PageFrame(
            maxWidth: 960,
            child: loading
                ? const Center(child: CircularProgressIndicator())
                : error != null
                ? Center(
                    child: SingleChildScrollView(
                      padding: const EdgeInsets.all(AppSpace.lg),
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          const Text('No se pudo cargar el historial.'),
                          SelectableText(error!),
                          TextButton(
                            onPressed: loadData,
                            child: const Text('Reintentar'),
                          ),
                        ],
                      ),
                    ),
                  )
                : RefreshIndicator(
                    onRefresh: loadData,
                    child: ListView(
                      physics: const AlwaysScrollableScrollPhysics(),
                      padding: const EdgeInsets.all(AppSpace.md),
                      children: [
                        Text(
                          description,
                          style: Theme.of(context).textTheme.headlineSmall,
                        ),

                        const SizedBox(height: AppSpace.md),

                        Card(
                          child: Padding(
                            padding: const EdgeInsets.all(AppSpace.md),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.stretch,
                              children: [
                                amountRow('Capital original', original),
                                amountRow('Capital abonado', principal),
                                amountRow(
                                  'Capital pendiente',
                                  original - principal,
                                  bold: true,
                                ),

                                const Divider(),

                                amountRow('Intereses pagados', interest),
                                amountRow('Seguro pagado', insurance),
                                amountRow(
                                  'Otros cargos y comisiones',
                                  fees - insurance,
                                ),
                                amountRow(
                                  'Total pagado',
                                  principal + interest + fees,
                                  bold: true,
                                ),
                              ],
                            ),
                          ),
                        ),

                        const Padding(
                          padding: EdgeInsets.symmetric(vertical: AppSpace.sm),
                          child: Text(
                            'El capital pendiente no incluye intereses '
                            'ni comisiones por pagar.',
                          ),
                        ),

                        Text('${payments.length} abonos registrados'),

                        const SizedBox(height: AppSpace.sm),

                        if (payments.isEmpty)
                          const Padding(
                            padding: EdgeInsets.all(AppSpace.lg),
                            child: Text(
                              'Esta deuda todavía no tiene abonos.',
                              textAlign: TextAlign.center,
                            ),
                          ),

                        if (receiptCounts != null)
                          CollapsibleFilters(
                            children: [
                              ReceiptFilterField(
                                value: receiptFilter,
                                onChanged: (value) {
                                  setState(() {
                                    receiptFilter = value;
                                  });
                                },
                              ),
                            ],
                          ),

                        ...payments
                            .where(
                              (p) =>
                                  receiptCounts == null ||
                                  receiptFilter.matches(countFor(p)),
                            )
                            .map(paymentCard),
                      ],
                    ),
                  ),
          ),
        ),
      ),
    );
  }
}
