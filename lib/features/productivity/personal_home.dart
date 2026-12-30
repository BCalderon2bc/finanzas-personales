import '../../core/design_tokens.dart';
import 'package:flutter/material.dart';
import '../../data/productivity_repository.dart';

class PersonalHome extends StatefulWidget {
  const PersonalHome({
    super.key,
    required this.sections,
    required this.refreshToken,
    this.quickActions,
  });
  final Map<String, Widget Function()> sections;
  final Object refreshToken;
  final Widget Function(Map<String, dynamic>)? quickActions;
  @override
  State<PersonalHome> createState() => _PersonalHomeState();
}

class _PersonalHomeState extends State<PersonalHome>
    with WidgetsBindingObserver {
  Map<String, dynamic> prefs = {};
  String? error;
  int request = 0;
  bool loading = true;
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    load();
  }

  @override
  void didUpdateWidget(covariant PersonalHome old) {
    super.didUpdateWidget(old);
    if (old.refreshToken != widget.refreshToken) load();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) load();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    request++;
    super.dispose();
  }

  Future<void> load() async {
    final token = ++request;
    try {
      final preferences = await loadPersonalPreferences();
      if (!mounted || token != request) return;
      setState(() {
        prefs = preferences;
        loading = false;
        error = null;
      });
    } catch (e) {
      if (mounted && token == request)
        setState(() {
          error = '$e';
          loading = false;
        });
    }
  }

  @override
  Widget build(BuildContext context) {
    final hidden = hiddenHome(prefs);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (loading) const LinearProgressIndicator(),
        if (error != null)
          ListTile(
            title: const Text(
              'No se pudieron cargar las preferencias de Inicio.',
            ),
            subtitle: Text(error!),
            trailing: IconButton(
              icon: const Icon(Icons.refresh),
              onPressed: load,
            ),
          ),
        for (final id in orderedHome(prefs['dashboard_order']))
          if (!loading &&
              !hidden.contains(id) &&
              (widget.sections.containsKey(id) ||
                  id == 'quick_actions' && widget.quickActions != null))
            Padding(
              key: ValueKey(id),
              padding: const EdgeInsets.only(top: AppSpace.md),
              child: id == 'quick_actions' && widget.quickActions != null
                  ? widget.quickActions!(prefs)
                  : widget.sections[id]!(),
            ),
        if (hidden.length == homeSections.length)
          const Padding(
            padding: EdgeInsets.all(AppSpace.lg),
            child: Text(
              'Ocultaste los resúmenes. Puedes volver a activarlos en Configuraciones > Inicio y recordatorios.',
            ),
          ),
      ],
    );
  }
}
