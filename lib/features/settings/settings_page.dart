import '../../core/design_tokens.dart';
import 'quick_actions_settings_page.dart';
import '../onboarding/initial_setup_page.dart';
import '../attachments/attachments_page.dart';
import 'username_login_page.dart';
import '../categories/categories_page.dart';
import '../tools/tools_page.dart';
import '../tools/import_page.dart';
import '../tools/queue_page.dart';
import '../reliability/audit_page.dart';
import '../../widgets/responsive_app_bar.dart';
import '../../widgets/app_motion.dart';
import 'cash_denominations_page.dart';
import '../reliability/menu_preferences_page.dart';
import '../tools/backup_page.dart';
import '../notifications/web_push_settings_page.dart';
import 'appearance_page.dart';
import '../productivity/personal_preferences_page.dart';
import '../../core/app_theme.dart' show appMuted, primaryColor;
import '../help/app_help.dart';
import 'package:flutter/material.dart';
import '../../core/supabase_client.dart';
import '../../data/exchange_rate.dart';
import '../../data/financial_settings_repository.dart';
import '../auth/change_password_page.dart';
import '../auth/change_email_page.dart';
import '../auth/change_name_page.dart';

class SettingsPage extends StatefulWidget {
  const SettingsPage({
    super.key,
    this.profileOnly = false,
    this.financeOnly = false,
  }) : assert(!(profileOnly && financeOnly));
  final bool profileOnly, financeOnly;
  @override
  State<SettingsPage> createState() => _SettingsPageState();
}

class _SettingsPageState extends State<SettingsPage> {
  final formKey = GlobalKey<FormState>();
  final controller = TextEditingController();
  String? ownerId, error;
  bool loading = true, saving = false;
  FinancialSettings? current;

  @override
  void initState() {
    super.initState();
    if (!widget.financeOnly) {
      loading = false;
    } else {
      load();
    }
  }

  @override
  void dispose() {
    controller.dispose();
    super.dispose();
  }

  Future<void> load() async {
    setState(() {
      loading = true;
      error = null;
    });
    final userId = supabase.auth.currentUser?.id;
    try {
      final result = await loadFinancialSettings();
      if (!mounted) {
        return;
      }
      if (supabase.auth.currentUser?.id != userId) {
        throw StateError('La sesión cambió. Abre nuevamente Configuraciones.');
      }
      setState(() {
        ownerId = userId;
        current = result;
        controller.text = result?.rate.decimal ?? '';
        loading = false;
      });
    } catch (e) {
      if (mounted) {
        setState(() {
          loading = false;
          error = '$e';
        });
      }
    }
  }

  Future<void> save() async {
    if (loading ||
        saving ||
        ownerId == null ||
        !formKey.currentState!.validate()) {
      return;
    }
    final rate = ExchangeRate.tryParse(controller.text)!;
    FocusScope.of(context).unfocus();
    setState(() => saving = true);
    try {
      await saveFinancialSettings(rate, ownerId!);
      if (!mounted) {
        return;
      }
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Tasa guardada. El inicio recalculará los totales.'),
        ),
      );
      Navigator.pop(context);
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text('No se pudo guardar: $e')));
      }
    } finally {
      if (mounted) {
        setState(() => saving = false);
      }
    }
  }

  Future<void> openChangeName() async {
    final name = await Navigator.push<String>(
      context,
      MaterialPageRoute(builder: (_) => const ChangeNamePage()),
    );
    if (mounted && name != null) {
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(const SnackBar(content: Text('Nombre actualizado.')));
    }
  }

  Widget accountAction(String title, IconData icon, VoidCallback onTap) =>
      ListTile(
        leading: Icon(icon),
        title: Text(title),
        trailing: const Icon(Icons.chevron_right_rounded),
        onTap: saving ? null : onTap,
        enabled: !saving,
      );

  Future<void> openSetting(Widget page) async {
    await Navigator.of(
      context,
    ).push<void>(MaterialPageRoute(builder: (_) => page));
    if (mounted) setState(() {});
  }

  Widget settingsGroup(
    String title,
    String subtitle,
    IconData icon,
    List<Widget> buttons,
  ) => AppReveal(
    child: Card(
      margin: EdgeInsets.zero,
      clipBehavior: Clip.antiAlias,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Container(
            padding: const EdgeInsets.all(AppSpace.md),
            color: Theme.of(
              context,
            ).colorScheme.primary.withValues(alpha: .035),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Icon(
                  icon,
                  size: 22,
                  color: Theme.of(context).colorScheme.primary,
                ),
                const SizedBox(width: AppSpace.sm),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        title,
                        style: const TextStyle(
                          fontSize: AppType.section,
                          fontWeight: FontWeight.w700,
                          height: 1.25,
                        ),
                      ),
                      const SizedBox(height: AppSpace.micro),
                      Text(
                        subtitle,
                        style: TextStyle(
                          fontSize: AppType.caption,
                          height: 1.35,
                          color: Theme.of(context).colorScheme.onSurfaceVariant,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
          for (var i = 0; i < buttons.length; i++) ...[
            if (i > 0) const Divider(height: 1, indent: 16, endIndent: 16),
            buttons[i],
          ],
        ],
      ),
    ),
  );
  Widget settingsHub(BuildContext context) => GuideScope(
    topic: 'settings',
    ready: true,
    child: Scaffold(
      appBar: responsiveAppBar(
        context,
        title: const GuideAnchor(id: 'title', child: Text('Configuración')),
        actions: const [AppHelpButton(topic: 'settings')],
      ),
      body: SafeArea(
        top: false,
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 1280),
            child: ListView(
              padding: EdgeInsets.all(
                MediaQuery.sizeOf(context).width < 600
                    ? AppSpace.md
                    : AppSpace.lg,
              ),
              children: [
                LayoutBuilder(
                  builder: (ctx, box) {
                    final textScale =
                        MediaQuery.textScalerOf(ctx).scale(16) / 16;
                    final twoColumns =
                        box.maxWidth >= 880 && box.maxWidth >= 850 * textScale;
                    final groups = [
                      Card(
                        margin: EdgeInsets.zero,
                        clipBehavior: Clip.antiAlias,
                        child: settingsButton(
                          'initial_setup',
                          'Configuración inicial guiada',
                          'Empieza paso a paso o retoma tu revisión',
                          Icons.flag_outlined,
                          const InitialSetupPage(),
                        ),
                      ),
                      settingsGroup(
                        'Personalización',
                        'Cómo se ve y qué opciones aparecen',
                        Icons.tune,
                        [
                          settingsButton(
                            'appearance',
                            'Apariencia',
                            'Colores, fuente y animaciones',
                            Icons.palette_outlined,
                            const AppearancePage(),
                          ),
                          settingsButton(
                            'personal_home',
                            'Personalizar Inicio',
                            'Secciones, orden y recordatorios',
                            Icons.dashboard_customize_outlined,
                            const PersonalPreferencesPage(),
                          ),
                          settingsButton(
                            'quick_actions',
                            'Accesos rápidos',
                            'Elige los botones de Inicio y su orden',
                            Icons.apps_rounded,
                            const QuickActionsSettingsPage(),
                          ),
                          settingsButton(
                            'menu',
                            'Personalizar menú',
                            'Muestra solo las opciones que utilizas',
                            Icons.menu_open_rounded,
                            const MenuPreferencesPage(),
                          ),
                        ],
                      ),
                      settingsGroup(
                        'Finanzas',
                        'Monedas y efectivo',
                        Icons.account_balance_wallet_outlined,
                        [
                          settingsButton(
                            'rate',
                            'Tasa de cambio',
                            'Tasa general en córdobas por dólar',
                            Icons.currency_exchange,
                            const SettingsPage(financeOnly: true),
                          ),
                          settingsButton(
                            'denominations',
                            'Denominaciones de efectivo',
                            'Agrega o edita billetes y monedas',
                            Icons.payments_outlined,
                            const CashDenominationsPage(),
                          ),
                        ],
                      ),
                      settingsGroup(
                        'Organización y mantenimiento',
                        'Categorías, automatización y control de datos',
                        Icons.build_circle_outlined,
                        [
                          settingsButton(
                            'categories',
                            'Categorías',
                            'Crea, edita o desactiva categorías',
                            Icons.category_outlined,
                            const CategoriesPage(),
                          ),
                          settingsButton(
                            'rules',
                            'Reglas de categoría',
                            'Organiza la clasificación automática',
                            Icons.rule,
                            const ToolCollectionPage(kind: 'rule'),
                          ),
                          settingsButton(
                            'import',
                            'Importar archivo',
                            'Revisa e importa movimientos',
                            Icons.file_upload_outlined,
                            const BankImportPage(),
                          ),
                          settingsButton(
                            'pending',
                            'Pendientes de sincronizar',
                            'Revisa registros guardados en este dispositivo',
                            Icons.sync_outlined,
                            const PendingQueuePage(),
                          ),
                          settingsButton(
                            'audit',
                            'Historial de cambios',
                            'Consulta quién cambió tus registros',
                            Icons.history_outlined,
                            const FinancialAuditPage(),
                          ),
                        ],
                      ),
                      settingsGroup(
                        'Avisos y datos',
                        'Notificaciones y copias de seguridad',
                        Icons.notifications_outlined,
                        [
                          settingsButton(
                            'notifications',
                            'Notificaciones',
                            'Resumen diario, horario y privacidad',
                            Icons.notifications_outlined,
                            const WebPushSettingsPage(),
                          ),
                          settingsButton(
                            'attachments',
                            'Adjuntos',
                            'Consulta archivos, tamaños y elimina los que no necesitas',
                            Icons.folder_open_outlined,
                            const AttachmentsPage(),
                          ),
                          settingsButton(
                            'backup',
                            'Respaldar y restaurar',
                            'Exporta o recupera tus datos',
                            Icons.backup_outlined,
                            const FinanceBackupPage(),
                          ),
                        ],
                      ),
                      settingsGroup(
                        'Cuenta y ayuda',
                        'Tu acceso y las instrucciones de uso',
                        Icons.person_outline,
                        [
                          settingsButton(
                            'username_login',
                            'Acceso con nombre de usuario',
                            'Define un usuario como alternativa al correo',
                            Icons.alternate_email,
                            const UsernameLoginPage(),
                          ),
                          settingsButton(
                            'profile',
                            'Perfil',
                            'Nombre, correo y contraseña',
                            Icons.person_outline,
                            const SettingsPage(profileOnly: true),
                          ),
                          settingsButton(
                            'manual',
                            'Manual y ayuda',
                            'Busca cómo usar cada función',
                            Icons.menu_book_outlined,
                            const AppManualPage(),
                          ),
                        ],
                      ),
                    ];
                    Widget stack(List<int> indices) => Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        for (var i = 0; i < indices.length; i++) ...[
                          if (i > 0) const SizedBox(height: AppSpace.md),
                          groups[indices[i]],
                        ],
                      ],
                    );
                    return Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        groups.first,
                        const SizedBox(height: AppSpace.md),
                        if (twoColumns)
                          Row(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Expanded(child: stack([1, 2, 5])),
                              const SizedBox(width: AppSpace.md),
                              Expanded(child: stack([3, 4])),
                            ],
                          )
                        else
                          stack([1, 2, 3, 4, 5]),
                      ],
                    );
                  },
                ),
              ],
            ),
          ),
        ),
      ),
    ),
  );

  Widget settingsButton(
    String id,
    String title,
    String subtitle,
    IconData icon,
    Widget page,
  ) => GuideAnchor(
    id: id,
    child: ListTile(
      minTileHeight: 76,
      contentPadding: const EdgeInsets.symmetric(
        horizontal: AppSpace.md,
        vertical: AppSpace.sm,
      ),
      horizontalTitleGap: 12,
      minLeadingWidth: 36,
      leading: Container(
        width: 36,
        height: 36,
        alignment: Alignment.center,
        decoration: BoxDecoration(
          color: Theme.of(context).colorScheme.primary.withValues(alpha: .07),
          borderRadius: BorderRadius.circular(10),
        ),
        child: Icon(
          icon,
          size: 21,
          color: Theme.of(context).colorScheme.primary,
        ),
      ),
      title: Text(
        title,
        style: const TextStyle(
          fontSize: AppType.body,
          fontWeight: FontWeight.w600,
          height: 1.3,
        ),
      ),
      subtitle: Padding(
        padding: const EdgeInsets.only(top: AppSpace.micro),
        child: Text(
          subtitle,
          style: const TextStyle(fontSize: AppType.caption, height: 1.4),
        ),
      ),
      trailing: const Icon(Icons.chevron_right_rounded, size: 20),
      onTap: () => openSetting(page),
    ),
  );

  @override
  Widget build(BuildContext context) =>
      !widget.profileOnly && !widget.financeOnly
      ? settingsHub(context)
      : PopScope(
          canPop: !saving,
          child: GuideScope(
            topic: widget.profileOnly
                ? 'settings_profile'
                : widget.financeOnly
                ? 'settings_rate'
                : 'settings',
            ready: !loading && error == null,
            child: Scaffold(
              appBar: responsiveAppBar(
                context,
                actions: [
                  AppHelpButton(
                    topic: widget.profileOnly
                        ? 'settings_profile'
                        : widget.financeOnly
                        ? 'settings_rate'
                        : 'settings',
                  ),
                ],
                title: GuideAnchor(
                  id: 'title',
                  child: Text(
                    widget.profileOnly
                        ? 'Perfil'
                        : widget.financeOnly
                        ? 'Tasa de cambio'
                        : 'Configuraciones',
                  ),
                ),
              ),
              body: Center(
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 680),
                  child: ListView(
                    padding: const EdgeInsets.all(AppSpace.lg),
                    children: [
                      if (!widget.financeOnly) ...[
                        GuideAnchor(
                          id: 'profile',
                          child: Text(
                            'Cuenta',
                            style: Theme.of(context).textTheme.titleLarge,
                          ),
                        ),
                        const SizedBox(height: AppSpace.sm),
                        Card(
                          child: Column(
                            children: [
                              accountAction(
                                'Cambiar nombre',
                                Icons.badge_outlined,
                                openChangeName,
                              ),
                              const Divider(height: 1),
                              accountAction(
                                'Correo electrónico',
                                Icons.email_outlined,
                                () {
                                  Navigator.push<void>(
                                    context,
                                    MaterialPageRoute(
                                      builder: (_) => const ChangeEmailPage(),
                                    ),
                                  );
                                },
                              ),
                              const Divider(height: 1),
                              accountAction(
                                'Cambiar contraseña',
                                Icons.lock_reset_rounded,
                                () {
                                  Navigator.push<void>(
                                    context,
                                    MaterialPageRoute(
                                      builder: (_) =>
                                          const ChangePasswordPage(),
                                    ),
                                  );
                                },
                              ),
                            ],
                          ),
                        ),
                      ],
                      if (!widget.profileOnly) ...[
                        const SizedBox(height: AppSpace.lg),
                        Text(
                          'Finanzas',
                          style: Theme.of(context).textTheme.titleLarge,
                        ),
                        const SizedBox(height: AppSpace.sm),
                        if (loading)
                          const Center(child: CircularProgressIndicator())
                        else if (error != null) ...[
                          const Text('No se pudo cargar la configuración.'),
                          SelectableText(error!),
                          TextButton(
                            onPressed: load,
                            child: const Text('Reintentar'),
                          ),
                        ] else
                          Card(
                            child: Padding(
                              padding: const EdgeInsets.all(AppSpace.lg),
                              child: Form(
                                key: formKey,
                                child: Column(
                                  crossAxisAlignment:
                                      CrossAxisAlignment.stretch,
                                  children: [
                                    Icon(
                                      Icons.currency_exchange_rounded,
                                      color: primaryColor,
                                      size: 36,
                                    ),
                                    const SizedBox(height: AppSpace.md),
                                    Text(
                                      'Tasa de cambio',
                                      style: Theme.of(
                                        context,
                                      ).textTheme.titleLarge,
                                    ),
                                    const SizedBox(height: AppSpace.sm),
                                    const Text(
                                      'Indica cuántos córdobas equivalen a un dólar. '
                                      'La tasa se guarda en tu cuenta y se utiliza para presentar '
                                      'los totales equivalentes del inicio.',
                                    ),
                                    const SizedBox(height: AppSpace.lg),
                                    GuideAnchor(
                                      id: 'rate',
                                      child: TextFormField(
                                        controller: controller,
                                        enabled: !saving,
                                        keyboardType:
                                            const TextInputType.numberWithOptions(
                                              decimal: true,
                                            ),
                                        decoration: const InputDecoration(
                                          labelText: 'Córdobas por dólar',
                                          prefixText: '1 USD = ',
                                          suffixText: 'C\$',
                                          hintText: 'Ej. 36.62',
                                          border: OutlineInputBorder(),
                                          helperText:
                                              'Tasa manual. Hasta 6 decimales, sin separadores de miles.',
                                          helperMaxLines: 2,
                                        ),
                                        validator: (value) =>
                                            ExchangeRate.tryParse(
                                                  value ?? '',
                                                ) ==
                                                null
                                            ? 'Escribe una tasa mayor que 0 y hasta 1,000,000; máximo 6 decimales.'
                                            : null,
                                        onChanged: (_) => setState(() {}),
                                      ),
                                    ),
                                    const SizedBox(height: AppSpace.md),
                                    if (ExchangeRate.tryParse(controller.text)
                                        case final rate?)
                                      Text(
                                        '\$ 1.00 = C\$ ${rate.decimal}',
                                        style: const TextStyle(
                                          fontWeight: FontWeight.w600,
                                        ),
                                      ),
                                    const SizedBox(height: AppSpace.md),
                                    Text(
                                      'No cambia las monedas ni los importes de tus cuentas, '
                                      'tarjetas o movimientos. Tampoco registra ganancias o pérdidas cambiarias. '
                                      'Se aplica la misma tasa al mes seleccionado y al mes anterior.',
                                      style: TextStyle(
                                        color: appMuted,
                                        height: 1.5,
                                      ),
                                    ),
                                    if (current?.updatedAt
                                        case final date?) ...[
                                      const SizedBox(height: AppSpace.md),
                                      Text(
                                        'Última actualización: ${date.day}/${date.month}/${date.year}',
                                        style: TextStyle(
                                          color: appMuted,
                                          fontSize: AppType.caption,
                                        ),
                                      ),
                                    ],
                                    const SizedBox(height: AppSpace.lg),
                                    GuideAnchor(
                                      id: 'save',
                                      child: FilledButton.icon(
                                        onPressed: saving ? null : save,
                                        icon: saving
                                            ? const SizedBox(
                                                width: 18,
                                                height: 18,
                                                child:
                                                    CircularProgressIndicator(
                                                      strokeWidth: 2,
                                                    ),
                                              )
                                            : const Icon(Icons.save_outlined),
                                        label: Text(
                                          saving
                                              ? 'Guardando...'
                                              : 'Guardar tasa',
                                        ),
                                      ),
                                    ),
                                  ],
                                ),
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
        );
}
