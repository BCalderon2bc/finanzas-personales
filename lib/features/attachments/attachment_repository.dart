import 'dart:typed_data';
import '../../core/supabase_client.dart';
import '../../data/productivity_repository.dart' show checkProductivityUser;
import 'attachment_logic.dart';

typedef AttachmentRow = Map<String, dynamic>;
List<AttachmentRow> attachmentRows(dynamic raw) => [
  for (final r in raw as List? ?? const []) Map<String, dynamic>.from(r as Map),
];
Future<AttachmentRow> loadAttachments(
  String owner, {
  String search = '',
  String source = 'all',
  String type = 'all',
  String sort = 'newest',
  AttachmentRow? cursor,
}) async {
  checkProductivityUser(owner);
  final raw = await supabase.rpc(
    'app_attachments_v1',
    params: {
      'p_search': search.trim(),
      'p_source': source,
      'p_type': type,
      'p_sort': sort,
      'p_cursor': cursor,
    },
  );
  checkProductivityUser(owner);
  return Map<String, dynamic>.from(raw as Map);
}

void checkAttachment(AttachmentRow file, String owner) {
  checkProductivityUser(owner);
  if (!validAttachmentPath('${file['bucket']}', '${file['path']}'))
    throw StateError('Archivo no disponible.');
}

Future<Uint8List> downloadAttachment(AttachmentRow file, String owner) async {
  checkAttachment(file, owner);
  final data = await supabase.storage
      .from('${file['bucket']}')
      .download('${file['path']}');
  checkProductivityUser(owner);
  return data;
}

Future<void> deleteAttachment(AttachmentRow file, String owner) async {
  checkAttachment(file, owner);
  if (file['can_remove'] != true) throw StateError('Solo lectura.');
  final removed = await supabase.storage.from('${file['bucket']}').remove([
    '${file['path']}',
  ]);
  checkProductivityUser(owner);
  if (!removed.any((r) => r.id == file['id'] || r.name == file['path']))
    throw StateError(
      'No se confirmó la eliminación. El permiso o el archivo pudo cambiar.',
    );
}
