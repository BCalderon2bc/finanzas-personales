import 'package:flutter/material.dart';

typedef HrNavItem = ({String label, IconData icon});

const hrSections = <HrNavItem>[
  (label: 'Resumen', icon: Icons.dashboard_outlined),
  (label: 'Trabajadores', icon: Icons.groups_outlined),
  (label: 'Nómina y prestaciones', icon: Icons.payments_outlined),
  (label: 'Asistencia y vacaciones', icon: Icons.event_available_outlined),
  (label: 'Feriados', icon: Icons.calendar_month_outlined),
  (label: 'Configuración', icon: Icons.settings_outlined),
  (label: 'Prestaciones', icon: Icons.volunteer_activism_outlined),
  (label: 'Préstamos', icon: Icons.account_balance_wallet_outlined),
  (label: 'Reportes', icon: Icons.assessment_outlined),
  (label: 'Cierres', icon: Icons.lock_outline),
];

const hrWorkerSections = <HrNavItem>[
  (label: 'Resumen', icon: Icons.dashboard_outlined),
  (label: 'Datos', icon: Icons.badge_outlined),
  (label: 'Asistencia', icon: Icons.fact_check_outlined),
  (label: 'Vacaciones', icon: Icons.beach_access_outlined),
  (label: 'Nómina', icon: Icons.payments_outlined),
  (label: 'Prestaciones', icon: Icons.volunteer_activism_outlined),
  (label: 'Préstamos', icon: Icons.account_balance_wallet_outlined),
  (label: 'Salarios', icon: Icons.history_outlined),
  (label: 'Documentos', icon: Icons.folder_outlined),
  (label: 'Reportes', icon: Icons.assessment_outlined),
  (label: 'Historial de pagos', icon: Icons.receipt_long_outlined),
];

/// Keep a usable content width even when accessibility text scaling is active.
bool hrUseSidebar(double width, double textScale) =>
    width >= 980 * textScale.clamp(1.0, 1.5);

class HrNavigation extends StatelessWidget {
  const HrNavigation({
    super.key,
    required this.section,
    required this.expanded,
    required this.enabled,
    required this.onSection,
    required this.onToggle,
    this.drawer = false,
  });

  final int section;
  final bool expanded, enabled, drawer;
  final ValueChanged<int> onSection;
  final VoidCallback onToggle;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    Widget item(HrNavItem entry, bool selected, VoidCallback action) {
      return Padding(
        padding: const EdgeInsets.fromLTRB(6, 2, 6, 2),
        child: Material(
          color: selected ? scheme.secondaryContainer : Colors.transparent,
          borderRadius: BorderRadius.circular(10),
          child: expanded
              ? ListTile(
                  enabled: enabled,
                  selected: selected,
                  selectedColor: scheme.onSecondaryContainer,
                  dense: true,
                  minLeadingWidth: 24,
                  horizontalTitleGap: 10,
                  contentPadding: const EdgeInsets.symmetric(horizontal: 10),
                  leading: Icon(entry.icon, size: 21),
                  title: Text(entry.label),
                  onTap: enabled ? action : null,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(10),
                  ),
                )
              : Semantics(
                  selected: selected,
                  child: IconButton(
                    tooltip: entry.label,
                    onPressed: enabled ? action : null,
                    color: selected ? scheme.onSecondaryContainer : null,
                    icon: Icon(entry.icon, size: 22),
                    style: IconButton.styleFrom(
                      minimumSize: const Size(48, 48),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(10),
                      ),
                    ),
                  ),
                ),
        ),
      );
    }

    Widget group(String label) => expanded
        ? Padding(
            padding: const EdgeInsets.fromLTRB(16, 14, 10, 5),
            child: Text(
              label,
              style: theme.textTheme.labelMedium?.copyWith(
                color: scheme.onSurfaceVariant,
              ),
            ),
          )
        : const Divider(indent: 12, endIndent: 12, height: 16);

    return Material(
      color: scheme.surface,
      child: SafeArea(
        top: drawer,
        bottom: true,
        child: Column(
          children: [
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 5),
              child: Row(
                mainAxisAlignment: expanded
                    ? MainAxisAlignment.start
                    : MainAxisAlignment.center,
                children: [
                  if (expanded)
                    Expanded(
                      child: Padding(
                        padding: const EdgeInsets.only(left: 8),
                        child: Text(
                          'Menú de RRHH',
                          style: theme.textTheme.titleSmall,
                        ),
                      ),
                    ),
                  IconButton(
                    tooltip: drawer
                        ? 'Cerrar menú'
                        : (expanded ? 'Contraer menú' : 'Expandir menú'),
                    onPressed: onToggle,
                    icon: Icon(
                      drawer
                          ? Icons.close
                          : (expanded ? Icons.menu_open : Icons.menu),
                    ),
                  ),
                ],
              ),
            ),
            const Divider(height: 1),
            Expanded(
              child: ListView(
                padding: const EdgeInsets.only(bottom: 12, top: 6),
                children: [
                  item(hrSections[0], section == 0, () => onSection(0)),
                  item(hrSections[1], section == 1, () => onSection(1)),
                  for (final i in [2, 3, 4, 6, 7, 8, 9])
                    item(hrSections[i], section == i, () => onSection(i)),
                  group('Administración'),
                  item(hrSections[5], section == 5, () => onSection(5)),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Compact navigation; internal section indices stay stable.
const hrWorkerPrimary = [0, 2, 3, 4, 9];
const hrWorkerPaymentSections = [4, 5, 10];
const hrWorkerMoreSections = [1, 6, 7, 8];

class HrWorkerNavigation extends StatelessWidget {
  const HrWorkerNavigation({
    super.key,
    required this.selected,
    required this.enabled,
    required this.onSelected,
  });

  final int selected;
  final bool enabled;
  final ValueChanged<int> onSelected;

  @override
  Widget build(BuildContext context) {
    final payments = hrWorkerPaymentSections.contains(selected);
    final more = hrWorkerMoreSections.contains(selected);
    Widget chip(int index, String label, {bool? active}) => ChoiceChip(
      key: ValueKey('hr-worker-section-$index'),
      label: Text(label),
      selected: active ?? selected == index,
      showCheckmark: true,
      onSelected: enabled ? (_) => onSelected(index) : null,
    );
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Wrap(
          spacing: 8,
          runSpacing: 6,
          children: [
            chip(0, 'Resumen'),
            chip(2, 'Calendario'),
            chip(3, 'Vacaciones'),
            chip(4, 'Pagos y prestaciones', active: payments),
            chip(9, 'Reportes'),
            PopupMenuButton<int>(
              enabled: enabled,
              tooltip: 'Más opciones del trabajador',
              onSelected: onSelected,
              itemBuilder: (_) => [
                for (final i in hrWorkerMoreSections)
                  PopupMenuItem(
                    value: i,
                    child: Text(hrWorkerSections[i].label),
                  ),
              ],
              child: Chip(
                avatar: Icon(
                  more ? hrWorkerSections[selected].icon : Icons.more_horiz,
                  size: 18,
                ),
                label: Text(
                  more ? 'Más: ${hrWorkerSections[selected].label}' : 'Más',
                ),
              ),
            ),
          ],
        ),
        if (payments) ...[
          const SizedBox(height: 8),
          Wrap(
            spacing: 8,
            runSpacing: 6,
            children: [
              for (final i in hrWorkerPaymentSections)
                ChoiceChip(
                  key: ValueKey('hr-worker-payment-section-$i'),
                  label: Text(hrWorkerSections[i].label),
                  selected: selected == i,
                  onSelected: enabled ? (_) => onSelected(i) : null,
                ),
            ],
          ),
        ],
      ],
    );
  }
}
