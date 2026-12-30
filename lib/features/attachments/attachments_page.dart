import '../../core/design_tokens.dart';
import '../help/app_help.dart';
import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter/foundation.dart';
import 'package:file_saver/file_saver.dart';
import '../../data/productivity_repository.dart'
    show productivityUser, checkProductivityUser;
import '../../widgets/responsive_app_bar.dart';
import '../person_accounts/person_receipts_dialog.dart' show showFilePreview;
import 'attachment_logic.dart';
import 'attachment_repository.dart';

class AttachmentsPage extends StatefulWidget {
  const AttachmentsPage({super.key});
  @override
  State<AttachmentsPage> createState() => _AttachmentsPageState();
}

class _AttachmentsPageState extends State<AttachmentsPage> {
  late final String owner;
  final searchController = TextEditingController();
  final rows = <AttachmentRow>[];
  AttachmentRow overview = {}, filtered = {};
  bool busy = false, more = false, acting = false;
  String source = 'all', type = 'all', sort = 'newest';
  String? error;
  AttachmentRow? cursor;
  Timer? debounce;
  int request = 0;
  @override
  void initState() {
    super.initState();
    owner = productivityUser();
    load();
  }

  @override
  void dispose() {
    request++;
    debounce?.cancel();
    searchController.dispose();
    super.dispose();
  }

  Future<void> load({bool append = false}) async {
    if (append && busy) return;
    debounce?.cancel();
    final token = ++request;
    setState(() {
      busy = true;
      error = null;
      if (!append) {
        rows.clear();
        cursor = null;
        more = false;
      }
    });
    try {
      final result = await loadAttachments(
        owner,
        search: searchController.text,
        source: source,
        type: type,
        sort: sort,
        cursor: append ? cursor : null,
      );
      if (!mounted || token != request) return;
      setState(() {
        rows.addAll(attachmentRows(result['rows']));
        overview = Map<String, dynamic>.from(result['overview'] as Map);
        filtered = Map<String, dynamic>.from(result['filtered'] as Map);
        more = result['has_more'] == true;
        busy = false;
        if (rows.isNotEmpty)
          cursor = {'key': rows.last['key'], 'id': rows.last['id']};
      });
    } catch (_) {
      if (mounted && token == request)
        setState(() {
          busy = false;
          error =
              'No se pudieron consultar los adjuntos. Revisa la conexión y la instalación de la función.';
        });
    }
  }

  void message(String text) {
    if (mounted)
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(text)));
  }

  Future<void> preview(AttachmentRow file) async {
    if (acting) return;
    setState(() => acting = true);
    try {
      checkProductivityUser(owner);
      final download = await showFilePreview(
        context,
        label: '${file['filename']}',
        sourceName: '${file['id']}',
        load: () => downloadAttachment(file, owner),
        allowDownload: true,
        expanded: true,
      );
      if (download == true && mounted) {
        final bytes = await downloadAttachment(file, owner);
        if (!mounted) return;
        final name = '${file['filename']}';
        final dot = name.lastIndexOf('.');
        final base = dot > 0 ? name.substring(0, dot) : name,
            extension = dot > 0 ? name.substring(dot + 1) : '';
        final saver = FileSaver.instance;
        if (kIsWeb || defaultTargetPlatform == TargetPlatform.linux) {
          await saver.saveFile(
            name: base,
            bytes: bytes,
            fileExtension: extension,
            mimeType: MimeType.custom,
            customMimeType: '${file['mime'] ?? 'application/octet-stream'}',
          );
        } else {
          await saver.saveAs(
            name: base,
            bytes: bytes,
            fileExtension: extension,
            mimeType: MimeType.custom,
            customMimeType: '${file['mime'] ?? 'application/octet-stream'}',
          );
        }
      }
    } catch (_) {
      message(
        'No se pudo abrir el archivo. Puede haber cambiado o ya no estar disponible.',
      );
    } finally {
      if (mounted) setState(() => acting = false);
    }
  }

  Future<void> remove(AttachmentRow file) async {
    if (acting || busy || file['can_remove'] != true) return;
    setState(() => acting = true);
    try {
      final ok = await showDialog<bool>(
        context: context,
        builder: (c) => AlertDialog(
          title: const Text('¿Eliminar este adjunto?'),
          content: Text(
            '${file['filename']}\n${attachmentSize(file['bytes'])}\n\nSe elimina el archivo de forma permanente para quienes tengan acceso. El movimiento, nota o estado de cuenta se conserva. No se puede deshacer.',
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(c, false),
              child: const Text('Cancelar'),
            ),
            FilledButton(
              onPressed: () => Navigator.pop(c, true),
              style: FilledButton.styleFrom(
                backgroundColor: Theme.of(c).colorScheme.error,
              ),
              child: const Text('Eliminar archivo'),
            ),
          ],
        ),
      );
      if (ok != true || !mounted) return;
      await deleteAttachment(file, owner);
      if (!mounted) return;
      message('Adjunto eliminado. El registro se conserva.');
      await load();
    } catch (_) {
      message(
        'No se confirmó la eliminación. Actualiza y revisa si conservas permiso para quitar este archivo.',
      );
      if (mounted) await load();
    } finally {
      if (mounted) setState(() => acting = false);
    }
  }

  Widget stat(String label, String value, IconData icon) => Card(
    child: Padding(
      padding: const EdgeInsets.all(AppSpace.md),
      child: Row(
        children: [
          Icon(icon, color: Theme.of(context).colorScheme.primary),
          const SizedBox(width: AppSpace.md),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(label),
                Text(
                  value,
                  style: const TextStyle(
                    fontSize: AppType.title,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    ),
  );
  Widget fileCard(AttachmentRow file) {
    final contextData = Map<String, dynamic>.from(
      file['context'] as Map? ?? {},
    );
    final icon = switch (file['file_type']) {
      'image' => Icons.image_outlined,
      'pdf' => Icons.picture_as_pdf_outlined,
      _ => Icons.description_outlined,
    };
    return Card(
      margin: const EdgeInsets.only(bottom: AppSpace.sm),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: acting ? null : () => preview(file),
        child: Padding(
          padding: const EdgeInsets.all(AppSpace.md),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Container(
                    padding: const EdgeInsets.all(AppSpace.md),
                    decoration: BoxDecoration(
                      color: Theme.of(
                        context,
                      ).colorScheme.primary.withValues(alpha: .08),
                      borderRadius: BorderRadius.circular(14),
                    ),
                    child: Icon(icon, size: 28),
                  ),
                  const SizedBox(width: AppSpace.md),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          '${file['filename']}',
                          style: const TextStyle(
                            fontSize: AppType.body,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                        const SizedBox(height: AppSpace.micro),
                        Text(attachmentSources[file['source']] ?? 'Adjunto'),
                        Text(
                          '${attachmentSize(file['bytes'])} · Subido ${attachmentDate(file['created_at'])}',
                        ),
                      ],
                    ),
                  ),
                ],
              ),
              if ('${contextData['title'] ?? ''}'.isNotEmpty)
                Padding(
                  padding: const EdgeInsets.only(top: AppSpace.sm),
                  child: Text(
                    '${contextData['title']}',
                    style: const TextStyle(fontSize: AppType.body),
                  ),
                ),
              if ('${contextData['related'] ?? ''}'.isNotEmpty)
                Text('${contextData['related']}'),
              if (contextData['date'] != null)
                Text('Registro: ${attachmentDate(contextData['date'])}'),
              const SizedBox(height: AppSpace.sm),
              Wrap(
                spacing: AppSpace.sm,
                runSpacing: AppSpace.sm,
                crossAxisAlignment: WrapCrossAlignment.center,
                children: [
                  OutlinedButton.icon(
                    onPressed: acting ? null : () => preview(file),
                    icon: const Icon(Icons.visibility_outlined),
                    label: const Text('Previsualizar'),
                  ),
                  if (file['can_remove'] == true)
                    TextButton.icon(
                      onPressed: acting || busy ? null : () => remove(file),
                      icon: const Icon(Icons.delete_outline),
                      label: const Text('Eliminar'),
                      style: TextButton.styleFrom(
                        foregroundColor: Theme.of(context).colorScheme.error,
                      ),
                    )
                  else
                    const Chip(
                      avatar: Icon(Icons.lock_outline, size: 16),
                      label: Text('Solo lectura'),
                    ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) => GuideScope(
    topic: 'attachments',
    ready: !busy && error == null,
    excludedTargets: {if (rows.isEmpty) 'files'},
    child: Scaffold(
      appBar: responsiveAppBar(
        context,
        title: const GuideAnchor(id: 'title', child: Text('Adjuntos')),
        actions: [
          const AppHelpButton(topic: 'attachments'),
          IconButton(
            onPressed: busy || acting ? null : load,
            tooltip: 'Actualizar',
            icon: const Icon(Icons.refresh),
          ),
        ],
      ),
      body: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 1100),
          child: ListView.builder(
            padding: const EdgeInsets.all(AppSpace.md),
            itemCount: rows.length + 2,
            itemBuilder: (context, index) {
              if (index == 0)
                return Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    LayoutBuilder(
                      builder: (context, box) => box.maxWidth >= 700
                          ? Row(
                              children: [
                                Expanded(
                                  child: stat(
                                    'Archivos accesibles',
                                    '${overview['count'] ?? '—'}',
                                    Icons.folder_open,
                                  ),
                                ),
                                Expanded(
                                  child: stat(
                                    'Espacio ocupado',
                                    overview.isEmpty
                                        ? '—'
                                        : attachmentSize(overview['bytes']),
                                    Icons.storage,
                                  ),
                                ),
                                Expanded(
                                  child: stat(
                                    'En este filtro',
                                    '${filtered['count'] ?? '—'}',
                                    Icons.filter_alt_outlined,
                                  ),
                                ),
                              ],
                            )
                          : Column(
                              children: [
                                stat(
                                  'Archivos accesibles',
                                  '${overview['count'] ?? '—'}',
                                  Icons.folder_open,
                                ),
                                stat(
                                  'Espacio ocupado',
                                  overview.isEmpty
                                      ? '—'
                                      : attachmentSize(overview['bytes']),
                                  Icons.storage,
                                ),
                              ],
                            ),
                    ),
                    const Padding(
                      padding: EdgeInsets.symmetric(vertical: AppSpace.sm),
                      child: Text(
                        'Comprobantes y documentos de tus módulos y cuentas compartidas accesibles. El espacio mostrado no equivale al consumo total del proyecto en Supabase.',
                      ),
                    ),
                    if ((num.tryParse('${overview['unknown_size']}') ?? 0) > 0)
                      Text(
                        '${overview['unknown_size']} archivos sin tamaño disponible; el espacio mostrado es parcial.',
                      ),
                    Card(
                      child: Padding(
                        padding: const EdgeInsets.all(AppSpace.md),
                        child: Column(
                          children: [
                            GuideAnchor(
                              id: 'filters',
                              child: TextField(
                                controller: searchController,
                                maxLength: 100,
                                decoration: const InputDecoration(
                                  labelText: 'Buscar adjuntos',
                                  hintText: 'Nombre, concepto o cuenta',
                                  prefixIcon: Icon(Icons.search),
                                  counterText: '',
                                ),
                                onChanged: (_) {
                                  debounce?.cancel();
                                  debounce = Timer(
                                    const Duration(milliseconds: 350),
                                    () => load(),
                                  );
                                },
                              ),
                            ),
                            const SizedBox(height: AppSpace.md),
                            LayoutBuilder(
                              builder: (context, box) => Wrap(
                                spacing: AppSpace.md,
                                runSpacing: AppSpace.md,
                                children: [
                                  SizedBox(
                                    width: box.maxWidth >= 700
                                        ? (box.maxWidth - 24) / 3
                                        : box.maxWidth,
                                    child: DropdownButtonFormField<String>(
                                      initialValue: source,
                                      isExpanded: true,
                                      decoration: const InputDecoration(
                                        labelText: 'Módulo',
                                      ),
                                      items: [
                                        const DropdownMenuItem(
                                          value: 'all',
                                          child: Text('Todos los módulos'),
                                        ),
                                        for (final s
                                            in attachmentSources.entries)
                                          DropdownMenuItem(
                                            value: s.key,
                                            child: Text(s.value),
                                          ),
                                      ],
                                      onChanged: acting
                                          ? null
                                          : (v) {
                                              if (v != null) {
                                                source = v;
                                                load();
                                              }
                                            },
                                    ),
                                  ),
                                  SizedBox(
                                    width: box.maxWidth >= 700
                                        ? (box.maxWidth - 24) / 3
                                        : box.maxWidth,
                                    child: DropdownButtonFormField<String>(
                                      initialValue: type,
                                      isExpanded: true,
                                      decoration: const InputDecoration(
                                        labelText: 'Tipo de archivo',
                                      ),
                                      items: const [
                                        DropdownMenuItem(
                                          value: 'all',
                                          child: Text('Todos los tipos'),
                                        ),
                                        DropdownMenuItem(
                                          value: 'image',
                                          child: Text('Imágenes'),
                                        ),
                                        DropdownMenuItem(
                                          value: 'pdf',
                                          child: Text('PDF'),
                                        ),
                                        DropdownMenuItem(
                                          value: 'document',
                                          child: Text('Documentos'),
                                        ),
                                        DropdownMenuItem(
                                          value: 'other',
                                          child: Text('Otros'),
                                        ),
                                      ],
                                      onChanged: acting
                                          ? null
                                          : (v) {
                                              if (v != null) {
                                                type = v;
                                                load();
                                              }
                                            },
                                    ),
                                  ),
                                  SizedBox(
                                    width: box.maxWidth >= 700
                                        ? (box.maxWidth - 24) / 3
                                        : box.maxWidth,
                                    child: DropdownButtonFormField<String>(
                                      initialValue: sort,
                                      isExpanded: true,
                                      decoration: const InputDecoration(
                                        labelText: 'Orden',
                                      ),
                                      items: const [
                                        DropdownMenuItem(
                                          value: 'newest',
                                          child: Text('Más recientes primero'),
                                        ),
                                        DropdownMenuItem(
                                          value: 'oldest',
                                          child: Text('Más antiguos primero'),
                                        ),
                                        DropdownMenuItem(
                                          value: 'largest',
                                          child: Text('Mayor tamaño primero'),
                                        ),
                                        DropdownMenuItem(
                                          value: 'smallest',
                                          child: Text('Menor tamaño primero'),
                                        ),
                                      ],
                                      onChanged: acting
                                          ? null
                                          : (v) {
                                              if (v != null) {
                                                sort = v;
                                                load();
                                              }
                                            },
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                    const SizedBox(height: AppSpace.md),
                    if (!busy && error == null)
                      Text(
                        '${filtered['count'] ?? 0} archivos · ${attachmentSize(filtered['bytes'] ?? 0)}${(num.tryParse('${filtered['unknown_size']}') ?? 0) > 0 ? ' · tamaño parcial' : ''}',
                        style: const TextStyle(
                          fontSize: AppType.body,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    if (busy) const LinearProgressIndicator(),
                    if (acting)
                      const Padding(
                        padding: EdgeInsets.all(AppSpace.sm),
                        child: Text('Procesando archivo…'),
                      ),
                    if (error != null) ...[
                      Text(error!),
                      TextButton(
                        onPressed: load,
                        child: const Text('Reintentar'),
                      ),
                    ],
                    if (!busy && error == null && rows.isEmpty)
                      const Padding(
                        padding: EdgeInsets.all(AppSpace.xl),
                        child: Column(
                          children: [
                            Icon(Icons.folder_open, size: 48),
                            SizedBox(height: AppSpace.md),
                            Text(
                              'No hay adjuntos para estos filtros. Se mostrarán aquí cuando los agregues desde tus registros.',
                              textAlign: TextAlign.center,
                            ),
                          ],
                        ),
                      ),
                    const SizedBox(height: AppSpace.md),
                  ],
                );
              if (index == rows.length + 1)
                return more
                    ? Padding(
                        padding: const EdgeInsets.only(
                          top: AppSpace.sm,
                          bottom: AppSpace.lg,
                        ),
                        child: OutlinedButton(
                          onPressed: busy || acting
                              ? null
                              : () => load(append: true),
                          child: const Text('Cargar 25 más'),
                        ),
                      )
                    : const SizedBox(height: AppSpace.lg);
              return index == 1
                  ? GuideAnchor(id: 'files', child: fileCard(rows[index - 1]))
                  : fileCard(rows[index - 1]);
            },
          ),
        ),
      ),
    ),
  );
}
