enum MenuDestination {
  accounts,
  cards,
  debts,
  receivables,
  people,
  movements,
  quick,
  bankImport,
  review,
  pending,
  cash,
  goals,
  budgets,
  envelopes,
  recurring,
  statistics,
  networth,
  categoryExpenses,
  reports,
  favorites,
  notes,
  categories,
  rules,
  reliability,
  audit,
  settings,
  humanResources,
}

class MenuGroup {
  const MenuGroup(this.id, this.title, this.destinations);
  final String id, title;
  final List<MenuDestination> destinations;
}

const mainMenuGroups = [
  MenuGroup('money', 'Mi dinero', [
    MenuDestination.accounts,
    MenuDestination.cards,
    MenuDestination.debts,
    MenuDestination.receivables,
    MenuDestination.people,
  ]),
  MenuGroup('movements', 'Movimientos', [
    MenuDestination.movements,
    MenuDestination.quick,
    MenuDestination.review,
  ]),
  MenuGroup('planning', 'Planificación', [
    MenuDestination.cash,
    MenuDestination.goals,
    MenuDestination.budgets,
    MenuDestination.envelopes,
    MenuDestination.recurring,
  ]),
  MenuGroup('analysis', 'Análisis', [
    MenuDestination.statistics,
    MenuDestination.reports,
    MenuDestination.categoryExpenses,
    MenuDestination.networth,
    MenuDestination.favorites,
    MenuDestination.reliability,
  ]),
  MenuGroup('organization', 'Organización', [
    MenuDestination.notes,
    MenuDestination.humanResources,
  ]),
  MenuGroup('settings', 'Configuración', [MenuDestination.settings]),
];
const settingsMaintenanceDestinations = [
  MenuDestination.categories,
  MenuDestination.rules,
  MenuDestination.bankImport,
  MenuDestination.pending,
  MenuDestination.audit,
];

const menuLabels = {
  MenuDestination.accounts: 'Cuentas y efectivo',
  MenuDestination.cards: 'Tarjetas de crédito',
  MenuDestination.debts: 'Préstamos por pagar',
  MenuDestination.receivables: 'Préstamos por cobrar',
  MenuDestination.people: 'Cuentas con personas',
  MenuDestination.movements: 'Ver movimientos',
  MenuDestination.quick: 'Registro rápido',
  MenuDestination.bankImport: 'Importar archivo',
  MenuDestination.review: 'Revisar duplicados',
  MenuDestination.pending: 'Pendientes de sincronizar',
  MenuDestination.cash: 'Disponible y proyección',
  MenuDestination.goals: 'Metas de ahorro',
  MenuDestination.budgets: 'Presupuestos',
  MenuDestination.envelopes: 'Presupuesto por sobres',
  MenuDestination.recurring: 'Gastos fijos y suscripciones',
  MenuDestination.statistics: 'Estadísticas',
  MenuDestination.networth: 'Patrimonio',
  MenuDestination.categoryExpenses: 'Gastos por categoría',
  MenuDestination.reports: 'Reportes PDF / Excel',
  MenuDestination.favorites: 'Reportes favoritos',
  MenuDestination.notes: 'Notas',
  MenuDestination.categories: 'Categorías',
  MenuDestination.rules: 'Reglas de categoría',
  MenuDestination.reliability: 'Revisar cifras y cierre mensual',
  MenuDestination.audit: 'Historial de cambios',
  MenuDestination.settings: 'Configuración',
  MenuDestination.humanResources: 'Recursos Humanos',
};

const menuRefreshesDashboard = {
  MenuDestination.humanResources,
  MenuDestination.settings,
  MenuDestination.bankImport,
  MenuDestination.review,
  MenuDestination.pending,
  MenuDestination.quick,
  MenuDestination.cash,
  MenuDestination.goals,
  MenuDestination.recurring,
};
