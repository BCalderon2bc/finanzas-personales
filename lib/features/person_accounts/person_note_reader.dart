import '../../core/design_tokens.dart';
import 'dart:math' as math;
import 'package:flutter/material.dart';

/// Tarjeta de lectura; las acciones siguen usando los permisos de la pantalla.
class PersonNoteCard extends StatelessWidget {
  const PersonNoteCard({
    super.key,
    required this.note,
    required this.author,
    required this.date,
    required this.onRead,
    required this.onFiles,
    this.onEdit,
    this.onDelete,
    this.attachmentCount = 0,
  });
  final Map<String, dynamic> note;
  final String author, date;
  final VoidCallback? onRead, onFiles, onEdit, onDelete;
  final int attachmentCount;
  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final title = '${note['title'] ?? ''}'.trim();
    final body = '${note['body'] ?? ''}';
    return Padding(
      padding: const EdgeInsets.only(top: AppSpace.md),
      child: Material(
        color: colors.surface,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(16),
          side: BorderSide(color: colors.outlineVariant),
        ),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: onRead,
          child: Padding(
            padding: const EdgeInsets.all(AppSpace.md),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    if (note['is_pinned'] == true)
                      Padding(
                        padding: const EdgeInsets.only(
                          right: AppSpace.sm,
                          top: AppSpace.micro,
                        ),
                        child: Icon(
                          Icons.push_pin_rounded,
                          size: 17,
                          color: colors.primary,
                        ),
                      ),
                    Expanded(
                      child: Text(
                        title.isEmpty ? 'Nota sin título' : title,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontSize: AppType.body,
                          height: 1.35,
                          fontWeight: FontWeight.w700,
                          color: colors.onSurface,
                        ),
                      ),
                    ),
                    if (onEdit != null || onDelete != null)
                      PopupMenuButton<String>(
                        tooltip: 'Opciones de la nota',
                        onSelected: (value) {
                          if (value == 'edit') onEdit?.call();
                          if (value == 'files') onFiles?.call();
                          if (value == 'delete') onDelete?.call();
                        },
                        itemBuilder: (_) => [
                          if (onEdit != null)
                            const PopupMenuItem(
                              value: 'edit',
                              child: Text('Editar'),
                            ),
                          if (onFiles != null)
                            const PopupMenuItem(
                              value: 'files',
                              child: Text('Archivos adjuntos'),
                            ),
                          if (onDelete != null)
                            const PopupMenuItem(
                              value: 'delete',
                              child: Text('Eliminar'),
                            ),
                        ],
                      ),
                  ],
                ),
                const SizedBox(height: AppSpace.sm),
                Text(
                  body.isEmpty ? 'Sin contenido.' : body,
                  maxLines: 6,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: AppType.body,
                    height: 1.55,
                    color: colors.onSurface,
                  ),
                ),
                const SizedBox(height: AppSpace.md),
                Text(
                  'Por $author · $date',
                  style: TextStyle(
                    fontSize: AppType.caption,
                    height: 1.4,
                    color: colors.onSurfaceVariant,
                  ),
                ),
                const SizedBox(height: AppSpace.sm),
                Wrap(
                  spacing: AppSpace.sm,
                  runSpacing: AppSpace.micro,
                  children: [
                    TextButton.icon(
                      onPressed: onRead,
                      icon: const Icon(Icons.open_in_full_rounded, size: 16),
                      label: const Text('Leer nota completa'),
                    ),
                    TextButton.icon(
                      onPressed: onFiles,
                      icon: const Icon(Icons.attach_file, size: 17),
                      label: Text(
                        attachmentCount > 0
                            ? 'Adjuntos ($attachmentCount)'
                            : 'Adjuntos',
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// Lectura local de la nota ya cargada: no escribe ni vuelve a consultar datos.
class PersonNoteReader extends StatefulWidget {
  const PersonNoteReader({
    super.key,
    required this.note,
    required this.author,
    required this.date,
    this.canEdit = false,
    this.canOpenFiles = true,
    this.attachmentCount = 0,
  });
  final Map<String, dynamic> note;
  final String author, date;
  final bool canEdit, canOpenFiles;
  final int attachmentCount;
  @override
  State<PersonNoteReader> createState() => _PersonNoteReaderState();
}

class _PersonNoteReaderState extends State<PersonNoteReader> {
  final scroll = ScrollController();
  double fontSize = 18;
  @override
  void dispose() {
    scroll.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final size = MediaQuery.sizeOf(context),
        colors = Theme.of(context).colorScheme;
    final compact = size.width < 620 || size.height < 480;
    final title = '${widget.note['title'] ?? ''}'.trim();
    final body = '${widget.note['body'] ?? ''}';
    final content = Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(
            AppSpace.md,
            AppSpace.sm,
            AppSpace.sm,
            AppSpace.sm,
          ),
          child: Row(
            children: [
              Icon(Icons.description_outlined, color: colors.primary),
              const SizedBox(width: AppSpace.sm),
              const Expanded(
                child: Text(
                  'Vista previa de nota',
                  style: TextStyle(fontWeight: FontWeight.w600),
                ),
              ),
              IconButton(
                tooltip: 'Cerrar vista previa',
                onPressed: () => Navigator.pop(context),
                icon: const Icon(Icons.close),
              ),
            ],
          ),
        ),
        const Divider(height: 1),
        Expanded(
          child: Scrollbar(
            controller: scroll,
            thumbVisibility: true,
            child: SingleChildScrollView(
              controller: scroll,
              padding: EdgeInsets.all(compact ? AppSpace.lg : AppSpace.xl),
              child: SelectionArea(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    if (widget.note['is_pinned'] == true)
                      Padding(
                        padding: const EdgeInsets.only(bottom: AppSpace.md),
                        child: Wrap(
                          spacing: AppSpace.sm,
                          children: [
                            Icon(
                              Icons.push_pin,
                              size: 16,
                              color: colors.primary,
                            ),
                            Text(
                              'Nota fijada',
                              style: TextStyle(color: colors.primary),
                            ),
                          ],
                        ),
                      ),
                    Text(
                      title.isEmpty ? 'Nota sin título' : title,
                      style: TextStyle(
                        fontSize: AppType.title,
                        fontWeight: FontWeight.w700,
                        height: 1.3,
                        color: colors.onSurface,
                      ),
                    ),
                    const SizedBox(height: AppSpace.md),
                    Text(
                      'Por ${widget.author} · ${widget.date}',
                      style: TextStyle(
                        fontSize: AppType.caption,
                        height: 1.5,
                        color: colors.onSurfaceVariant,
                      ),
                    ),
                    const SizedBox(height: AppSpace.md),
                    Wrap(
                      spacing: AppSpace.sm,
                      runSpacing: AppSpace.micro,
                      crossAxisAlignment: WrapCrossAlignment.center,
                      children: [
                        const Text('Tamaño de lectura'),
                        IconButton(
                          tooltip: 'Reducir texto',
                          onPressed: fontSize <= 16
                              ? null
                              : () => setState(() => fontSize -= 2),
                          icon: const Icon(Icons.text_decrease),
                        ),
                        IconButton(
                          tooltip: 'Ampliar texto',
                          onPressed: fontSize >= 26
                              ? null
                              : () => setState(() => fontSize += 2),
                          icon: const Icon(Icons.text_increase),
                        ),
                      ],
                    ),
                    const Divider(height: 28),
                    Text(
                      body.isEmpty ? 'Sin contenido.' : body,
                      style: TextStyle(
                        fontSize: fontSize,
                        height: 1.65,
                        color: colors.onSurface,
                      ),
                    ),
                    if (widget.canOpenFiles)
                      Padding(
                        padding: const EdgeInsets.only(top: AppSpace.lg),
                        child: Align(
                          alignment: Alignment.centerLeft,
                          child: OutlinedButton.icon(
                            onPressed: () => Navigator.pop(context, 'files'),
                            icon: const Icon(Icons.attach_file),
                            label: Text(
                              widget.attachmentCount > 0
                                  ? 'Ver adjuntos (${widget.attachmentCount})'
                                  : 'Ver adjuntos',
                            ),
                          ),
                        ),
                      ),
                  ],
                ),
              ),
            ),
          ),
        ),
        const Divider(height: 1),
        SafeArea(
          top: false,
          child: Padding(
            padding: const EdgeInsets.all(AppSpace.md),
            child: Wrap(
              alignment: WrapAlignment.end,
              spacing: AppSpace.sm,
              runSpacing: AppSpace.sm,
              children: [
                TextButton(
                  onPressed: () => Navigator.pop(context),
                  child: const Text('Cerrar'),
                ),
                if (widget.canEdit)
                  FilledButton.icon(
                    onPressed: () => Navigator.pop(context, 'edit'),
                    icon: const Icon(Icons.edit_outlined),
                    label: const Text('Editar nota'),
                  ),
              ],
            ),
          ),
        ),
      ],
    );
    if (compact) return Dialog.fullscreen(child: SafeArea(child: content));
    return Dialog(
      insetPadding: const EdgeInsets.all(AppSpace.lg),
      clipBehavior: Clip.antiAlias,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
      child: SizedBox(
        width: math.min(840, size.width - 48),
        height: math.min(800, size.height - 48),
        child: content,
      ),
    );
  }
}
