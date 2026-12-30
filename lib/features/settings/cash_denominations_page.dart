import '../../core/design_tokens.dart';
import 'package:supabase_flutter/supabase_flutter.dart' show PostgrestException;
import 'package:flutter/material.dart';
import '../../core/supabase_client.dart';
import '../../data/productivity_repository.dart';
import '../../utils/money.dart';
import '../accounts/cash_count_logic.dart';
import '../help/app_help.dart';

class CashDenominationsPage extends StatefulWidget {
  const CashDenominationsPage({super.key, this.initialCurrency = 'USD'});
  final String initialCurrency;
  @override
  State<CashDenominationsPage> createState() => _CashDenominationsPageState();
}

class _CashDenominationsPageState extends State<CashDenominationsPage> {
  late String currency;
  String? revision, owner, error;
  bool busy = true, saving = false, archived = false, dialogOpen = false;
  int request = 0;
  List<CashDenomination> rows = [];
  @override
  void initState() {
    super.initState();
    currency = widget.initialCurrency;
    load();
  }

  @override
  void dispose() {
    request++;
    super.dispose();
  }

  String readableError(Object e) {
    if (e is PostgrestException) {
      if (['PGRST202', 'PGRST205', '42P01', '42883'].contains(e.code))
        return 'Las denominaciones todavía no están disponibles. Revisa que la app esté actualizada.';
      return e.message;
    }
    if (e is StateError) return '${e.message}';
    return 'Comprueba tu conexión y vuelve a intentarlo.';
  }

  Future<void> load() async {
    final token = ++request;
    setState(() {
      busy = true;
      error = null;
      revision = null;
    });
    try {
      final uid = productivityUser();
      final result = Map<String, dynamic>.from(
        await supabase.rpc(
              'app_cash_catalog_v2',
              params: {'p_currency': currency},
            )
            as Map,
      );
      checkProductivityUser(uid);
      if (mounted && token == request)
        setState(() {
          rows = parseCashDenominations(
            currency,
            List<dynamic>.from(result['rows'] as List),
          );
          owner = uid;
          revision = '${result['revision']}';
          busy = false;
        });
    } catch (e) {
      if (mounted && token == request)
        setState(() {
          busy = false;
          error =
              'No se pudieron cargar las denominaciones: ${readableError(e)}';
        });
    }
  }

  Future<void> write({
    CashDenomination? old,
    required CashKind kind,
    required int minor,
    required bool active,
  }) async {
    if (owner == null || revision == null || busy || saving) return;
    setState(() => saving = true);
    try {
      checkProductivityUser(owner!);
      await supabase.rpc(
        'app_edit_cash_denomination_v2',
        params: {
          'p_currency': currency,
          'p_expected': revision,
          'p_kind': kind.name,
          'p_minor': minor,
          'p_active': active,
          'p_old_kind': old?.kind.name,
          'p_old_minor': old?.minor,
        },
      );
      checkProductivityUser(owner!);
      if (mounted) {
        if (!active) archived = true;
        await load();
        if (mounted)
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(
              content: Text(
                'Denominaciones actualizadas. Los conteos anteriores se conservaron.',
              ),
            ),
          );
      }
    } catch (e) {
      if (mounted)
        setState(
          () => error =
              'No se confirmó el cambio: ${readableError(e)}\nActualiza y revisa el catálogo antes de repetirlo.',
        );
    } finally {
      if (mounted) setState(() => saving = false);
    }
  }

  Future<void> edit([CashDenomination? old]) async {
    if (dialogOpen || busy || saving || revision == null) return;
    dialogOpen = true;
    final selected = await showDialog<Map<String, dynamic>>(
      context: context,
      builder: (_) => _DenominationForm(currency: currency, original: old),
    );
    dialogOpen = false;
    if (selected != null && mounted)
      await write(
        old: old,
        kind: selected['kind'] as CashKind,
        minor: selected['minor'] as int,
        active: selected['active'] as bool,
      );
  }

  Future<void> restore() async {
    if (saving || busy || revision == null || owner == null) return;
    final yes = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('¿Restaurar valores iniciales?'),
        content: Text(
          'Se activarán las denominaciones iniciales de $currency. Las personalizadas se archivarán y los conteos guardados no cambiarán.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Cancelar'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Restaurar'),
          ),
        ],
      ),
    );
    if (yes != true || !mounted) return;
    setState(() => saving = true);
    try {
      checkProductivityUser(owner!);
      await supabase.rpc(
        'app_reset_cash_denominations_v2',
        params: {'p_currency': currency, 'p_expected': revision},
      );
      checkProductivityUser(owner!);
      if (mounted) await load();
    } catch (e) {
      if (mounted)
        setState(
          () => error = 'No se confirmó la restauración: ${readableError(e)}',
        );
    } finally {
      if (mounted) setState(() => saving = false);
    }
  }

  Widget section(CashKind kind) {
    final list = rows
        .where((d) => d.kind == kind && (archived || d.active))
        .toList();
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(AppSpace.md),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                Icon(
                  kind == CashKind.note
                      ? Icons.payments_outlined
                      : Icons.monetization_on_outlined,
                ),
                const SizedBox(width: AppSpace.sm),
                Expanded(
                  child: Text(
                    kind == CashKind.note ? 'Billetes' : 'Monedas',
                    style: Theme.of(context).textTheme.titleLarge,
                  ),
                ),
              ],
            ),
            const SizedBox(height: AppSpace.md),
            if (list.isEmpty)
              const Padding(
                padding: EdgeInsets.all(AppSpace.md),
                child: Text('No hay denominaciones para mostrar.'),
              ),
            for (final d in list)
              ListTile(
                contentPadding: EdgeInsets.zero,
                title: Text(formatMoneyCents(d.units, currency)),
                subtitle: Text(
                  d.active ? 'Disponible para contar' : 'Archivada',
                ),
                trailing: PopupMenuButton<String>(
                  enabled: !saving && !busy,
                  tooltip: 'Opciones de ${formatMoneyCents(d.units, currency)}',
                  onSelected: (action) {
                    if (action == 'edit')
                      edit(d);
                    else
                      write(
                        old: d,
                        kind: d.kind,
                        minor: d.minor,
                        active: !d.active,
                      );
                  },
                  itemBuilder: (_) => [
                    const PopupMenuItem(
                      value: 'edit',
                      child: Text('Editar tipo o valor'),
                    ),
                    PopupMenuItem(
                      value: 'toggle',
                      child: Text(d.active ? 'Archivar' : 'Activar'),
                    ),
                  ],
                ),
                onTap: saving || busy ? null : () => edit(d),
              ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) => PopScope(
    canPop: !saving,
    child: GuideScope(
      topic: 'cash_denominations',
      ready: !busy && !saving && revision != null,
      child: Scaffold(
        appBar: AppBar(
          title: const GuideAnchor(
            id: 'title',
            child: Text('Denominaciones de efectivo'),
          ),
          actions: [
            const AppHelpButton(topic: 'cash_denominations'),
            IconButton(
              onPressed: busy || saving ? null : load,
              tooltip: 'Actualizar',
              icon: const Icon(Icons.refresh),
            ),
          ],
        ),
        body: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 1100),
            child: ListView(
              padding: const EdgeInsets.all(AppSpace.lg),
              children: [
                const Text(
                  'Define las denominaciones que utilizas. Se aplican a tus cuentas de efectivo de esta moneda; no cambian el dinero ni los conteos anteriores.',
                ),
                const SizedBox(height: AppSpace.md),
                GuideAnchor(
                  id: 'currency',
                  child: DropdownButtonFormField<String>(
                    initialValue: currency,
                    isExpanded: true,
                    decoration: const InputDecoration(
                      labelText: 'Moneda del catálogo',
                    ),
                    items: const [
                      DropdownMenuItem(
                        value: 'USD',
                        child: Text('Dólares · USD'),
                      ),
                      DropdownMenuItem(
                        value: 'NIO',
                        child: Text('Córdobas · C\$'),
                      ),
                    ],
                    onChanged: busy || saving
                        ? null
                        : (v) {
                            if (v != null && v != currency) {
                              currency = v;
                              rows = [];
                              load();
                            }
                          },
                  ),
                ),
                if (busy || saving) const LinearProgressIndicator(),
                if (error != null)
                  Padding(
                    padding: const EdgeInsets.symmetric(vertical: AppSpace.md),
                    child: Text(error!),
                  ),
                const SizedBox(height: AppSpace.md),
                GuideAnchor(
                  id: 'add',
                  child: Wrap(
                    spacing: AppSpace.md,
                    runSpacing: AppSpace.sm,
                    children: [
                      FilledButton.icon(
                        onPressed: busy || saving || revision == null
                            ? null
                            : () => edit(),
                        icon: const Icon(Icons.add),
                        label: const Text('Agregar denominación'),
                      ),
                      TextButton.icon(
                        onPressed: busy || saving || revision == null
                            ? null
                            : restore,
                        icon: const Icon(Icons.restore),
                        label: const Text('Restaurar iniciales'),
                      ),
                    ],
                  ),
                ),
                SwitchListTile(
                  contentPadding: EdgeInsets.zero,
                  title: const Text('Mostrar archivadas'),
                  subtitle: Text(
                    '${rows.where((d) => d.active).length} activas · máximo 40 por moneda',
                  ),
                  value: archived,
                  onChanged: (v) => setState(() => archived = v),
                ),
                GuideAnchor(
                  id: 'catalog',
                  child: LayoutBuilder(
                    builder: (ctx, box) {
                      final columns =
                          box.maxWidth >= 760 &&
                              MediaQuery.textScalerOf(ctx).scale(16) <= 22
                          ? 2
                          : 1;
                      final width =
                          (box.maxWidth - (columns - 1) * 16) / columns;
                      return Wrap(
                        spacing: AppSpace.md,
                        runSpacing: AppSpace.md,
                        children: [
                          for (final k in CashKind.values)
                            SizedBox(width: width, child: section(k)),
                        ],
                      );
                    },
                  ),
                ),
                const SizedBox(height: AppSpace.md),
                const Text(
                  'Archivar oculta una denominación en conteos nuevos. Un borrador o una copia del historial puede conservarla marcada como archivada para que no pierdas cantidades ya contadas.',
                ),
              ],
            ),
          ),
        ),
      ),
    ),
  );
}

class _DenominationForm extends StatefulWidget {
  const _DenominationForm({required this.currency, this.original});
  final String currency;
  final CashDenomination? original;
  @override
  State<_DenominationForm> createState() => _DenominationFormState();
}

class _DenominationFormState extends State<_DenominationForm> {
  final form = GlobalKey<FormState>();
  late final TextEditingController value;
  late CashKind kind;
  late bool active;
  @override
  void initState() {
    super.initState();
    final old = widget.original;
    kind = old?.kind ?? CashKind.note;
    active = old?.active ?? true;
    value = TextEditingController(
      text: old == null
          ? ''
          : '${old.minor ~/ 100}.${(old.minor % 100).toString().padLeft(2, '0')}',
    );
  }

  @override
  void dispose() {
    value.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => AlertDialog(
    title: Text(
      widget.original == null ? 'Nueva denominación' : 'Editar denominación',
    ),
    content: SizedBox(
      width: 480,
      child: SingleChildScrollView(
        child: Form(
          key: form,
          autovalidateMode: AutovalidateMode.onUserInteraction,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                widget.currency == 'NIO' ? 'Córdobas (C\$)' : 'Dólares (USD)',
              ),
              const SizedBox(height: AppSpace.md),
              DropdownButtonFormField<CashKind>(
                initialValue: kind,
                isExpanded: true,
                decoration: const InputDecoration(labelText: 'Tipo'),
                items: const [
                  DropdownMenuItem(
                    value: CashKind.note,
                    child: Text('Billete'),
                  ),
                  DropdownMenuItem(value: CashKind.coin, child: Text('Moneda')),
                ],
                onChanged: (v) => setState(() => kind = v!),
              ),
              const SizedBox(height: AppSpace.md),
              TextFormField(
                controller: value,
                autofocus: true,
                keyboardType: const TextInputType.numberWithOptions(
                  decimal: true,
                ),
                decoration: const InputDecoration(
                  labelText: 'Valor de una unidad',
                  hintText: 'Ej. 500 o 0.25',
                  helperText: 'Hasta dos decimales, sin separadores de miles.',
                  helperMaxLines: 2,
                ),
                validator: (v) => cashDenominationMinor(v ?? '') == null
                    ? 'Indica un valor entre 0.01 y 1,000,000.00.'
                    : null,
              ),
              SwitchListTile(
                contentPadding: EdgeInsets.zero,
                title: const Text('Usar en conteos nuevos'),
                value: active,
                onChanged: (v) => setState(() => active = v),
              ),
              if (widget.original != null)
                const Text(
                  'Cambiar el tipo o valor archiva la denominación anterior. El historial conserva sus importes originales.',
                ),
            ],
          ),
        ),
      ),
    ),
    actions: [
      TextButton(
        onPressed: () => Navigator.pop(context),
        child: const Text('Cancelar'),
      ),
      FilledButton(
        onPressed: () {
          if (form.currentState!.validate())
            Navigator.pop(context, {
              'kind': kind,
              'minor': cashDenominationMinor(value.text)!,
              'active': active,
            });
        },
        child: const Text('Guardar'),
      ),
    ],
  );
}
