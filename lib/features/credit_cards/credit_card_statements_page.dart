import '../../core/design_tokens.dart';
import '../../widgets/responsive_app_bar.dart';

import 'dart:convert';
import 'dart:math';

import 'package:flutter/material.dart';

import '../../core/status_colors.dart';
import '../../core/app_theme.dart' show appMuted;
import '../../core/supabase_client.dart';
import '../../data/card_statement_repository.dart';
import '../../data/card_statement_pdf.dart';
import '../../utils/money.dart';
import '../../widgets/adaptive_layout.dart';
import 'statement_history_logic.dart';
import 'statement_charges_panel.dart';

import '../person_accounts/receipt_draft_field.dart';
import '../person_accounts/person_receipts_dialog.dart';
import '../help/app_help.dart';

import 'zero_plans_page.dart';
import 'statement_credit_dialog.dart';
import 'credit_card_statement_form.dart';
import 'credit_card_face.dart';
import 'register_statement_payment.dart';
import 'credit_card_balances.dart';

class CreditCardStatementsPage extends StatefulWidget {
  const CreditCardStatementsPage({super.key, required this.card});

  final Map<String, dynamic> card;

  @override
  State<CreditCardStatementsPage> createState() =>
      _CreditCardStatementsPageState();
}

class _CreditCardStatementsPageState extends State<CreditCardStatementsPage> {
  final pendingCredits = <String, String>{};

  CardStatementData? data;

  bool loading = true;
  bool saving = false;
  bool showHistory = false;
  int? historyYear, historyMonth;
  int historyLimit = 25;

  String? error;

  int requestId = 0;

  String get cardId => '${widget.card['id']}';

  String get cardLabel {
    final digits = '${widget.card['card_reference'] ?? ''}'.replaceAll(
      RegExp(r'\D'),
      '',
    );
    final ending = digits.length >= 4
        ? digits.substring(digits.length - 4)
        : 'Sin terminación';
    final name = cardBankName(widget.card).trim();
    return '${name.isEmpty ? 'Tarjeta' : name} · ••$ending';
  }

  String get bank => cardBankKey(cardBankName(widget.card));

  String operationId() {
    final r = Random.secure();
    final bytes = List.generate(16, (_) => r.nextInt(256));

    bytes[6] = (bytes[6] & 15) | 64;
    bytes[8] = (bytes[8] & 63) | 128;

    // UUID de la misma operación se conserva si se pierde la respuesta.
    final h = bytes.map((b) => b.toRadixString(16).padLeft(2, '0')).join();

    return '${h.substring(0, 8)}-'
        '${h.substring(8, 12)}-'
        '${h.substring(12, 16)}-'
        '${h.substring(16, 20)}-'
        '${h.substring(20)}';
  }

  @override
  void initState() {
    super.initState();
    load();
  }

  void message(String text) {
    if (!mounted) return;

    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(text)));
  }

  String owner() {
    final id = supabase.auth.currentUser?.id;

    if (id == null) {
      throw StateError('Debes iniciar sesión.');
    }

    return id;
  }

  void sameOwner(String id) {
    if (supabase.auth.currentUser?.id != id) {
      throw StateError('La sesión cambió. Abre nuevamente la pantalla.');
    }
  }

  Future<void> load() async {
    final request = ++requestId;

    if (!mounted) return;

    setState(() {
      loading = true;
      error = null;
    });

    try {
      final userId = owner();
      final result = await loadCardStatements(userId);
      sameOwner(userId);

      if (!mounted || request != requestId) return;

      setState(() {
        data = result;
        loading = false;
      });
    } catch (e) {
      if (mounted && request == requestId) {
        setState(() {
          error = '$e';
          loading = false;
        });
      }
    }
  }

  Future<void> perform(Future<void> Function(String) action) async {
    if (loading || saving) return;

    setState(() => saving = true);

    try {
      await action(owner());

      if (mounted) {
        await load();
      }
    } catch (e) {
      message('No se pudo completar: $e');
    } finally {
      if (mounted) {
        setState(() => saving = false);
      }
    }
  }

  String documentId(Map<String, dynamic> statement) =>
      '${statement['statement_group_id'] ?? statement['id']}';

  Future<void> edit([Map<String, dynamic>? statement]) =>
      perform((userId) async {
        final editable = statement == null
            ? <Map<String, dynamic>>[]
            : [
                statement,
                for (final row in data!.statements)
                  if (row['id'] != statement['id'] &&
                      row['credit_card_id'] == statement['credit_card_id'] &&
                      documentId(row) == documentId(statement) &&
                      row['is_archived'] != true &&
                      row['is_voided'] != true)
                    row,
              ];

        final result = await showDialog<Map<String, dynamic>?>(
          context: context,
          builder: (_) =>
              CreditCardStatementForm(statements: editable, bank: bank),
        );

        if (result == null || !mounted) return;

        sameOwner(userId);

        final folderId = await supabase.rpc(
          'save_credit_card_statement_with_bonifiable',
          params: {
            'p_card_id': cardId,
            'p_closing_date': result['closing_date'],
            'p_bonus_payment_date': result['bonus_payment_date'],
            'p_due_date': result['due_date'],
            'p_notes': result['notes'],
            'p_rows': result['rows'],
            'p_edit_id': statement?['id'],
          },
        );

        if (!mounted) return;

        sameOwner(userId);

        await attachFinancialReceipt(
          context,
          result[receiptDraftKey] as PendingReceipt?,
          userId,
          'credit_card_statements',
          folderId,
        );

        message('Estado de cuenta guardado.');
      });

  Future<void> openStatementFiles(
    List<Map<String, dynamic>> group, {
    bool readOnly = false,
  }) {
    owner();
    final documents = <String, bool>{};

    for (final row in group) {
      final id = documentId(row);

      documents[id] =
          !readOnly && (documents[id] == true || row['is_voided'] != true);
    }

    final target =
        group.where(isCurrentStatement).firstOrNull ??
        group.where((row) => row['is_voided'] != true).firstOrNull ??
        group.first;

    return showDialog<void>(
      context: context,
      builder: (_) => PersonReceiptsDialog.statement(
        entryId: documentId(target),
        statementDocuments: documents,
      ),
    );
  }

  Future<void> credit(Map<String, dynamic> s) => perform((userId) async {
    final result = await showDialog<Map<String, dynamic>?>(
      context: context,
      builder: (_) => StatementCreditDialog(statement: s, data: data!),
    );

    if (result == null || !mounted) return;

    sameOwner(userId);

    final params = <String, dynamic>{'p_statement_id': s['id'], ...result};

    final key = '$userId:${jsonEncode(params)}';

    final id = pendingCredits.putIfAbsent(key, operationId);

    await supabase.rpc(
      'register_card_statement_credit',
      params: {'p_id': id, ...params},
    );

    pendingCredits.remove(key);

    message('Reversión aplicada. No se debitó ninguna cuenta bancaria.');
  });

  Future<void> removeCredit(Map<String, dynamic> c) => perform((userId) async {
    final yes = await confirm(
      'Quitar aplicación al corte',
      'Se restaurará el pendiente de este corte. '
          'El reembolso seguirá registrado y la deuda total no cambiará. '
          'Si el reembolso era incorrecto, después puedes anularlo '
          'en el historial de movimientos.',
    );

    if (!yes || !mounted) return;

    sameOwner(userId);

    await supabase.rpc(
      'remove_card_statement_credit',
      params: {'p_id': c['id']},
    );
  });

  Future<void> pay(Map<String, dynamic> s, int cents) =>
      perform((userId) async {
        if (await registerStatementPayment(
          context,
          userId,
          s,
          initialAmountCents: cents,
        )) {
          message('Pago registrado.');
        }
      });

  Future<void> assign(Map<String, dynamic> s) => perform((userId) async {
    final used = data!.links.map((l) => '${l['payment_id']}').toSet();

    final available =
        data!.payments
            .where(
              (p) =>
                  p['is_voided'] != true &&
                  p['transaction_type'] == 'payment' &&
                  '${p['credit_card_id']}' == cardId &&
                  p['currency'] == s['currency'] &&
                  !used.contains('${p['id']}'),
            )
            .toList()
          ..sort(
            (a, b) => '${b['transaction_date']}'.compareTo(
              '${a['transaction_date']}',
            ),
          );

    if (available.isEmpty) {
      message('No hay pagos registrados sin asignar en esta moneda.');
      return;
    }

    final selected = await showDialog<String>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Vincular un pago ya registrado'),
        content: SizedBox(
          width: 440,
          height: MediaQuery.sizeOf(context).height * .45,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              const Text(
                'Elige solo un pago que no esté descontado '
                'del saldo al corte. Vincularlo no vuelve a '
                'descontar dinero de tu cuenta.',
              ),
              const SizedBox(height: AppSpace.md),
              Expanded(
                child: ListView(
                  children: available
                      .map(
                        (p) => ListTile(
                          title: Text(
                            cardMoney(
                              moneyCents(p['amount']),
                              '${p['currency']}',
                            ),
                          ),
                          subtitle: Text(
                            '${shortStatementDate(p['transaction_date'])} '
                            '· ${p['reference'] ?? 'Sin referencia'}',
                          ),
                          onTap: () =>
                              Navigator.pop(dialogContext, '${p['id']}'),
                        ),
                      )
                      .toList(),
                ),
              ),
            ],
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext),
            child: const Text('Cancelar'),
          ),
        ],
      ),
    );

    if (selected == null || !mounted) return;

    sameOwner(userId);

    await supabase.rpc(
      'assign_credit_card_statement_payment',
      params: {'p_statement_id': s['id'], 'p_payment_id': selected},
    );

    message('Pago vinculado al corte.');
  });

  Future<void> unlink(String paymentId) => perform((userId) async {
    final yes = await confirm(
      'Quitar vínculo',
      'El pago seguirá registrado y descontado de su cuenta. '
          'Solo dejará de aplicarse a este corte.',
    );

    if (!yes || !mounted) return;

    sameOwner(userId);

    await supabase.rpc(
      'unassign_credit_card_statement_payment',
      params: {'p_payment_id': paymentId},
    );
  });

  Future<bool> confirm(String title, String text) async {
    return await showDialog<bool>(
          context: context,
          builder: (c) => AlertDialog(
            title: Text(title),
            content: Text(text),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(c, false),
                child: const Text('Cancelar'),
              ),
              FilledButton(
                onPressed: () => Navigator.pop(c, true),
                child: const Text('Confirmar'),
              ),
            ],
          ),
        ) ??
        false;
  }

  Future<void> voidStatement(Map<String, dynamic> s) => perform((userId) async {
    final yes = await confirm(
      'Anular corte en ${currencyName(s)}',
      'Esta moneda pasará al historial. '
          'Los pagos registrados siguen aplicados a la deuda de la tarjeta.',
    );

    if (!yes || !mounted) return;

    sameOwner(userId);

    await supabase.rpc(
      'void_credit_card_statement',
      params: {'p_statement_id': s['id']},
    );
  });

  String currencyName(Map<String, dynamic> row) => switch (row['currency']) {
    'NIO' => 'córdobas',
    'USD' => 'dólares',
    final value => '$value',
  };

  String? interestLabelFor(String currency) {
    final raw = switch (currency) {
      'NIO' =>
        widget.card['annual_interest_rate_nio'] ??
            widget.card['interest_rate_nio'] ??
            widget.card['annual_interest_rate'],
      'USD' =>
        widget.card['annual_interest_rate_usd'] ??
            widget.card['interest_rate_usd'] ??
            widget.card['annual_interest_rate'],
      _ => widget.card['annual_interest_rate'],
    };

    final rate = switch (raw) {
      num v => v.toDouble(),
      String s => double.tryParse(s.replaceAll('%', '').trim()),
      _ => null,
    };

    if (rate == null || rate <= 0) return null;

    final formatted = rate == rate.roundToDouble()
        ? rate.toStringAsFixed(0)
        : rate.toStringAsFixed(2);

    return 'Tasa anual · $formatted% $currency';
  }

  Widget dates(Map<String, dynamic> row) => Wrap(
    spacing: AppSpace.lg,
    runSpacing: AppSpace.micro,
    children: [
      Text('Corte · ${shortStatementDate(row['closing_date'])}'),
      Text('Fecha máxima de pago · ${shortStatementDate(row['due_date'])}'),
      if (row['bonus_payment_date'] != null)
        Text(
          'Para bonificar · '
          '${shortStatementDate(row['bonus_payment_date'])}',
        ),
    ],
  );

  Widget statementCard(
    List<Map<String, dynamic>> group,
    List<Map<String, dynamic>> visible, {
    bool readOnly = false,
  }) {
    final first = visible.first;

    final current = visible.where(isCurrentStatement).toList();

    final sharedDates = visible.every(
      (row) =>
          row['closing_date'] == first['closing_date'] &&
          row['due_date'] == first['due_date'] &&
          row['bonus_payment_date'] == first['bonus_payment_date'],
    );

    final sharedNotes = visible.every((row) => row['notes'] == first['notes']);

    final sharedEdit =
        current.isNotEmpty &&
        current.every((row) => documentId(row) == documentId(current.first));

    final note = first['notes']?.toString().trim() ?? '';

    return Card(
      key: ValueKey(documentId(group.first)),
      margin: const EdgeInsets.only(bottom: AppSpace.md),
      child: Padding(
        padding: const EdgeInsets.all(AppSpace.md),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              'Estado de cuenta',
              style: Theme.of(context).textTheme.titleLarge,
            ),
            if (sharedDates) ...[
              const SizedBox(height: AppSpace.sm),
              dates(first),
            ],
            const SizedBox(height: AppSpace.sm),
            Wrap(
              spacing: AppSpace.sm,
              children: [
                OutlinedButton.icon(
                  onPressed: saving
                      ? null
                      : () => openStatementFiles(group, readOnly: readOnly),
                  icon: const Icon(Icons.attach_file),
                  label: const Text('Documento del banco'),
                ),
                if (sharedEdit && !readOnly)
                  TextButton.icon(
                    onPressed: saving ? null : () => edit(current.first),
                    icon: const Icon(Icons.edit_outlined),
                    label: Text(
                      group.length == current.length
                          ? 'Editar corte'
                          : 'Editar ${currencyName(current.first)}',
                    ),
                  ),
              ],
            ),
            if (sharedNotes && note.isNotEmpty)
              Padding(
                padding: const EdgeInsets.only(top: AppSpace.sm),
                child: Text('Notas · $note'),
              ),
            const SizedBox(height: AppSpace.md),
            AdaptiveColumns(
              minColumnWidth: 330,
              children: [
                for (final row in visible)
                  currencyPanel(
                    row,
                    showDates: !sharedDates,
                    showNotes: !sharedNotes,
                    editSeparately: !sharedEdit,
                    showPlanLink: row == first && !readOnly,
                    readOnly: readOnly,
                  ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Widget currencyPanel(
    Map<String, dynamic> s, {
    required bool showDates,
    required bool showNotes,
    required bool editSeparately,
    required bool showPlanLink,
    bool readOnly = false,
  }) {
    final p = data!.progress(s);
    final currency = '${s['currency']}';

    final balanceCaption = switch (bank) {
      'avanz' => 'Pago de contado informado',
      'bac' || 'ficohsa' || 'lafise' => 'Importe registrado del corte',
      _ => 'Saldo al corte',
    };

    final current = isCurrentStatement(s);

    final status = s['is_voided'] == true
        ? 'Anulado'
        : s['is_archived'] == true
        ? 'Histórico'
        : p.settled
        ? 'Cubierto'
        : 'Vigente';

    final paymentsById = {
      for (final row in data!.payments) '${row['id']}': row,
    };
    final links =
        data!.links
            .where((l) => '${l['statement_id']}' == '${s['id']}')
            .toList()
          ..sort(
            (
              a,
              b,
            ) => '${paymentsById['${b['payment_id']}']?['transaction_date'] ?? ''}'
                .compareTo(
                  '${paymentsById['${a['payment_id']}']?['transaction_date'] ?? ''}',
                ),
          );

    final theme = Theme.of(context);

    final stateColor = appDueColor(
      DateTime.tryParse('${s['due_date']}'),
      settled: p.settled,
      inactive: !current,
    );

    final name = currencyName(s);
    final interestText = readOnly ? null : interestLabelFor(currency);

    return DecoratedBox(
      key: ValueKey(s['id']),
      decoration: BoxDecoration(
        color: stateColor.withValues(alpha: .06),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: stateColor.withValues(alpha: .3)),
      ),
      child: Padding(
        padding: const EdgeInsets.all(AppSpace.md),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        '${name[0].toUpperCase()}'
                        '${name.substring(1)} · $currency',
                        style: theme.textTheme.titleMedium,
                      ),
                      Text(
                        status,
                        style: theme.textTheme.bodySmall?.copyWith(
                          color: stateColor,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                      if (interestText != null)
                        Text(
                          interestText,
                          style: theme.textTheme.bodySmall?.copyWith(
                            color: appMuted,
                          ),
                        ),
                    ],
                  ),
                ),
                if (current && !readOnly)
                  PopupMenuButton<VoidCallback>(
                    tooltip: 'Más acciones en $name',
                    enabled: !saving,
                    onSelected: (action) => action(),
                    itemBuilder: (_) => [
                      PopupMenuItem<VoidCallback>(
                        value: () => assign(s),
                        child: const Text('Vincular pago existente'),
                      ),
                      PopupMenuItem<VoidCallback>(
                        value: () => credit(s),
                        child: const Text('Aplicar reversión'),
                      ),
                      if (editSeparately)
                        PopupMenuItem<VoidCallback>(
                          value: () => edit(s),
                          child: const Text('Editar esta moneda'),
                        ),
                      PopupMenuItem<VoidCallback>(
                        value: () => voidStatement(s),
                        child: const Text('Anular esta moneda'),
                      ),
                    ],
                  ),
              ],
            ),
            const SizedBox(height: AppSpace.md),
            Text('Mínimo pendiente', style: theme.textTheme.bodyMedium),
            Text(
              s['minimum_due'] == null
                  ? 'Sin registrar'
                  : cardMoney(p.minimumRemaining, currency),
              style: theme.textTheme.headlineSmall?.copyWith(
                fontWeight: FontWeight.w700,
              ),
            ),
            if (showDates) ...[const SizedBox(height: AppSpace.sm), dates(s)],
            const SizedBox(height: AppSpace.sm),
            if (moneyCents(s['bonifiable_interest_due'] ?? 0) > 0)
              Text(
                'Intereses bonificables · '
                '${cardMoney(moneyCents(s['bonifiable_interest_due']), currency)} '
                '· ${switch (s['bonifiable_interest_status']) {
                  'bonified' => 'Bonificados',
                  'recorded' => 'Cobro registrado',
                  _ => 'Pendientes',
                }}',
              ),
            if (s['charges_interest_due'] != null)
              Text(
                'Cargos e intereses · '
                '${cardMoney(moneyCents(s['charges_interest_due']), currency)}',
              ),
            if (s['intra_financing_due'] != null)
              Text(
                'Intrafinanciamientos · '
                '${cardMoney(moneyCents(s['intra_financing_due']), currency)}',
              ),
            Text('$balanceCaption · ${cardMoney(p.balance, currency)}'),
            Text(
              'Pendiente según vínculos · ${cardMoney(p.remaining, currency)}',
              style: theme.textTheme.bodySmall,
            ),
            Text(
              'Pagado y vinculado · ${cardMoney(p.paid, currency)}',
              style: theme.textTheme.titleMedium,
            ),
            if (readOnly)
              const Padding(
                padding: EdgeInsets.only(top: AppSpace.sm),
                child: Text(
                  'Los cargos e intereses informados son parte del detalle del banco; no se suman otra vez al saldo. El pendiente usa los vínculos conservados, no una fotografía del día del cierre.',
                ),
              ),
            if (!p.known)
              Text(
                'Revisa los pagos o reversiones vinculados a esta moneda.',
                style: TextStyle(color: theme.colorScheme.error),
              ),
            if (p.excessLinked > 0)
              Text(
                'Pagos por encima del saldo del corte · '
                '${cardMoney(p.excessLinked, currency)}',
              ),
            if (showNotes && (s['notes']?.toString().trim() ?? '').isNotEmpty)
              Padding(
                padding: const EdgeInsets.only(top: AppSpace.sm),
                child: Text('Notas · ${s['notes']}'),
              ),
            if (!readOnly &&
                current &&
                ((p.minimumRemaining ?? 0) > 0 || (p.remaining ?? 0) > 0)) ...[
              const SizedBox(height: AppSpace.md),
              Wrap(
                spacing: AppSpace.sm,
                runSpacing: AppSpace.sm,
                children: [
                  if (p.minimumRemaining != null && p.minimumRemaining! > 0)
                    OutlinedButton(
                      onPressed: saving
                          ? null
                          : () => pay(s, p.minimumRemaining!),
                      child: const Text('Pagar mínimo'),
                    ),
                  if (p.remaining != null && p.remaining! > 0)
                    FilledButton(
                      onPressed: saving ? null : () => pay(s, p.remaining!),
                      child: const Text('Pagar pendiente'),
                    ),
                ],
              ),
            ],
            ExpansionTile(
              tilePadding: EdgeInsets.zero,
              childrenPadding: const EdgeInsets.only(bottom: AppSpace.sm),
              expandedCrossAxisAlignment: CrossAxisAlignment.start,
              initiallyExpanded: readOnly,
              title: const Text('Desglose del corte'),
              children: [
                Text(
                  'Mínimo informado · '
                  '${s['minimum_due'] == null ? 'Sin registrar' : cardMoney(moneyCents(s['minimum_due']), currency)}',
                ),
                if (statementShowsOverdue(bank) && s['overdue_due'] != null)
                  Text(
                    'Pago atrasado informado · '
                    '${cardMoney(moneyCents(s['overdue_due']), currency)}',
                  ),
                Text('Pagos vinculados · ${cardMoney(p.paid, currency)}'),
                if (p.balanceCredit > 0)
                  Text(
                    'Reversiones al saldo · '
                    '${cardMoney(p.balanceCredit, currency)}',
                  ),
                if (p.minimumCredit > 0)
                  Text(
                    'Reversiones al mínimo · '
                    '${cardMoney(p.minimumCredit, currency)}',
                  ),
                if (showPlanLink)
                  TextButton.icon(
                    onPressed: saving
                        ? null
                        : () async {
                            await Navigator.push<void>(
                              context,
                              MaterialPageRoute<void>(
                                builder: (_) =>
                                    ZeroPlansPage(card: widget.card),
                              ),
                            );

                            if (mounted) {
                              await load();
                            }
                          },
                    icon: const Icon(Icons.calendar_month_outlined),
                    label: const Text('Ver cuotas y planes tasa cero'),
                  ),
              ],
            ),
            if (data!.credits.any(
              (c) => '${c['statement_id']}' == '${s['id']}',
            ))
              ExpansionTile(
                tilePadding: EdgeInsets.zero,
                initiallyExpanded: readOnly,
                title: const Text('Reversiones del corte'),
                children: data!.credits
                    .where((c) => '${c['statement_id']}' == '${s['id']}')
                    .map((c) {
                      final rows = data!.payments.where(
                        (t) => '${t['id']}' == '${c['refund_id']}',
                      );

                      final t = rows.isEmpty ? null : rows.first;

                      final creditStatus = c['is_removed'] == true
                          ? 'Aplicación retirada'
                          : t == null
                          ? 'Revisar'
                          : t['is_voided'] == true
                          ? 'Reembolso anulado'
                          : 'Aplicada';

                      return ListTile(
                        contentPadding: EdgeInsets.zero,
                        title: Text(
                          '${t?['description'] ?? 'Reversión'} '
                          '· $creditStatus',
                        ),
                        subtitle: Text(
                          'Saldo: ${cardMoney(moneyCents(c['balance_credit']), currency)} '
                          '· Mínimo: ${cardMoney(moneyCents(c['minimum_credit']), currency)}',
                        ),
                        leading: t == null
                            ? null
                            : MovementReceiptsButton(
                                table: 'credit_card_transactions',
                                record: t,
                                iconOnly: true,
                              ),
                        trailing: (readOnly || c['is_removed'] == true)
                            ? null
                            : IconButton(
                                tooltip: 'Quitar aplicación al corte',
                                onPressed: saving
                                    ? null
                                    : () => removeCredit(c),
                                icon: const Icon(Icons.link_off),
                              ),
                      );
                    })
                    .toList(),
              ),
            StatementChargesPanel(
              key: ValueKey('charges-${s['id']}'),
              statement: s,
              statements: data!.statements,
              initiallyExpanded: readOnly,
            ),
            if (readOnly && links.isEmpty)
              const Padding(
                padding: EdgeInsets.symmetric(vertical: AppSpace.md),
                child: Text(
                  'No hay pagos vinculados a este corte. Un pago registrado sin vínculo no se incluye en lo pagado aquí.',
                ),
              ),
            if (readOnly && s['charges_interest_due'] == null)
              const Text(
                'Cargos e intereses informados en el formulario: sin registrar. Consulta los cobros guardados como movimientos en Intereses y cargos cobrados.',
              ),
            if (links.isNotEmpty)
              ExpansionTile(
                tilePadding: EdgeInsets.zero,
                initiallyExpanded: readOnly,
                title: const Text('Pagos vinculados'),
                children: links.map((l) {
                  final rows = data!.payments.where(
                    (p) => '${p['id']}' == '${l['payment_id']}',
                  );

                  final tx = rows.isEmpty ? null : rows.first;

                  return ListTile(
                    contentPadding: EdgeInsets.zero,
                    title: Text(
                      tx == null
                          ? 'Pago no disponible'
                          : cardMoney(moneyCents(tx['amount']), currency),
                    ),
                    subtitle: Text(
                      tx == null
                          ? 'Revisa este vínculo'
                          : '${shortStatementDate(tx['transaction_date'])}'
                                '\n${tx['description'] ?? 'Pago de tarjeta'}'
                                '\nReferencia: ${tx['reference'] ?? 'Sin referencia'}'
                                '${tx['is_voided'] == true ? ' · Anulado' : ''}',
                    ),
                    leading: tx == null
                        ? null
                        : MovementReceiptsButton(
                            table: 'credit_card_transactions',
                            record: tx,
                            iconOnly: true,
                          ),
                    trailing: readOnly
                        ? null
                        : IconButton(
                            tooltip: 'Quitar vínculo',
                            onPressed: saving
                                ? null
                                : () => unlink('${l['payment_id']}'),
                            icon: const Icon(Icons.link_off),
                          ),
                  );
                }).toList(),
              ),
          ],
        ),
      ),
    );
  }

  Future<void> openHistoryDetail(List<Map<String, dynamic>> group) async {
    final userId = owner();
    await Navigator.push<void>(
      context,
      MaterialPageRoute<void>(
        builder: (detailContext) => Scaffold(
          appBar: responsiveAppBar(
            detailContext,
            title: Text(
              'Corte · ${shortStatementDate(group.first['closing_date'])}',
            ),
          ),
          body: SafeArea(
            top: false,
            child: Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 1000),
                child: ListView(
                  padding: const EdgeInsets.all(AppSpace.md),
                  children: [
                    Text(
                      cardLabel,
                      style: Theme.of(detailContext).textTheme.titleMedium,
                    ),
                    const SizedBox(height: AppSpace.md),
                    statementCard(group, group, readOnly: true),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
    if (mounted && supabase.auth.currentUser?.id != userId) {
      setState(() {
        data = null;
        error = 'La sesión cambió. Abre nuevamente la pantalla.';
      });
    }
  }

  Widget historyCard(List<Map<String, dynamic>> group) {
    final theme = Theme.of(context);
    return Card(
      margin: const EdgeInsets.only(bottom: AppSpace.md),
      child: Padding(
        padding: const EdgeInsets.all(AppSpace.md),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              'Corte · ${shortStatementDate(group.first['closing_date'])}',
              style: theme.textTheme.titleLarge,
            ),
            const SizedBox(height: AppSpace.sm),
            Text(
              'Vencimiento · ${shortStatementDate(group.first['due_date'])}',
            ),
            const SizedBox(height: AppSpace.sm),
            for (final row in group) ...[
              Text(
                '${row['currency']} · ${row['is_voided'] == true
                    ? 'Anulado'
                    : row['is_archived'] == true
                    ? 'Histórico'
                    : 'Vigente'}',
                style: theme.textTheme.titleMedium,
              ),
              Text(
                'Saldo al corte: ${cardMoney(data!.progress(row).balance, '${row['currency']}')}',
              ),
              Text(
                'Pagado y vinculado: ${cardMoney(data!.progress(row).paid, '${row['currency']}')}',
              ),
              Text(
                'Pendiente: ${cardMoney(data!.progress(row).remaining, '${row['currency']}')}',
              ),
              const SizedBox(height: AppSpace.sm),
            ],
            Wrap(
              spacing: AppSpace.sm,
              runSpacing: AppSpace.sm,
              children: [
                FilledButton.tonalIcon(
                  onPressed: saving ? null : () => openHistoryDetail(group),
                  icon: const Icon(Icons.receipt_long_outlined),
                  label: const Text('Ver detalle y pagos'),
                ),
                OutlinedButton.icon(
                  onPressed: saving
                      ? null
                      : () => openStatementFiles(group, readOnly: true),
                  icon: const Icon(Icons.attach_file),
                  label: const Text('Archivos del corte'),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final groups = groupCardStatements(
      (data?.statements ?? const <Map<String, dynamic>>[]).where(
        (row) => '${row['credit_card_id']}' == cardId,
      ),
    );

    final visibleGroups = [
      for (final group
          in (showHistory
              ? filterStatementHistory(
                  groups,
                  year: historyYear,
                  month: historyMonth,
                )
              : groups))
        (
          group: group,
          visible: showHistory
              ? group
              : group.where(isCurrentStatement).toList(),
        ),
    ].where((entry) => entry.visible.isNotEmpty);

    return GuideScope(
      topic: 'statements',
      ready: !loading && error == null,
      child: Scaffold(
        appBar: responsiveAppBar(
          context,
          title: GuideAnchor(id: 'title', child: const Text('Cortes y pagos')),
          actions: [
            const AppHelpButton(topic: 'statements'),
            IconButton(
              tooltip: 'Actualizar',
              onPressed: loading || saving ? null : load,
              icon: const Icon(Icons.refresh),
            ),
          ],
        ),
        body: SafeArea(
          top: false,
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 920),
              child: loading
                  ? const Center(child: CircularProgressIndicator())
                  : error != null
                  ? ListView(
                      padding: const EdgeInsets.all(AppSpace.lg),
                      children: [
                        Text(error!),
                        TextButton(
                          onPressed: load,
                          child: const Text('Reintentar'),
                        ),
                      ],
                    )
                  : RefreshIndicator(
                      onRefresh: load,
                      child: ListView(
                        padding: const EdgeInsets.all(AppSpace.md),
                        physics: const AlwaysScrollableScrollPhysics(),
                        children: [
                          Text(
                            cardLabel,
                            style: const TextStyle(
                              fontSize: AppType.section,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                          const SizedBox(height: AppSpace.sm),
                          GuideAnchor(
                            id: 'explanation',
                            child: const Text(
                              'Cada corte reúne el documento del banco '
                              'y sus montos en córdobas y dólares. '
                              'Debajo verás cuánto queda por pagar '
                              'en cada moneda.',
                            ),
                          ),
                          const SizedBox(height: AppSpace.md),
                          GuideAnchor(
                            id: 'add',
                            child: FilledButton.icon(
                              onPressed: saving ? null : () => edit(),
                              icon: const Icon(Icons.add),
                              label: Text(
                                saving
                                    ? 'Guardando...'
                                    : 'Registrar nuevo corte',
                              ),
                            ),
                          ),
                          GuideAnchor(
                            id: 'history',
                            child: Padding(
                              padding: const EdgeInsets.symmetric(
                                vertical: AppSpace.md,
                              ),
                              child: SegmentedButton<bool>(
                                segments: const [
                                  ButtonSegment(
                                    value: false,
                                    label: Text('Vigentes'),
                                    icon: Icon(Icons.credit_card),
                                  ),
                                  ButtonSegment(
                                    value: true,
                                    label: Text('Historial'),
                                    icon: Icon(Icons.history),
                                  ),
                                ],
                                selected: {showHistory},
                                onSelectionChanged: (v) =>
                                    setState(() => showHistory = v.first),
                              ),
                            ),
                          ),
                          if (showHistory) ...[
                            Text(
                              'Cortes anteriores y vigentes',
                              style: Theme.of(context).textTheme.titleLarge,
                            ),
                            const Text(
                              'Más recientes primero. Abre un corte para consultar sus importes, documentos, pagos y reversiones.',
                            ),
                            const SizedBox(height: AppSpace.md),
                            Wrap(
                              spacing: AppSpace.md,
                              runSpacing: AppSpace.md,
                              children: [
                                SizedBox(
                                  width: 180,
                                  child: DropdownButtonFormField<int>(
                                    key: ValueKey('year-$historyYear'),
                                    initialValue: historyYear ?? 0,
                                    decoration: const InputDecoration(
                                      labelText: 'Año',
                                    ),
                                    items: [
                                      const DropdownMenuItem(
                                        value: 0,
                                        child: Text('Todos'),
                                      ),
                                      for (final year
                                          in (groups
                                              .expand((g) => g)
                                              .map(
                                                (r) => DateTime.tryParse(
                                                  '${r['closing_date']}',
                                                )?.year,
                                              )
                                              .whereType<int>()
                                              .toSet()
                                              .toList()
                                            ..sort((a, b) => b.compareTo(a))))
                                        DropdownMenuItem(
                                          value: year,
                                          child: Text('$year'),
                                        ),
                                    ],
                                    onChanged: (v) => setState(() {
                                      historyYear = v == 0 ? null : v;
                                      historyLimit = 25;
                                    }),
                                  ),
                                ),
                                SizedBox(
                                  width: 180,
                                  child: DropdownButtonFormField<int>(
                                    key: ValueKey('month-$historyMonth'),
                                    initialValue: historyMonth ?? 0,
                                    decoration: const InputDecoration(
                                      labelText: 'Mes',
                                    ),
                                    items: [
                                      const DropdownMenuItem(
                                        value: 0,
                                        child: Text('Todos'),
                                      ),
                                      for (var i = 0; i < 12; i++)
                                        DropdownMenuItem(
                                          value: i + 1,
                                          child: Text(
                                            statementHistoryMonths[i],
                                          ),
                                        ),
                                    ],
                                    onChanged: (v) => setState(() {
                                      historyMonth = v == 0 ? null : v;
                                      historyLimit = 25;
                                    }),
                                  ),
                                ),
                              ],
                            ),
                            const SizedBox(height: AppSpace.md),
                          ],
                          if (visibleGroups.isEmpty)
                            Padding(
                              padding: const EdgeInsets.all(AppSpace.lg),
                              child: Text(
                                groups.isEmpty
                                    ? 'Aún no hay estados de cuenta registrados.'
                                    : showHistory
                                    ? 'No hay cortes para este mes y año.'
                                    : 'No hay cortes vigentes. Abre Historial para consultar los anteriores.',
                              ),
                            ),
                          for (final (:group, :visible) in visibleGroups.take(
                            showHistory ? historyLimit : visibleGroups.length,
                          ))
                            if (showHistory)
                              historyCard(group)
                            else
                              statementCard(group, visible),
                          if (showHistory &&
                              visibleGroups.length > historyLimit)
                            OutlinedButton.icon(
                              onPressed: () =>
                                  setState(() => historyLimit += 25),
                              icon: const Icon(Icons.expand_more),
                              label: const Text('Ver 25 cortes más'),
                            ),
                          Padding(
                            padding: const EdgeInsets.symmetric(
                              vertical: AppSpace.md,
                            ),
                            child: Text(
                              'Las compras nuevas y las devoluciones '
                              'actualizan la deuda total. Los pagos y '
                              'las reversiones aplicadas reducen el '
                              'pendiente de este corte. '
                              'Usa Aplicar reversión con las reducciones '
                              'confirmadas por el banco. El saldo y '
                              'mínimo informados conservan sus importes '
                              'originales; no descuentes de nuevo esas '
                              'reducciones al editar el corte. '
                              'Cubrir el mínimo no significa liquidar '
                              'la deuda ni garantiza evitar intereses.',
                              style: TextStyle(
                                color: appMuted,
                                fontSize: AppType.caption,
                                height: 1.5,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
            ),
          ),
        ),
      ),
    );
  }
}
