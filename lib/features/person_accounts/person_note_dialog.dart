import '../../core/design_tokens.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart' show MaxLengthEnforcement;

import 'person_receipts_dialog.dart';

class PersonNoteDraft {
  const PersonNoteDraft({required this.values, this.attachment});
  final Map<String, dynamic> values;
  final PendingReceipt? attachment;
}

class PersonNoteDialog extends StatefulWidget {
  const PersonNoteDialog({
    super.key,
    this.note,
    this.accountId,
    this.canEdit = true,
  });
  final Map<String, dynamic>? note;
  final String? accountId;
  final bool canEdit;

  @override
  State<PersonNoteDialog> createState() => _PersonNoteDialogState();
}

class _PersonNoteDialogState extends State<PersonNoteDialog> {
  final _key = GlobalKey<FormState>();
  late final TextEditingController _title;
  late final TextEditingController _body;
  late bool _isPinned;
  PendingReceipt? _attachment;
  bool _picking = false;
  String? _fileError;

  @override
  void initState() {
    super.initState();
    _title = TextEditingController(
      text: widget.note?['title']?.toString() ?? '',
    );
    _body = TextEditingController(text: widget.note?['body']?.toString() ?? '');
    _isPinned = widget.note?['is_pinned'] == true;
  }

  @override
  void dispose() {
    _title.dispose();
    _body.dispose();
    super.dispose();
  }

  Future<void> _pickFile() async {
    setState(() {
      _picking = true;
      _fileError = null;
    });
    try {
      final file = await PendingReceipt.pick();
      if (mounted && file != null) _attachment = file;
    } catch (e) {
      if (mounted) {
        _fileError = e is FormatException
            ? e.message
            : 'No se pudo leer el archivo.';
      }
    } finally {
      _picking = false;
      if (mounted) setState(() {});
    }
  }

  Future<void> _openExistingAttachments() async {
    final accountId = widget.accountId;
    final noteId = widget.note?['id']?.toString();
    if (accountId == null || noteId == null) return;
    await showDialog<void>(
      context: context,
      builder: (_) => PersonReceiptsDialog(
        accountId: accountId,
        entryId: 'note_$noteId',
        canAdd: widget.canEdit,
        canRemove: widget.canEdit,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final size = MediaQuery.sizeOf(context);
    final dialogWidth = size.width < 700 ? size.width * 0.94 : 640.0;
    final bodyHeight = size.height < 650 ? 220.0 : 320.0;
    final isNew = widget.note == null;

    return AlertDialog(
      insetPadding: const EdgeInsets.symmetric(
        horizontal: AppSpace.md,
        vertical: AppSpace.lg,
      ),
      contentPadding: const EdgeInsets.fromLTRB(
        AppSpace.lg,
        AppSpace.md,
        AppSpace.lg,
        AppSpace.md,
      ),
      title: Text(isNew ? 'Nueva nota' : 'Editar nota'),
      content: SizedBox(
        width: dialogWidth,
        child: SingleChildScrollView(
          child: Form(
            key: _key,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                TextFormField(
                  controller: _title,
                  autofocus: true,
                  maxLengthEnforcement: MaxLengthEnforcement.none,
                  textCapitalization: TextCapitalization.sentences,
                  decoration: const InputDecoration(
                    labelText: 'Título (opcional)',
                  ),
                ),
                const SizedBox(height: AppSpace.md),
                SizedBox(
                  height: bodyHeight,
                  child: TextFormField(
                    controller: _body,
                    expands: true,
                    maxLines: null,
                    minLines: null,
                    maxLengthEnforcement: MaxLengthEnforcement.none,
                    textCapitalization: TextCapitalization.sentences,
                    textAlignVertical: TextAlignVertical.top,
                    decoration: const InputDecoration(
                      labelText: 'Contenido de la nota',
                      alignLabelWithHint: true,
                    ),
                    validator: (v) => (v ?? '').trim().isEmpty
                        ? 'Escribe el contenido de la nota'
                        : null,
                  ),
                ),
                const SizedBox(height: AppSpace.sm),
                if (isNew) ...[
                  Align(
                    alignment: Alignment.centerLeft,
                    child: TextButton.icon(
                      onPressed: _picking ? null : _pickFile,
                      icon: const Icon(Icons.attach_file),
                      label: Text(
                        _picking
                            ? 'Leyendo…'
                            : _attachment == null
                            ? 'Adjuntar archivo'
                            : 'Cambiar archivo',
                      ),
                    ),
                  ),
                  if (_attachment case final file?)
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: AppSpace.md,
                        vertical: AppSpace.micro,
                      ),
                      decoration: BoxDecoration(
                        color: Theme.of(
                          context,
                        ).colorScheme.surfaceContainerLow,
                        borderRadius: BorderRadius.circular(10),
                      ),
                      child: Row(
                        children: [
                          const Icon(
                            Icons.insert_drive_file_outlined,
                            size: 18,
                          ),
                          const SizedBox(width: AppSpace.sm),
                          Expanded(
                            child: Text(
                              file.label,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                            ),
                          ),
                          IconButton(
                            tooltip: 'Vista previa',
                            onPressed: _picking
                                ? null
                                : () => file.preview(context),
                            icon: const Icon(Icons.visibility_outlined),
                          ),
                          IconButton(
                            tooltip: 'Quitar archivo',
                            onPressed: _picking
                                ? null
                                : () => setState(() {
                                    _attachment = null;
                                    _fileError = null;
                                  }),
                            icon: const Icon(Icons.close),
                          ),
                        ],
                      ),
                    ),
                  if (_fileError case final msg?)
                    Padding(
                      padding: const EdgeInsets.only(top: AppSpace.micro),
                      child: Text(
                        msg,
                        style: TextStyle(
                          color: Theme.of(context).colorScheme.error,
                        ),
                      ),
                    ),
                ] else if (widget.accountId != null)
                  Align(
                    alignment: Alignment.centerLeft,
                    child: TextButton.icon(
                      onPressed: _openExistingAttachments,
                      icon: const Icon(Icons.attach_file),
                      label: const Text('Ver / adjuntar archivos de esta nota'),
                    ),
                  ),
                const SizedBox(height: AppSpace.sm),
                SwitchListTile(
                  contentPadding: EdgeInsets.zero,
                  title: const Text('Fijar nota arriba'),
                  value: _isPinned,
                  onChanged: (v) => setState(() => _isPinned = v),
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
          onPressed: _picking
              ? null
              : () {
                  if (_key.currentState!.validate()) {
                    Navigator.pop(
                      context,
                      PersonNoteDraft(
                        values: <String, dynamic>{
                          'title': _title.text.trim(),
                          'body': _body.text.trim(),
                          'is_pinned': _isPinned,
                        },
                        attachment: _attachment,
                      ),
                    );
                  }
                },
          child: const Text('Guardar'),
        ),
      ],
    );
  }
}
