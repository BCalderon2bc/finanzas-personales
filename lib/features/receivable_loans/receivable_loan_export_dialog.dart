import 'dart:typed_data';
import 'package:flutter/material.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:file_saver/file_saver.dart';
import '../../core/appearance.dart';
import '../../core/supabase_client.dart';
import '../../data/receivable_loan_repository.dart';
import '../../data/receivable_loan_export.dart';
import '../../data/export_report_writer.dart';
import '../../services/report_share.dart';
import '../person_accounts/person_receipts_dialog.dart' show showFilePreview;

class ReceivableLoanExportDialog extends StatefulWidget {
  const ReceivableLoanExportDialog({super.key, required this.loanId});
  final String loanId;
  @override
  State<ReceivableLoanExportDialog> createState() =>
      _ReceivableLoanExportDialogState();
}

class _ReceivableLoanExportDialogState
    extends State<ReceivableLoanExportDialog> {
  Uint8List? pdf;
  String? owner, error;
  String name = 'Estado_cuenta';
  bool busy = true;
  @override
  void initState() {
    super.initState();
    prepare();
  }

  bool sessionOk() => owner != null && supabase.auth.currentUser?.id == owner;
  void message(String text) {
    if (mounted)
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(text)));
  }

  Future<void> prepare() async {
    setState(() {
      busy = true;
      error = null;
      pdf = null;
    });
    try {
      owner = supabase.auth.currentUser?.id;
      if (owner == null) throw StateError('Inicia sesión nuevamente.');
      final data = await loadReceivableLoanData(owner!);
      if (!sessionOk()) throw StateError('La sesión cambió.');
      final loan = data.loans
          .where((l) => '${l['id']}' == widget.loanId)
          .firstOrNull;
      if (loan == null) throw StateError('El préstamo ya no está disponible.');
      final report = receivableLoanExport(loan, data.payments, DateTime.now());
      final regular = await rootBundle.load(
        AppearanceController.instance.regularAsset,
      );
      final bold = await rootBundle.load(
        AppearanceController.instance.boldAsset,
      );
      final bytes = await reportPdf(
        report,
        regularFont: regular,
        boldFont: bold,
      );
      if (!sessionOk()) throw StateError('La sesión cambió.');
      if (mounted)
        setState(() {
          pdf = bytes;
          final borrower = '${loan['borrower_name']}'.replaceAll(
            RegExp(r'[^a-zA-Z0-9_-]+'),
            '_',
          );
          name = 'Estado_cuenta_${borrower}_${widget.loanId.substring(0, 8)}';
        });
    } catch (e) {
      if (mounted) setState(() => error = '$e');
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  Future<void> action(String kind, BuildContext buttonContext) async {
    final bytes = pdf;
    if (bytes == null || busy) return;
    if (!sessionOk()) {
      setState(() => pdf = null);
      message('La sesión cambió. Abre el reporte nuevamente.');
      return;
    }
    final box = buttonContext.findRenderObject();
    final size = MediaQuery.sizeOf(context);
    final origin = box is RenderBox && box.hasSize && !box.size.isEmpty
        ? box.localToGlobal(Offset.zero) & box.size
        : Rect.fromLTWH(size.width / 2, size.height / 2, 1, 1);
    setState(() => busy = true);
    try {
      if (kind == 'preview') {
        await showFilePreview(
          context,
          label: '$name.pdf',
          sourceName: '$name.pdf',
          load: () async => bytes,
          expanded: true,
        );
      } else if (kind == 'share') {
        final available = await shareReportFile(
          bytes,
          '$name.pdf',
          'application/pdf',
          'Estado de cuenta',
          origin,
        );
        if (!available)
          message(
            'Compartir no está disponible aquí. Descarga el PDF y envíalo como archivo.',
          );
      } else if (kIsWeb || defaultTargetPlatform == TargetPlatform.linux) {
        final path = await FileSaver.instance.saveFile(
          name: name,
          bytes: bytes,
          fileExtension: 'pdf',
          mimeType: MimeType.pdf,
        );
        if (path.isEmpty || path.startsWith('Something went wrong'))
          throw StateError('No se pudo guardar el archivo.');
        message('PDF preparado para descargar.');
      } else {
        final path = await FileSaver.instance.saveAs(
          name: name,
          bytes: bytes,
          fileExtension: 'pdf',
          mimeType: MimeType.pdf,
        );
        if (path != null && path.startsWith('Something went wrong'))
          throw StateError('No se pudo guardar el archivo.');
      }
    } catch (e) {
      message('No se pudo completar la acción: $e');
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  @override
  Widget build(BuildContext context) => AlertDialog(
    title: const Text('Compartir estado de cuenta'),
    content: SizedBox(
      width: 520,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const Text(
            'El PDF incluye el deudor, el capital original, el saldo pendiente y los cobros vigentes de este préstamo.',
          ),
          const SizedBox(height: 16),
          if (busy) const LinearProgressIndicator(),
          if (error != null) ...[
            Text(error!),
            TextButton(
              onPressed: busy ? null : prepare,
              child: const Text('Reintentar'),
            ),
          ],
          if (pdf != null)
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                for (final item in [
                  ('preview', 'Vista previa', Icons.visibility_outlined),
                  ('save', 'Descargar PDF', Icons.picture_as_pdf_outlined),
                  ('share', 'Compartir', Icons.share_outlined),
                ])
                  Builder(
                    builder: (ctx) => OutlinedButton.icon(
                      onPressed: busy ? null : () => action(item.$1, ctx),
                      icon: Icon(item.$3),
                      label: Text(item.$2),
                    ),
                  ),
              ],
            ),
        ],
      ),
    ),
    actions: [
      TextButton(
        onPressed: busy ? null : () => Navigator.pop(context),
        child: const Text('Cerrar'),
      ),
    ],
  );
}
