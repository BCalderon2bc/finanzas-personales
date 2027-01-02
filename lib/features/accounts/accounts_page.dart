import '../../core/design_tokens.dart';
import '../../widgets/app_empty_state.dart';
import 'account_month_panel.dart';
import '../../widgets/app_motion.dart';
import '../../data/finance_read_repository.dart';
import '../transactions/transactions_page.dart';
import '../../widgets/mobile_navigation.dart';
import '../../widgets/page_intro.dart';
import '../../widgets/adaptive_layout.dart';
import '../help/app_help.dart';
import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import '../../core/supabase_client.dart';
import 'account_form_dialog.dart';
import 'account_wallet.dart';
import 'account_details.dart';

class AccountsPage extends StatefulWidget {
  const AccountsPage({super.key, this.initialAccountId});
  final String? initialAccountId;
  @override
  State<AccountsPage> createState() => _AccountsPageState();
}

class _AccountsPageState extends State<AccountsPage> {
  List<Map<String, dynamic>> accounts = [];
  Map<String, int> currentBalances = {};
  bool loading = true, saving = false;
  String? error;
  int requestId = 0;

  String? selectedAccountId;
  DateTime? displayedMonth;

  Map<String, dynamic>? get selectedAccount {
    for (final account in accounts) {
      if (account['id'].toString() == selectedAccountId) {
        return account;
      }
    }
    return null;
  }

  @override
  void initState() {
    super.initState();
    selectedAccountId = widget.initialAccountId;
    loadAccounts();
  }

  Future<void> loadAccounts() async {
    if (!mounted) return;
    final request = ++requestId;
    setState(() {
      loading = true;
      error = null;
    });
    try {
      final user = supabase.auth.currentUser;
      if (user == null) throw Exception('Debes iniciar sesión nuevamente.');
      final accountFuture = supabase
          .from('accounts')
          .select(
            'id, name, account_type, currency, opening_balance, '
            'institution_id, account_reference, account_number, account_holder, account_iban, is_active, notes, card_design, '
            'created_at, financial_institutions(name, code)',
          )
          .eq('user_id', user.id)
          .order('created_at', ascending: false);
      final values = await Future.wait<Object>([
        accountFuture,
        loadAccountBalances(user.id),
      ]);
      if (supabase.auth.currentUser?.id != user.id) return;
      final result = values[0] as List;
      final balances = values[1] as Map<String, int>;
      if (!mounted || request != requestId) return;

      final sortedAccounts = List<Map<String, dynamic>>.from(result)
        ..sort((a, b) {
          final balanceA = balances[a['id'].toString()] ?? 0;
          final balanceB = balances[b['id'].toString()] ?? 0;
          final hasMoneyA = balanceA > 0;
          final hasMoneyB = balanceB > 0;

          if (hasMoneyA != hasMoneyB) {
            return hasMoneyA ? -1 : 1;
          }

          return a['name'].toString().toLowerCase().compareTo(
            b['name'].toString().toLowerCase(),
          );
        });

      setState(() {
        accounts = sortedAccounts;
        currentBalances = balances;
        if (!accounts.any(
          (account) => account['id'].toString() == selectedAccountId,
        )) {
          selectedAccountId = accounts.isEmpty
              ? null
              : accounts.first['id'].toString();
        }
        loading = false;
      });
    } catch (e) {
      if (!mounted || request != requestId) return;
      setState(() {
        error = e.toString();
        loading = false;
      });
    }
  }

  Future<void> addAccount([Map<String, dynamic>? account]) async {
    if (saving || loading) return;
    final user = supabase.auth.currentUser;
    if (user == null) {
      showMessage('Tu sesión expiró. Inicia sesión nuevamente.');
      return;
    }
    setState(() => saving = true);
    try {
      final data = await showAppMotionDialog<Map<String, dynamic>>(
        context: context,
        builder: (_) => AccountFormDialog(account: account),
      );
      if (data == null || !mounted) return;
      if (supabase.auth.currentUser?.id != user.id) {
        throw StateError('La sesión cambió. Abre nuevamente el formulario.');
      }
      if (account == null) {
        await supabase.from('accounts').insert({...data, 'user_id': user.id});
      } else {
        final changes = <String, dynamic>{
          for (final key in [
            'name',
            'institution_id',
            'account_reference',
            'account_number',
            'account_holder',
            'account_iban',
            'notes',
            'card_design',
            'opening_balance',
          ])
            if (data.containsKey(key)) key: data[key],
        };
        await supabase
            .from('accounts')
            .update(changes)
            .eq('id', account['id'])
            .eq('user_id', user.id)
            .select('id')
            .single();
      }
      if (!mounted) return;
      showMessage(
        account == null
            ? 'Cuenta creada correctamente.'
            : 'Cuenta actualizada correctamente.',
        success: true,
      );
      await loadAccounts();
    } on PostgrestException catch (e) {
      if (mounted) showMessage('Error de base de datos: ${e.message}');
    } catch (e) {
      if (mounted) showMessage('No se pudo guardar la cuenta: $e');
    } finally {
      if (mounted) setState(() => saving = false);
    }
  }

  Future<void> toggleAccount(Map<String, dynamic> account) async {
    if (saving || loading) return;
    final user = supabase.auth.currentUser;
    if (user == null) {
      showMessage('Debes iniciar sesión nuevamente.');
      return;
    }
    final active = account['is_active'] != true;
    setState(() => saving = true);
    try {
      if (!active) {
        final confirmed = await showAppMotionDialog<bool>(
          context: context,
          builder: (context) => AlertDialog(
            title: const Text('Desactivar cuenta'),
            content: Text(
              '¿Desactivar "${account['name']}"? Se conserva su historial. '
              'No aparecerá para nuevos movimientos ni en los totales de cuentas activas.',
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(context, false),
                child: const Text('Cancelar'),
              ),
              FilledButton(
                onPressed: () => Navigator.pop(context, true),
                child: const Text('Desactivar'),
              ),
            ],
          ),
        );
        if (confirmed != true || !mounted) return;
      }
      if (supabase.auth.currentUser?.id != user.id)
        throw StateError('La sesión cambió. Abre nuevamente la pantalla.');
      await supabase
          .from('accounts')
          .update({'is_active': active})
          .eq('id', account['id'])
          .eq('user_id', user.id)
          .select('id')
          .single();
      if (!mounted) return;
      showMessage(
        active ? 'Cuenta activada.' : 'Cuenta desactivada.',
        success: true,
      );
      await loadAccounts();
    } on PostgrestException catch (e) {
      if (mounted) showMessage('No se pudo actualizar: ${e.message}');
    } catch (e) {
      if (mounted) showMessage('No se pudo actualizar: $e');
    } finally {
      if (mounted) setState(() => saving = false);
    }
  }

  void showMessage(String text, {bool success = false}) {
    if (success) {
      showAppSuccess(context, text);
    } else {
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(text)));
    }
  }

  @override
  Widget build(BuildContext context) => GuideScope(
    topic: 'accounts',
    ready: !loading && error == null,
    excludedTargets: {
      if (accounts.isEmpty) ...['wallet', 'details'],
    },
    child: Scaffold(
      appBar: AppBar(
        title: GuideAnchor(id: 'title', child: const Text('Mis cuentas')),
        actions: [
          const AppHelpButton(topic: 'accounts'),
          IconButton(
            onPressed: loading || saving ? null : loadAccounts,
            tooltip: 'Actualizar',
            icon: const Icon(Icons.refresh),
          ),
        ],
      ),
      bottomNavigationBar: compactLayout(context)
          ? Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                SafeArea(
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
                      onPressed: saving || loading || error != null
                          ? null
                          : () => addAccount(),
                      icon: saving
                          ? const SizedBox(
                              width: 18,
                              height: 18,
                              child: CircularProgressIndicator(strokeWidth: 2),
                            )
                          : const Icon(Icons.add),
                      label: Text(saving ? 'Guardando...' : 'Nueva cuenta'),
                    ),
                  ),
                ),
                const MobileNavigation(index: 2),
              ],
            )
          : null,
      floatingActionButton: compactLayout(context)
          ? null
          : GuideAnchor(
              id: 'add',
              child: FloatingActionButton.extended(
                onPressed: saving || loading || error != null
                    ? null
                    : () => addAccount(),
                icon: saving
                    ? const SizedBox(
                        width: 20,
                        height: 20,
                        child: CircularProgressIndicator(strokeWidth: 2),
                      )
                    : const Icon(Icons.add),
                label: Text(saving ? 'Guardando...' : 'Nueva cuenta'),
              ),
            ),
      body: SafeArea(top: false, child: _buildBody()),
    ),
  );

  Widget _buildBody() {
    if (loading) return const Center(child: CircularProgressIndicator());
    if (error != null) {
      return Center(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(AppSpace.lg),
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 500),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                const Icon(Icons.error_outline, size: 48),
                const SizedBox(height: AppSpace.md),
                const Text(
                  'No se pudieron cargar las cuentas',
                  style: TextStyle(fontWeight: FontWeight.bold),
                ),
                const SizedBox(height: AppSpace.sm),
                SelectableText(error!),
                const SizedBox(height: AppSpace.md),
                FilledButton(
                  onPressed: loadAccounts,
                  child: const Text('Reintentar'),
                ),
              ],
            ),
          ),
        ),
      );
    }
    if (accounts.isEmpty) {
      return Center(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(AppSpace.lg),
          child: AppEmptyState(
            icon: Icons.account_balance_wallet_outlined,
            title: 'Tu dinero empieza aquí',
            description:
                'Agrega tu banco, cuenta de ahorro o efectivo para ver su saldo y organizar los movimientos.',
            actionLabel: 'Crear primera cuenta',
            onAction: saving ? null : () => addAccount(),
          ),
        ),
      );
    }

    final selected = selectedAccount;
    return Center(
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: widePageMaxWidth),
        child: RefreshIndicator(
          onRefresh: loadAccounts,
          child: ListView(
            physics: const ClampingScrollPhysics(
              parent: AlwaysScrollableScrollPhysics(),
            ),
            padding: EdgeInsets.fromLTRB(
              pageGutter(context),
              AppSpace.md,
              pageGutter(context),
              compactLayout(context) ? AppSpace.lg : 110,
            ),
            children: [
              if (!compactLayout(context))
                const PageIntro(
                  icon: Icons.account_balance_wallet_outlined,
                  title: 'Cuentas y efectivo',
                  description:
                      'Consulta cuánto tienes y revisa los datos de cada cuenta.',
                ),
              GuideAnchor(
                id: 'wallet',
                child: AccountWallet(
                  accounts: accounts,
                  balances: currentBalances,
                  selectedId: selectedAccountId,
                  onSelected: saving
                      ? null
                      : (id) => setState(() => selectedAccountId = id),
                ),
              ),
              const SizedBox(height: AppSpace.md),
              if (selected != null)
                GuideAnchor(
                  id: 'details',
                  child: AppSelectionTransition(
                    selection: '${selected['id']}',
                    child: AccountDetails(
                      account: selected,
                      revision: requestId,
                      onRefresh: loadAccounts,
                      balanceCents:
                          currentBalances[selected['id'].toString()] ?? 0,
                      onMovements: saving
                          ? null
                          : () async {
                              await Navigator.of(context).push(
                                MaterialPageRoute<void>(
                                  builder: (_) => TransactionsPage(
                                    initialAccountId: selected['id'].toString(),
                                  ),
                                ),
                              );
                              if (mounted) await loadAccounts();
                            },
                      onEdit: saving ? null : () => addAccount(selected),
                      onToggle: saving ? null : () => toggleAccount(selected),
                    ),
                  ),
                ),
              if (selected != null) ...[
                const SizedBox(height: AppSpace.md),
                AccountMonthPanel(
                  initialMonth: displayedMonth,
                  onMonthChanged: (value) => displayedMonth = value,
                  account: selected,
                  accounts: accounts,
                  revision: requestId,
                  onHistory: () async {
                    await Navigator.of(context).push(
                      MaterialPageRoute<void>(
                        builder: (_) => TransactionsPage(
                          initialAccountId: '${selected['id']}',
                        ),
                      ),
                    );
                    if (mounted) await loadAccounts();
                  },
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}
