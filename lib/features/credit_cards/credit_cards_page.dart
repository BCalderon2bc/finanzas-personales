import '../../core/design_tokens.dart';
import 'card_costs_page.dart';
import '../../widgets/responsive_app_bar.dart';
import 'card_costs_teaser.dart';
import '../statistics/insights/insight_repository.dart';
import '../../widgets/app_empty_state.dart';
import '../../data/financial_payment_repository.dart';
import '../../widgets/payment_recovery.dart';
import '../../data/card_interest_rates.dart';
import '../planning/movement_preflight.dart';
import '../../widgets/app_motion.dart';
import '../../data/finance_read_repository.dart';
import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../core/supabase_client.dart';
import '../../data/card_statement_repository.dart';
import '../../data/credit_card_additional_repository.dart';
import '../../utils/money.dart';
import '../../widgets/adaptive_layout.dart';
import '../help/app_help.dart';
import '../person_accounts/receipt_draft_field.dart';
import 'card_payment_sheet_page.dart';
import 'credit_card_additionals_page.dart';
import 'credit_card_balances.dart';
import 'credit_card_details.dart';
import 'credit_card_form_dialog.dart';
import 'credit_card_movement_dialog.dart';
import 'credit_card_movements_page.dart';
import 'credit_card_payment_dialog.dart';
import 'credit_card_pending_panel.dart';
import 'credit_card_period_summary.dart';
import 'credit_card_statements_page.dart';
import 'credit_card_wallet.dart';
import 'credit_card_face.dart' show cardBankName;
import 'zero_plans_page.dart';

class CreditCardsPage extends StatefulWidget {
  const CreditCardsPage({
    super.key,
    this.initialCardId,
    this.initialShowPending = false,
    this.highlightedHoldId,
  });

  final String? initialCardId;
  final bool initialShowPending;
  final String? highlightedHoldId;

  @override
  State<CreditCardsPage> createState() => _CreditCardsPageState();
}

class _CreditCardsPageState extends State<CreditCardsPage> {
  final briefRepository = InsightRepository();
  List<Map<String, dynamic>> cards = [];
  List<Map<String, dynamic>> transactions = [];
  List<Map<String, dynamic>> holds = [];

  bool loading = true;
  bool saving = false;
  bool hasLoaded = false;

  late bool showPending;

  String? activeHighlightedHoldId;
  String? selectedCardId;
  String? error;

  int historyRevision = 0;
  int historyRefreshRevision = 0;
  int requestId = 0;

  final ScrollController scrollController = ScrollController(
    keepScrollOffset: false,
  );

  CardStatementData? statementData;

  String cardOrder = 'bank';
  String orderCurrency = 'USD';

  @override
  void initState() {
    super.initState();

    showPending = widget.initialShowPending;
    activeHighlightedHoldId = widget.highlightedHoldId;

    if (widget.initialCardId != null && widget.initialCardId!.isNotEmpty) {
      selectedCardId = widget.initialCardId;
    }

    loadData();
  }

  @override
  void dispose() {
    briefRepository.dispose();
    scrollController.dispose();
    super.dispose();
  }

  Map<String, dynamic>? get selectedCard {
    for (final card in cards) {
      if (card['id'].toString() == selectedCardId) {
        return card;
      }
    }

    return null;
  }

  void message(String text, {bool success = false}) {
    if (!mounted) return;

    if (success) {
      showAppSuccess(context, text);
    } else {
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(text)));
    }
  }

  void checkSession(String id) {
    if (supabase.auth.currentUser?.id != id) {
      throw StateError('La sesión cambió. Intenta nuevamente.');
    }
  }

  Future<List<Map<String, dynamic>>> readRows(
    String table,
    String columns,
    String userId,
  ) async {
    final rows = <Map<String, dynamic>>[];

    for (var offset = 0; ; offset += 500) {
      var query = supabase.from(table).select(columns).eq('user_id', userId);

      if (table == 'credit_card_holds') {
        query = query.eq('status', 'active');
      }

      final result = await query.order('id').range(offset, offset + 499);

      final page = List<Map<String, dynamic>>.from(result);

      rows.addAll(page);

      if (page.length < 500) {
        break;
      }
    }

    return rows;
  }

  Future<void> loadData() async {
    if (!mounted) return;

    final request = ++requestId;

    setState(() {
      loading = !hasLoaded;
      error = null;
    });

    try {
      final user = supabase.auth.currentUser;

      if (user == null) {
        throw StateError('Debes iniciar sesión nuevamente.');
      }

      final cardFuture = readRows(
        'credit_cards',
        'id, name, card_reference, currency, credit_limit, opening_balance, '
            'opening_balance_nio, opening_balance_usd, limit_exchange_rate, '
            'annual_fee, annual_interest_rate, annual_interest_rate_nio, '
            'annual_interest_rate_usd, closing_day, payment_day, '
            'is_active, institution_id, network, card_tier, card_product, '
            'financial_institutions(name, code)',
        user.id,
      );

      final txFuture = loadCompactCardRows(user.id);

      final pendingFuture = readRows('credit_card_holds', '*', user.id);

      final periodsFuture = loadCurrentCardStatements(user.id);

      final result = await Future.wait<Object>([
        cardFuture,
        txFuture,
        pendingFuture,
        periodsFuture,
      ]);

      final cardRows = (result[0] as List<Map<String, dynamic>>)
          .map(cardWithSavedInterestRates)
          .toList();

      final txRows = result[1] as List<Map<String, dynamic>>;

      final pending = result[2] as List<Map<String, dynamic>>;

      final periods = result[3] as CardStatementData;

      checkSession(user.id);

      if (!mounted || request != requestId) {
        return;
      }

      setState(() {
        hasLoaded = true;

        cards = cardRows;

        transactions = [
          ...txRows,
          ...cardBonifiableReservations(periods.statements),
        ];

        holds = pending
            .where((hold) => hold['status'] == 'active')
            .map(
              (hold) => <String, dynamic>{
                ...hold,
                'transaction_type': 'pending_purchase',
              },
            )
            .toList();

        statementData = periods;
        historyRefreshRevision++;

        if (selectedCardId == null &&
            widget.initialCardId != null &&
            cards.any(
              (card) => card['id'].toString() == widget.initialCardId,
            )) {
          selectedCardId = widget.initialCardId;
        }

        if (!cards.any((card) => card['id'].toString() == selectedCardId)) {
          final visibleCards = orderedCards;

          selectedCardId = visibleCards.isEmpty
              ? null
              : visibleCards.first['id'].toString();
        }

        loading = false;
      });
    } catch (e) {
      if (mounted && request == requestId) {
        setState(() {
          if (!hasLoaded) {
            error = e.toString();
          }

          loading = false;
        });

        if (hasLoaded) {
          message('No se pudieron actualizar las tarjetas: $e');
        }
      }
    }
  }

  int? balanceFor(Map<String, dynamic> card, String currency) {
    return cardBalance(card, transactions, currency);
  }

  Future<String?> chooseCurrency(String title) {
    return showDialog<String>(
      context: context,
      builder: (dialogContext) => SimpleDialog(
        title: Text(title),
        children: [
          for (final currency in cardCurrencies)
            SimpleDialogOption(
              onPressed: () {
                Navigator.pop(dialogContext, currency);
              },
              child: Padding(
                padding: const EdgeInsets.symmetric(vertical: AppSpace.md),
                child: Text(
                  currency == 'USD' ? r'Dólares · $' : r'Córdobas · C$',
                ),
              ),
            ),
        ],
      ),
    );
  }

  Future<void> payCard(Map<String, dynamic> card) async {
    if (loading || saving) return;

    setState(() => saving = true);

    try {
      final user = supabase.auth.currentUser;

      if (user == null) {
        throw StateError('Debes iniciar sesión nuevamente.');
      }

      if (await recoverFinancialPayment(context, user.id)) {
        await loadData();
        return;
      }

      final currency = await chooseCurrency('¿En qué moneda pagarás?');

      if (currency == null || !mounted) return;

      final rows = await readRows(
        'accounts',
        'id, name, currency, is_active',
        user.id,
      );

      final accounts = rows
          .where(
            (account) =>
                account['is_active'] == true && account['currency'] == currency,
          )
          .toList();

      if (!mounted) return;

      if (accounts.isEmpty) {
        message('Necesitas una cuenta activa en $currency.');
        return;
      }

      final data = await showAppMotionDialog<Map<String, dynamic>>(
        context: context,
        builder: (_) => CreditCardPaymentDialog(
          accounts: accounts,
          currency: currency,
          statements:
              statementData?.payableFor('${card['id']}', currency) ?? [],
        ),
      );

      if (data == null || !mounted) return;

      checkSession(user.id);

      final statementId = data['statement_id'];

      final receipt = data.remove(receiptDraftKey) as PendingReceipt?;

      final saved = await confirmFinancialPayment(
        user.id,
        statementId == null
            ? 'register_credit_card_payment'
            : 'register_credit_card_payment_for_statement',
        {
          'p_card_id': card['id'],
          'p_account_id': data['account_id'],
          'p_amount': data['amount'],
          'p_reference': data['reference'],
          if (statementId != null) 'p_statement_id': statementId,
        },
        label: '${card['name']} · $currency',
        hasReceipt: receipt != null,
      );

      checkSession(user.id);
      if (mounted) {
        await attachFinancialReceipt(
          context,
          receipt,
          user.id,
          'credit_card_transactions',
          saved,
        );
      }

      if (!mounted) return;

      message('Pago registrado en $currency.', success: true);

      await loadData();
    } on PostgrestException catch (e) {
      message('No se pudo registrar: ${e.message}');
    } catch (e) {
      message('No se pudo registrar: $e');
    } finally {
      if (mounted) {
        setState(() => saving = false);
      }
    }
  }

  Future<void> addMovement(Map<String, dynamic> card) async {
    if (loading || saving || card['is_active'] != true) {
      return;
    }

    setState(() => saving = true);

    try {
      final user = supabase.auth.currentUser;

      if (user == null) {
        throw StateError('Debes iniciar sesión nuevamente.');
      }

      final categories = await readRows(
        'categories',
        'id, name, category_type, is_active',
        user.id,
      );

      final available =
          categories
              .where(
                (category) =>
                    category['category_type'] == 'expense' &&
                    category['is_active'] == true,
              )
              .toList()
            ..sort(
              (a, b) => a['name'].toString().compareTo(b['name'].toString()),
            );

      final additionalCards = await loadAdditionalCards(
        card['id'].toString(),
        user.id,
      );

      if (!mounted) return;

      final cashRows = await readRows(
        'accounts',
        'id,name,currency,is_active,account_type',
        user.id,
      );

      final cashAccounts = cashRows
          .where((account) => account['account_type'] == 'cash')
          .toList();

      if (!mounted) return;

      Map<String, dynamic>? data;
      Map<String, dynamic>? draft;
      while (mounted) {
        data = await showAppMotionDialog<Map<String, dynamic>>(
          context: context,
          builder: (_) => CreditCardMovementDialog(
            cashAccounts: cashAccounts,
            currency: card['currency'].toString(),
            categories: available,
            additionalCards: additionalCards,
            initialDraft: draft,
          ),
        );
        if (data == null || !mounted) return;
        try {
          if (await approveMovement(context, 'card', {
            ...data,
            'credit_card_id': card['id'],
          }))
            break;
        } catch (e) {
          if (mounted) message('No se pudo verificar el movimiento: $e');
        }
        draft = data;
      }
      if (data == null || !mounted) return;

      checkSession(user.id);

      final current = await supabase
          .from('credit_cards')
          .select('is_active')
          .eq('id', card['id'])
          .eq('user_id', user.id)
          .single();

      if (current['is_active'] != true) {
        throw StateError('La tarjeta ya no está activa.');
      }

      final receipt = data.remove(receiptDraftKey) as PendingReceipt?;

      final saved = await supabase
          .from('credit_card_transactions')
          .insert({...data, 'credit_card_id': card['id'], 'user_id': user.id})
          .select('id')
          .single();

      if (mounted) {
        await attachFinancialReceipt(
          context,
          receipt,
          user.id,
          'credit_card_transactions',
          saved['id'],
        );
      }

      if (!mounted) return;

      message('Movimiento registrado.', success: true);

      await loadData();
    } on PostgrestException catch (e) {
      message('No se pudo guardar: ${e.message}');
    } catch (e) {
      message('No se pudo guardar: $e');
    } finally {
      if (mounted) {
        setState(() => saving = false);
      }
    }
  }

  Future<void> addCard([Map<String, dynamic>? card]) async {
    if (loading || saving) return;

    setState(() => saving = true);

    try {
      final user = supabase.auth.currentUser;

      if (user == null) {
        throw StateError('Debes iniciar sesión nuevamente.');
      }

      final rows = <Map<String, dynamic>>[];

      for (var offset = 0; ; offset += 500) {
        final result = await supabase
            .from('financial_institutions')
            .select('id, name, is_active')
            .order('id')
            .range(offset, offset + 499);

        final page = List<Map<String, dynamic>>.from(result);

        rows.addAll(page);

        if (page.length < 500) {
          break;
        }
      }

      final institutions =
          rows
              .where(
                (bank) =>
                    bank['is_active'] == true ||
                    bank['id'] == card?['institution_id'],
              )
              .toList()
            ..sort(
              (a, b) => a['name'].toString().compareTo(b['name'].toString()),
            );

      if (!mounted) return;

      final data = await showAppMotionDialog<Map<String, dynamic>>(
        context: context,
        builder: (_) =>
            CreditCardFormDialog(card: card, institutions: institutions),
      );

      if (data == null || !mounted) return;

      checkSession(user.id);

      if (card == null) {
        await supabase.from('credit_cards').insert({
          ...data,
          'user_id': user.id,
        });
      } else {
        final changes = <String, dynamic>{
          for (final key in [
            'name',
            'card_reference',
            'credit_limit',
            'currency',
            'closing_day',
            'payment_day',
            'institution_id',
            'network',
            'card_tier',
            'card_product',
            'limit_exchange_rate',
            'annual_fee',
            'annual_interest_rate',
            'annual_interest_rate_nio',
            'annual_interest_rate_usd',
          ])
            if (data.containsKey(key)) key: data[key],
        };

        for (final currency in cardCurrencies) {
          final key = 'opening_balance_${currency.toLowerCase()}';

          if (data.containsKey(key) &&
              moneyCents(data[key]) != cardOpening(card, currency)) {
            changes[key] = data[key];
          }
        }

        await supabase
            .from('credit_cards')
            .update(changes)
            .eq('id', card['id'])
            .eq('user_id', user.id)
            .select('id')
            .single();
      }

      if (!mounted) return;

      message(
        card == null ? 'Tarjeta registrada.' : 'Tarjeta actualizada.',
        success: true,
      );

      await loadData();
    } on PostgrestException catch (e) {
      message('No se pudo guardar: ${e.message}');
    } catch (e) {
      message('No se pudo guardar: $e');
    } finally {
      if (mounted) {
        setState(() => saving = false);
      }
    }
  }

  Future<void> toggleCard(Map<String, dynamic> card) async {
    if (loading || saving) return;

    final active = card['is_active'] != true;

    final confirmed = await showAppMotionDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(active ? 'Activar tarjeta' : 'Desactivar tarjeta'),
        content: Text(
          active
              ? 'La tarjeta admitirá nuevos cargos.'
              : 'Se conservarán las dos deudas y el historial. '
                    'Podrás seguir registrando pagos.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Cancelar'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Confirmar'),
          ),
        ],
      ),
    );

    if (confirmed != true || !mounted || loading || saving) {
      return;
    }

    final user = supabase.auth.currentUser;

    if (user == null) {
      message('Debes iniciar sesión nuevamente.');
      return;
    }

    setState(() => saving = true);

    try {
      final updated = await supabase
          .from('credit_cards')
          .update({'is_active': active})
          .eq('id', card['id'])
          .eq('user_id', user.id)
          .eq('is_active', !active)
          .select('id');

      if (!mounted) return;

      message(
        updated.isEmpty
            ? 'El registro cambió o faltan permisos.'
            : active
            ? 'Tarjeta activada.'
            : 'Tarjeta desactivada.',
        success: updated.isNotEmpty,
      );

      await loadData();
    } catch (e) {
      message('No se pudo actualizar: $e');
    } finally {
      if (mounted) {
        setState(() => saving = false);
      }
    }
  }

  Future<void> history(Map<String, dynamic> card) async {
    if (loading || saving) return;

    await Navigator.push<void>(
      context,
      MaterialPageRoute<void>(
        builder: (_) => CreditCardMovementsPage(cardId: card['id'].toString()),
      ),
    );

    if (mounted) {
      await loadData();
    }
  }

  Future<void> allHistory() async {
    await Navigator.of(context).push<void>(
      MaterialPageRoute<void>(
        builder: (_) => const CreditCardMovementsPage.all(),
      ),
    );

    if (mounted) {
      await loadData();
    }
  }

  Future<void> openPaymentSheet() async {
    await Navigator.of(context).push<void>(
      MaterialPageRoute<void>(builder: (_) => const CardPaymentSheetPage()),
    );

    if (mounted) {
      await loadData();
    }
  }

  List<Map<String, dynamic>> get orderedCards {
    final result = [...cards];

    int compareNames(Map<String, dynamic> a, Map<String, dynamic> b) {
      final comparison = a['name'].toString().toLowerCase().compareTo(
        b['name'].toString().toLowerCase(),
      );

      return comparison != 0
          ? comparison
          : a['id'].toString().compareTo(b['id'].toString());
    }

    result.sort((a, b) {
      if (cardOrder == 'bank') {
        final bankA = cardBankName(a).trim().toLowerCase();
        final bankB = cardBankName(b).trim().toLowerCase();

        if (bankA.isEmpty != bankB.isEmpty) {
          return bankA.isEmpty ? 1 : -1;
        }

        final byBank = bankA.compareTo(bankB);

        return byBank != 0 ? byBank : compareNames(a, b);
      }

      if (cardOrder == 'name') {
        return compareNames(a, b);
      }

      final balanceA = balanceFor(a, orderCurrency);
      final balanceB = balanceFor(b, orderCurrency);

      if (balanceA == null || balanceB == null) {
        if (balanceA == null && balanceB == null) {
          return compareNames(a, b);
        }

        return balanceA == null ? 1 : -1;
      }

      final debtA = balanceA > 0 ? balanceA : 0;
      final debtB = balanceB > 0 ? balanceB : 0;

      final comparison = cardOrder == 'debt_asc'
          ? debtA.compareTo(debtB)
          : debtB.compareTo(debtA);

      return comparison != 0 ? comparison : compareNames(a, b);
    });

    return result;
  }

  @override
  Widget build(BuildContext context) {
    final showActionLabels =
        MediaQuery.sizeOf(context).width >=
        950 * MediaQuery.textScalerOf(context).scale(14) / 14;

    final selected = selectedCard;

    return GuideScope(
      topic: 'cards',
      ready: !loading && error == null,
      excludedTargets: {
        if (cards.isEmpty) ...['wallet', 'details', 'periods'],
      },
      child: Scaffold(
        appBar: responsiveAppBar(
          context,
          title: GuideAnchor(
            id: 'title',
            child: const Text('Tarjetas de crédito'),
          ),
          bottom: loading && hasLoaded
              ? const PreferredSize(
                  preferredSize: Size.zero,
                  child: SizedBox(
                    height: 0,
                    child: OverflowBox(
                      maxHeight: 2,
                      child: LinearProgressIndicator(minHeight: 2),
                    ),
                  ),
                )
              : null,
          actions: [
            if (supabase.auth.currentUser case final user?)
              PaymentRecoveryButton(userId: user.id, onChanged: loadData),
            const AppHelpButton(topic: 'cards'),
            IconButton(
              tooltip: 'Actualizar',
              onPressed: loading || saving ? null : loadData,
              icon: const Icon(Icons.refresh),
            ),
          ],
        ),
        bottomNavigationBar: !compactLayout(context)
            ? null
            : SafeArea(
                top: false,
                minimum: const EdgeInsets.fromLTRB(
                  AppSpace.md,
                  AppSpace.sm,
                  AppSpace.md,
                  AppSpace.md,
                ),
                child: GuideAnchor(
                  id: 'add',
                  child: FilledButton.icon(
                    style: FilledButton.styleFrom(
                      minimumSize: const Size(0, 48),
                    ),
                    onPressed: loading || saving || error != null
                        ? null
                        : () => addCard(),
                    icon: const Icon(Icons.add),
                    label: Text(saving ? 'Guardando...' : 'Nueva tarjeta'),
                  ),
                ),
              ),
        floatingActionButton: compactLayout(context)
            ? null
            : GuideAnchor(
                id: 'add',
                child: FloatingActionButton.extended(
                  onPressed: loading || saving || error != null
                      ? null
                      : () => addCard(),
                  icon: const Icon(Icons.add),
                  label: Text(saving ? 'Guardando...' : 'Nueva tarjeta'),
                ),
              ),
        body: SafeArea(
          top: false,
          child: loading && !hasLoaded
              ? const Center(child: CircularProgressIndicator())
              : error != null
              ? Center(
                  child: SingleChildScrollView(
                    padding: const EdgeInsets.all(AppSpace.lg),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        const Text('No se pudieron cargar las tarjetas.'),
                        SelectableText(error!),
                        TextButton(
                          onPressed: loadData,
                          child: const Text('Reintentar'),
                        ),
                      ],
                    ),
                  ),
                )
              : Center(
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(
                      maxWidth: widePageMaxWidth,
                    ),
                    child: RefreshIndicator(
                      onRefresh: loadData,
                      child: ListView(
                        controller: scrollController,
                        primary: false,
                        physics: const ClampingScrollPhysics(
                          parent: AlwaysScrollableScrollPhysics(),
                        ),
                        padding: EdgeInsets.fromLTRB(
                          AppSpace.md,
                          AppSpace.sm,
                          AppSpace.md,
                          compactLayout(context) ? AppSpace.lg : 110,
                        ),
                        children: [
                          if (cards.isEmpty)
                            Padding(
                              padding: const EdgeInsets.symmetric(
                                vertical: AppSpace.lg,
                              ),
                              child: AppEmptyState(
                                icon: Icons.credit_card_outlined,
                                title: 'Tu tarjetero está listo',
                                description:
                                    'Agrega tu primera tarjeta para revisar deuda por moneda, disponible y fechas de pago.',
                                actionLabel: 'Agregar tarjeta',
                                onAction: saving ? null : () => addCard(),
                              ),
                            )
                          else ...[
                            LayoutBuilder(
                              builder: (context, constraints) => Wrap(
                                spacing: AppSpace.sm,
                                runSpacing: AppSpace.md,
                                crossAxisAlignment: WrapCrossAlignment.center,
                                children: [
                                  if (!showActionLabels)
                                    IconButton.outlined(
                                      tooltip:
                                          'Movimientos de todas las tarjetas',
                                      onPressed: loading || saving
                                          ? null
                                          : allHistory,
                                      icon: const Icon(Icons.history),
                                    )
                                  else
                                    OutlinedButton.icon(
                                      onPressed: loading || saving
                                          ? null
                                          : allHistory,
                                      icon: const Icon(Icons.history),
                                      label: const Text(
                                        'Movimientos de todas las tarjetas',
                                      ),
                                    ),
                                  if (!showActionLabels)
                                    IconButton.outlined(
                                      tooltip: 'Hoja de pagos de tarjetas',
                                      onPressed: loading || saving
                                          ? null
                                          : openPaymentSheet,
                                      icon: const Icon(
                                        Icons.receipt_long_outlined,
                                      ),
                                    )
                                  else
                                    OutlinedButton.icon(
                                      onPressed: loading || saving
                                          ? null
                                          : openPaymentSheet,
                                      icon: const Icon(
                                        Icons.receipt_long_outlined,
                                      ),
                                      label: const Text('Hoja de pagos'),
                                    ),
                                  OutlinedButton.icon(
                                    onPressed: loading || saving
                                        ? null
                                        : () =>
                                              Navigator.of(context).push<void>(
                                                MaterialPageRoute(
                                                  builder: (_) => CardCostsPage(
                                                    initialCardId:
                                                        selectedCardId,
                                                  ),
                                                ),
                                              ),
                                    icon: const Icon(
                                      Icons.price_change_outlined,
                                    ),
                                    label: const Text('Intereses y cargos'),
                                  ),
                                  SizedBox(
                                    width: constraints.maxWidth < 600
                                        ? constraints.maxWidth
                                        : 440,
                                    child: AdaptiveColumns(
                                      minColumnWidth: 235,
                                      children: [
                                        DropdownButtonFormField<String>(
                                          initialValue: cardOrder,
                                          isExpanded: true,
                                          decoration: InputDecoration(
                                            isDense: compactLayout(context),
                                            labelText: 'Ordenar por',
                                            prefixIcon: const Icon(
                                              Icons.sort_rounded,
                                            ),
                                          ),
                                          items: const [
                                            DropdownMenuItem(
                                              value: 'bank',
                                              child: Text('Banco A–Z'),
                                            ),
                                            DropdownMenuItem(
                                              value: 'debt_desc',
                                              child: Text(
                                                'Mayor deuda primero',
                                              ),
                                            ),
                                            DropdownMenuItem(
                                              value: 'debt_asc',
                                              child: Text(
                                                'Menor deuda primero',
                                              ),
                                            ),
                                            DropdownMenuItem(
                                              value: 'name',
                                              child: Text('Nombre A–Z'),
                                            ),
                                          ],
                                          onChanged: (value) {
                                            if (value != null) {
                                              setState(() {
                                                cardOrder = value;
                                              });
                                            }
                                          },
                                        ),
                                        if (cardOrder == 'debt_desc' ||
                                            cardOrder == 'debt_asc')
                                          DropdownButtonFormField<String>(
                                            initialValue: orderCurrency,
                                            isExpanded: true,
                                            decoration: const InputDecoration(
                                              labelText: 'Comparar deuda en',
                                            ),
                                            items: const [
                                              DropdownMenuItem(
                                                value: 'USD',
                                                child: Text('Dólares · USD'),
                                              ),
                                              DropdownMenuItem(
                                                value: 'NIO',
                                                child: Text('Córdobas · NIO'),
                                              ),
                                            ],
                                            onChanged: (value) {
                                              if (value != null) {
                                                setState(() {
                                                  orderCurrency = value;
                                                });
                                              }
                                            },
                                          ),
                                      ],
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            const SizedBox(height: AppSpace.md),
                            GuideAnchor(
                              id: 'wallet',
                              child: CreditCardWallet(
                                cards: orderedCards,
                                selectedId: selectedCardId,
                                onSelected: loading || saving
                                    ? null
                                    : (id) {
                                        setState(() {
                                          selectedCardId = id;
                                          showPending = false;
                                          activeHighlightedHoldId = null;
                                          historyRevision++;
                                        });
                                      },
                              ),
                            ),
                            const SizedBox(height: AppSpace.md),
                            if (selected != null)
                              CardCostsTeaser(
                                cardId: '${selected['id']}',
                                repository: briefRepository,
                                revision: requestId,
                                onRefresh: loadData,
                              ),
                            if (selected != null)
                              GuideAnchor(
                                id: 'details',
                                child: AppSelectionTransition(
                                  selection: '${selected['id']}',
                                  child: CreditCardDetails(
                                    card: selected,
                                    summaryMovements: [
                                      ...transactions,
                                      ...holds,
                                    ],
                                    usedLimit: cardUsed(selected, [
                                      ...transactions,
                                      ...holds,
                                    ]),
                                    balances: {
                                      for (final currency in cardCurrencies)
                                        currency: balanceFor(
                                          selected,
                                          currency,
                                        ),
                                    },
                                    onToolsChanged: loadData,
                                    onEdit: loading || saving
                                        ? null
                                        : () => addCard(selected),
                                    onAdditionals: loading || saving
                                        ? null
                                        : () => Navigator.push(
                                            context,
                                            MaterialPageRoute<void>(
                                              builder: (_) =>
                                                  CreditCardAdditionalsPage(
                                                    card: selected,
                                                  ),
                                            ),
                                          ),
                                    onPlans: loading || saving
                                        ? null
                                        : () async {
                                            await Navigator.push(
                                              context,
                                              MaterialPageRoute<void>(
                                                builder: (_) => ZeroPlansPage(
                                                  card: selected,
                                                ),
                                              ),
                                            );

                                            if (mounted) {
                                              await loadData();
                                            }
                                          },
                                    onToggle: loading || saving
                                        ? null
                                        : () => toggleCard(selected),
                                    onHistory: loading || saving
                                        ? null
                                        : () => history(selected),
                                    onMovement: loading || saving
                                        ? null
                                        : () => addMovement(selected),
                                    onPayment: loading || saving
                                        ? null
                                        : () => payCard(selected),
                                  ),
                                ),
                              ),
                            const SizedBox(height: AppSpace.md),
                            Align(
                              alignment: Alignment.topCenter,
                              child: ConstrainedBox(
                                constraints: const BoxConstraints(
                                  maxWidth: 1440,
                                ),
                                child: Column(
                                  crossAxisAlignment:
                                      CrossAxisAlignment.stretch,
                                  children: [
                                    if (selected != null &&
                                        statementData != null)
                                      GuideAnchor(
                                        id: 'periods',
                                        child: CreditCardPeriodSummary(
                                          cardId: '${selected['id']}',
                                          data: statementData!,
                                          onManage: loading || saving
                                              ? null
                                              : () async {
                                                  await Navigator.push(
                                                    context,
                                                    MaterialPageRoute<void>(
                                                      builder: (_) =>
                                                          CreditCardStatementsPage(
                                                            card: selected,
                                                          ),
                                                    ),
                                                  );

                                                  if (mounted) {
                                                    await loadData();
                                                  }
                                                },
                                        ),
                                      ),
                                    const SizedBox(height: AppSpace.md),
                                    if (selected != null) ...[
                                      Padding(
                                        padding: const EdgeInsets.only(
                                          bottom: AppSpace.sm,
                                        ),
                                        child: SegmentedButton<bool>(
                                          segments: const [
                                            ButtonSegment<bool>(
                                              value: false,
                                              label: Text('Procesados'),
                                              icon: Icon(
                                                Icons.receipt_long_outlined,
                                              ),
                                            ),
                                            ButtonSegment<bool>(
                                              value: true,
                                              label: Text('Flotantes'),
                                              icon: Icon(Icons.hourglass_empty),
                                            ),
                                          ],
                                          selected: {showPending},
                                          onSelectionChanged: (value) {
                                            setState(() {
                                              showPending = value.single;

                                              if (!showPending) {
                                                activeHighlightedHoldId = null;
                                              }
                                            });
                                          },
                                        ),
                                      ),
                                      Visibility(
                                        visible: showPending,
                                        maintainState: true,
                                        child: CreditCardPendingPanel(
                                          key: ValueKey(
                                            'holds/${selected['id']}/$activeHighlightedHoldId',
                                          ),
                                          card: selected,
                                          highlightedHoldId:
                                              activeHighlightedHoldId,
                                          onChanged: loadData,
                                          onProcessed: () {
                                            if (!mounted) return;

                                            setState(() {
                                              showPending = false;
                                              activeHighlightedHoldId = null;
                                              historyRevision++;
                                            });
                                          },
                                        ),
                                      ),
                                      Visibility(
                                        visible: !showPending,
                                        maintainState: true,
                                        child: CreditCardMovementsPage(
                                          key: ValueKey(
                                            'cut-history/${selected['id']}/$historyRevision',
                                          ),
                                          cardId: '${selected['id']}',
                                          embedded: true,
                                          refreshToken: historyRefreshRevision,
                                        ),
                                      ),
                                    ],
                                  ],
                                ),
                              ),
                            ),
                          ],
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
