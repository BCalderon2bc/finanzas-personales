import '../../core/design_tokens.dart';
import 'backup_logic.dart';
import 'dart:convert';
import 'dart:typed_data';
import 'package:flutter/material.dart';
import 'package:archive/archive.dart';
import 'package:file_selector/file_selector.dart';
import 'package:file_saver/file_saver.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import '../../core/supabase_client.dart';
import '../help/app_help.dart';
import 'tools_repository.dart';

class FinanceBackupPage extends StatefulWidget {
  const FinanceBackupPage({super.key});
  @override
  State<FinanceBackupPage> createState() => _FinanceBackupPageState();
}

class _FinanceBackupPageState extends State<FinanceBackupPage> {
  bool busy = false, confirmed = false;
  String? notice;
  ToolRow? backup, preview;
  Archive? archive;
  Future<void> export() async {
    setState(() => busy = true);
    try {
      final uid = supabase.auth.currentUser!.id;
      final data = Map<String, dynamic>.from(
        await toolRpc('app_backup_export_v1') as Map,
      );
      data['files'] = [
        for (final f in data['files'] as List)
          if (backupOwnFile(data, f as Map)) f,
      ];
      final a = Archive();
      var total = 0;
      for (final f in data['files'] as List) {
        if (supabase.auth.currentUser?.id != uid)
          throw StateError('La sesión cambió.');
        final bytes = await supabase.storage
            .from('${f['bucket']}')
            .download('${f['path']}');
        total += bytes.length;
        if (total > 100 * 1024 * 1024)
          throw StateError(
            'Los comprobantes superan 100 MB. Necesitas una copia administrativa de Storage; no se generó un respaldo parcial.',
          );
        a.addFile(
          ArchiveFile('files/${f['bucket']}/${f['path']}', bytes.length, bytes),
        );
        if (mounted)
          setState(() => notice = 'Preparando comprobantes: ${a.length}');
      }
      final manifest = utf8.encode(jsonEncode(data));
      a.addFile(ArchiveFile('manifest.json', manifest.length, manifest));
      final bytes = Uint8List.fromList(ZipEncoder().encode(a)!);
      final path = await FileSaver.instance.saveFile(
        name: 'mi_billete_respaldo_${toolDay(DateTime.now())}',
        bytes: bytes,
        fileExtension: 'zip',
        mimeType: MimeType.zip,
      );
      if (path.isEmpty || path.startsWith('Something went wrong'))
        throw StateError('No se pudo descargar.');
      if (mounted)
        setState(
          () => notice =
              'Respaldo preparado con ${data['files'].length} comprobantes. Consérvalo en un lugar privado.',
        );
    } catch (e) {
      if (mounted) setState(() => notice = 'No se completó el respaldo: $e');
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  Future<void> pick() async {
    setState(() => busy = true);
    try {
      final file = await openFile(
        acceptedTypeGroups: [
          const XTypeGroup(label: 'Respaldo Mi Billete', extensions: ['zip']),
        ],
      );
      if (file == null) return;
      if (await file.length() > 120 * 1024 * 1024)
        throw StateError('Archivo demasiado grande.');
      final bytes = await file.readAsBytes();
      validateZipSize(bytes);
      final a = ZipDecoder().decodeBytes(bytes, verify: true);
      if (a.length > 10000 ||
          a.files.fold<int>(0, (s, f) => s + f.size) > 125 * 1024 * 1024)
        throw StateError('Contenido demasiado grande.');
      final m = a.findFile('manifest.json');
      if (m == null || m.size > 23 * 1024 * 1024)
        throw StateError('Falta el manifiesto o excede el tamaño permitido.');
      final d = Map<String, dynamic>.from(
        jsonDecode(utf8.decode(m.content as List<int>)) as Map,
      );
      if (d['files'] is! List) throw StateError('Manifiesto inválido.');
      final names = <String>{};
      for (final f in d['files'] as List) {
        if (!backupOwnFile(d, f as Map))
          throw StateError('Hay una ruta ajena a las entidades del respaldo.');
        final path = 'files/${f['bucket']}/${f['path']}';
        if (!names.add(path) || a.findFile(path) == null)
          throw StateError('Falta un comprobante o está repetido.');
      }
      final p = Map<String, dynamic>.from(
        await toolRpc('app_backup_restore_v1', {
              'p_backup': d,
              'p_confirm': false,
            })
            as Map,
      );
      if (mounted)
        setState(() {
          archive = a;
          backup = d;
          preview = p;
          confirmed = false;
          notice = null;
        });
    } catch (e) {
      if (mounted)
        setState(() {
          backup = null;
          archive = null;
          preview = null;
          notice = 'No se puede restaurar: $e';
        });
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  Future<void> restore() async {
    setState(() => busy = true);
    try {
      final uid = supabase.auth.currentUser!.id;
      final result = await toolRpc('app_backup_restore_v1', {
        'p_backup': backup,
        'p_confirm': true,
      });
      await toolRpc('app_backup_authorize_files_v1', {
        'p_files': backup!['files'],
      });
      var n = 0;
      for (final f in backup!['files'] as List) {
        if (supabase.auth.currentUser?.id != uid)
          throw StateError('La sesión cambió.');
        final bucket = supabase.storage.from('${f['bucket']}'),
            path = '${f['path']}';
        final bytes = Uint8List.fromList(
          archive!.findFile('files/${f['bucket']}/$path')!.content as List<int>,
        );
        Uint8List? existing;
        try {
          existing = await bucket.download(path);
        } on StorageException catch (e) {
          if (!['404', '400'].contains(e.statusCode) ||
              !e.message.toLowerCase().contains('not found'))
            rethrow;
        }
        if (existing != null) {
          if (base64Encode(existing) != base64Encode(bytes))
            throw StateError(
              'Hay un comprobante diferente en $path. No se sobrescribió.',
            );
        } else {
          await bucket.uploadBinary(
            path,
            bytes,
            fileOptions: FileOptions(
              contentType: f['mime'] as String?,
              upsert: false,
            ),
          );
        }
        n++;
        if (mounted)
          setState(
            () => notice =
                'Datos restaurados. Comprobantes: $n/${backup!['files'].length}',
          );
      }
      if (mounted)
        setState(
          () => notice =
              'Restauración completa: ${result['inserted']} registros recuperados, ${result['unchanged']} ya existentes y $n comprobantes. Actualiza Inicio.',
        );
    } catch (e) {
      if (mounted)
        setState(
          () => notice =
              'Restauración interrumpida: $e\nLos datos financieros se restauran de forma atómica. Si falló un comprobante después, puedes seleccionar el mismo respaldo y reintentar; no se duplican datos.',
        );
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  @override
  Widget build(BuildContext context) => GuideScope(
    topic: 'tools_backup',
    ready: !busy,
    child: Scaffold(
      appBar: AppBar(
        title: const Text('Respaldar y restaurar'),
        actions: const [AppHelpButton(topic: 'tools_backup')],
      ),
      body: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 850),
          child: ListView(
            padding: const EdgeInsets.all(AppSpace.md),
            children: [
              const GuideAnchor(
                id: 'intro',
                child: Text(
                  'Incluye datos financieros y comprobantes propios. Solo se restaura en el mismo usuario; no incluye contraseña, sesiones, permisos compartidos ni configuración de envío push. No incluye pendientes locales: sincronízalos primero. Máximo 20 MB de datos y 100 MB de comprobantes. Los adjuntos se descargan después de la copia de datos; evita modificarlos durante el respaldo.',
                ),
              ),
              if (busy) const LinearProgressIndicator(),
              if (notice != null)
                Padding(
                  padding: const EdgeInsets.all(AppSpace.md),
                  child: SelectableText(notice!),
                ),
              GuideAnchor(
                id: 'controls',
                child: Wrap(
                  spacing: AppSpace.md,
                  runSpacing: AppSpace.sm,
                  children: [
                    FilledButton.icon(
                      onPressed: busy ? null : export,
                      icon: const Icon(Icons.download),
                      label: const Text('Descargar respaldo completo'),
                    ),
                    OutlinedButton.icon(
                      onPressed: busy ? null : pick,
                      icon: const Icon(Icons.upload_file),
                      label: const Text('Revisar respaldo para restaurar'),
                    ),
                  ],
                ),
              ),
              GuideAnchor(
                id: 'results',
                child: Column(
                  children: [
                    if (preview != null) ...[
                      ListTile(
                        title: Text('Respaldo de ${backup!['created_at']}'),
                        subtitle: Text(
                          '${preview!['to_insert']} registros por recuperar · ${preview!['unchanged']} idénticos',
                        ),
                      ),
                      for (final t in preview!['tables'] as List)
                        ListTile(
                          dense: false,
                          title: Text(backupTableName('${t['table']}')),
                          trailing: Text('${t['count']}'),
                        ),
                      CheckboxListTile(
                        value: confirmed,
                        onChanged: busy
                            ? null
                            : (v) => setState(() => confirmed = v == true),
                        title: const Text(
                          'Revisé el respaldo. Entiendo que solo se añadirán registros faltantes y que los conflictos detienen la restauración.',
                        ),
                      ),
                      FilledButton(
                        onPressed: busy || !confirmed ? null : restore,
                        child: const Text('Restaurar datos y comprobantes'),
                      ),
                    ],
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    ),
  );
}
