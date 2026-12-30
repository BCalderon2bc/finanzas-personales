import '../../core/design_tokens.dart';
import 'package:flutter/material.dart';
import 'interactive_guide.dart';
import 'guide_destinations.dart';
import 'help_content.dart';
import 'movement_practice_page.dart';
export 'interactive_guide.dart';
export 'help_content.dart';

final appHelp = <String, (String, String)>{
  for (final entry in helpArticles.entries)
    entry.key: (entry.value.title, entry.value.plainText),
};

class AppHelpButton extends StatelessWidget {
  const AppHelpButton({super.key, required this.topic, this.iconColor});
  final String topic;
  final Color? iconColor;
  @override
  Widget build(BuildContext context) {
    final scope = GuideScope.maybeOf(context);
    final current = helpArticles.containsKey(scope?.topic)
        ? scope!.topic
        : topic;
    return GuideAnchor(
      id: 'help',
      child: IconButton(
        color: iconColor,
        tooltip: 'Ayuda de esta pantalla',
        icon: const Icon(Icons.help_outline),
        onPressed: () async {
          final action = await showModalBottomSheet<String>(
            context: context,
            isScrollControlled: true,
            builder: (ctx) => SafeArea(
              child: SingleChildScrollView(
                padding: const EdgeInsets.symmetric(vertical: AppSpace.md),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    ListTile(
                      title: Text(
                        helpArticles[current]?.title ?? 'Ayuda de Mi Billete',
                        style: Theme.of(ctx).textTheme.titleLarge,
                      ),
                      subtitle: const Text('Elige cómo quieres aprender.'),
                    ),
                    if (scope != null)
                      ListTile(
                        leading: const Icon(Icons.explore_outlined),
                        title: const Text('Recorrido por esta pantalla'),
                        subtitle: const Text(
                          'Continúa donde lo dejaste; no cambia tus datos.',
                        ),
                        onTap: () => Navigator.pop(ctx, 'guide'),
                      ),
                    if (scope != null)
                      ListTile(
                        leading: const Icon(Icons.replay),
                        title: const Text('Empezar el recorrido de nuevo'),
                        onTap: () => Navigator.pop(ctx, 'restart'),
                      ),
                    ListTile(
                      leading: const Icon(Icons.article_outlined),
                      title: const Text('Leer los pasos de esta pantalla'),
                      onTap: () => Navigator.pop(ctx, 'read'),
                    ),
                    ListTile(
                      leading: const Icon(Icons.search),
                      title: const Text('Buscar en el manual completo'),
                      onTap: () => Navigator.pop(ctx, 'manual'),
                    ),
                    if (current == 'movements' || current == 'movement_form')
                      ListTile(
                        leading: const Icon(Icons.science_outlined),
                        title: const Text('Practicar con datos de ejemplo'),
                        subtitle: const Text(
                          'Crear y editar sin afectar tus cuentas.',
                        ),
                        onTap: () => Navigator.pop(ctx, 'practice'),
                      ),
                  ],
                ),
              ),
            ),
          );
          if (!context.mounted) return;
          if (action == 'guide' || action == 'restart')
            await scope?.start(restart: action == 'restart');
          if (!context.mounted) return;
          if (action == 'read')
            await Navigator.push<void>(
              context,
              MaterialPageRoute(
                builder: (_) => HelpArticlePage(topic: current),
              ),
            );
          if (action == 'manual')
            await Navigator.push<void>(
              context,
              MaterialPageRoute(
                builder: (_) => AppManualPage(initialTopic: current),
              ),
            );
          if (action == 'practice')
            await Navigator.push<void>(
              context,
              MaterialPageRoute(builder: (_) => const MovementPracticePage()),
            );
        },
      ),
    );
  }
}

class HelpArticleBody extends StatelessWidget {
  const HelpArticleBody({
    super.key,
    required this.topic,
    this.showLaunch = true,
  });
  final String topic;
  final bool showLaunch;
  @override
  Widget build(BuildContext context) {
    final article = helpArticles[topic] ?? helpArticles['start']!;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        SelectableText(
          article.summary,
          style: Theme.of(context).textTheme.titleMedium,
        ),
        const SizedBox(height: AppSpace.md),
        for (final section in article.sections)
          Padding(
            padding: const EdgeInsets.only(bottom: AppSpace.lg),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  section.title,
                  style: Theme.of(context).textTheme.titleMedium?.copyWith(
                    fontWeight: FontWeight.w700,
                  ),
                ),
                const SizedBox(height: AppSpace.sm),
                SelectableText(
                  section.text,
                  key: PageStorageKey('help-text-$topic-${section.title}'),
                ),
              ],
            ),
          ),
        if (showLaunch && hasGuideDestination(topic))
          OutlinedButton.icon(
            icon: const Icon(Icons.explore_outlined),
            label: const Text('Abrir pantalla e iniciar recorrido'),
            onPressed: () => openGuideDestination(context, topic),
          ),
        if (!hasGuideDestination(topic) && topic != 'start')
          Text(
            helpEntryPaths[topic] ??
                'Para recorrer los controles, abre esta pantalla y pulsa su botón de ayuda (?).',
          ),
        if (topic == 'movements')
          TextButton.icon(
            icon: const Icon(Icons.science_outlined),
            label: const Text('Practicar con datos de ejemplo'),
            onPressed: () => Navigator.push(
              context,
              MaterialPageRoute(builder: (_) => const MovementPracticePage()),
            ),
          ),
      ],
    );
  }
}

class HelpArticlePage extends StatelessWidget {
  const HelpArticlePage({super.key, required this.topic});
  final String topic;
  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: Text(helpArticles[topic]?.title ?? 'Ayuda')),
    body: Center(
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 800),
        child: ListView(
          padding: const EdgeInsets.all(AppSpace.lg),
          children: [HelpArticleBody(topic: topic)],
        ),
      ),
    ),
  );
}

class AppManualPage extends StatefulWidget {
  const AppManualPage({super.key, this.initialTopic});
  final String? initialTopic;
  @override
  State<AppManualPage> createState() => _AppManualPageState();
}

class _AppManualPageState extends State<AppManualPage> {
  final search = TextEditingController();
  String query = '';
  @override
  void dispose() {
    search.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final topics = helpArticles.entries
        .where((e) => matchesHelp(e.value, query))
        .toList();
    if (query.trim().isEmpty && widget.initialTopic != null) {
      final index = topics.indexWhere((e) => e.key == widget.initialTopic);
      if (index > 0) topics.insert(0, topics.removeAt(index));
    }
    return Scaffold(
      appBar: AppBar(title: const Text('Manual de Mi Billete')),
      body: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 900),
          child: Column(
            children: [
              Padding(
                padding: const EdgeInsets.all(AppSpace.md),
                child: TextField(
                  controller: search,
                  onChanged: (v) => setState(() => query = v),
                  decoration: InputDecoration(
                    labelText: 'Buscar una tarea o una pantalla',
                    hintText: 'Ejemplo: cambiar moneda, cuotas, notificaciones',
                    prefixIcon: const Icon(Icons.search),
                    suffixIcon: query.isEmpty
                        ? null
                        : IconButton(
                            tooltip: 'Limpiar búsqueda',
                            icon: const Icon(Icons.clear),
                            onPressed: () {
                              search.clear();
                              setState(() => query = '');
                            },
                          ),
                  ),
                ),
              ),
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: AppSpace.lg),
                child: Align(
                  alignment: Alignment.centerLeft,
                  child: Text(
                    '${topics.length} temas · lee los pasos o abre un recorrido',
                  ),
                ),
              ),
              Expanded(
                child: topics.isEmpty
                    ? const Center(
                        child: Padding(
                          padding: EdgeInsets.all(AppSpace.lg),
                          child: Text(
                            'No encontramos ese texto. Prueba con una palabra como saldo, pago o cuenta.',
                          ),
                        ),
                      )
                    : ListView.builder(
                        padding: const EdgeInsets.all(AppSpace.md),
                        itemCount: topics.length,
                        itemBuilder: (context, index) {
                          final entry = topics[index];
                          return Card(
                            child: ExpansionTile(
                              key: PageStorageKey(
                                'manual-topic-v3-${entry.key}',
                              ),
                              initiallyExpanded:
                                  query.isEmpty &&
                                  entry.key == (widget.initialTopic ?? 'start'),
                              title: Text(entry.value.title),
                              subtitle: Text(entry.value.summary),
                              children: [
                                Padding(
                                  padding: const EdgeInsets.fromLTRB(
                                    AppSpace.md,
                                    AppSpace.micro,
                                    AppSpace.md,
                                    AppSpace.md,
                                  ),
                                  child: HelpArticleBody(topic: entry.key),
                                ),
                              ],
                            ),
                          );
                        },
                      ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
