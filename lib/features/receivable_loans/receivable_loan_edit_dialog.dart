import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../person_accounts/receipt_draft_field.dart';
import '../person_accounts/person_receipts_dialog.dart'
    show MovementReceiptsButton;
import 'receivable_loan_dialogs.dart' show receivableDate;

class ReceivableLoanEditDialog extends StatefulWidget {
  const ReceivableLoanEditDialog({super.key, required this.loan});
  final Map<String, dynamic> loan;
  @override
  State<ReceivableLoanEditDialog> createState() =>
      _ReceivableLoanEditDialogState();
}

class _ReceivableLoanEditDialogState extends State<ReceivableLoanEditDialog> {
  final form = GlobalKey<FormState>();
  final receipt = ReceiptDraft();
  late final TextEditingController borrower, description, reference;
  DateTime? due;
  @override
  void initState() {
    super.initState();
    borrower = TextEditingController(
      text: '${widget.loan['borrower_name'] ?? ''}',
    );
    description = TextEditingController(
      text: '${widget.loan['description'] ?? ''}',
    );
    reference = TextEditingController(
      text: '${widget.loan['reference'] ?? ''}',
    );
    due = DateTime.tryParse('${widget.loan['due_date']}');
  }

  @override
  void dispose() {
    borrower.dispose();
    description.dispose();
    reference.dispose();
    super.dispose();
  }

  void save() {
    if (receipt.picking || !form.currentState!.validate()) return;
    Navigator.pop(context, <String, dynamic>{
      ...receipt.fields,
      'p_borrower_name': borrower.text.trim(),
      'p_description': description.text.trim(),
      'p_reference': reference.text.trim(),
      'p_due_date': due == null
          ? null
          : '${due!.year}-${due!.month.toString().padLeft(2, '0')}-${due!.day.toString().padLeft(2, '0')}',
    });
  }

  @override
  Widget build(BuildContext context) => AlertDialog(
    title: const Text('Editar deuda por cobrar'),
    content: SizedBox(
      width: 520,
      child: SingleChildScrollView(
        child: Form(
          key: form,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              TextFormField(
                controller: borrower,
                maxLength: 120,
                maxLengthEnforcement: MaxLengthEnforcement.enforced,
                decoration: const InputDecoration(
                  labelText: 'Persona que te debe',
                ),
                validator: (v) =>
                    (v ?? '').trim().isEmpty ? 'Escribe un nombre' : null,
              ),
              const SizedBox(height: 12),
              TextFormField(
                controller: description,
                maxLines: 3,
                maxLength: 1000,
                maxLengthEnforcement: MaxLengthEnforcement.enforced,
                decoration: const InputDecoration(
                  labelText: 'Descripción (opcional)',
                ),
              ),
              const SizedBox(height: 12),
              TextFormField(
                controller: reference,
                maxLength: 120,
                maxLengthEnforcement: MaxLengthEnforcement.enforced,
                decoration: const InputDecoration(
                  labelText: 'Referencia (opcional)',
                ),
              ),
              const SizedBox(height: 12),
              OutlinedButton.icon(
                icon: const Icon(Icons.event),
                label: Text(
                  due == null
                      ? 'Agregar vencimiento'
                      : 'Vence: ${receivableDate(due!)}',
                ),
                onPressed: () async {
                  final initial = due ?? DateTime.now();
                  final selected = await showDatePicker(
                    context: context,
                    initialDate: initial,
                    firstDate: DateTime(
                      initial.year < 1900 ? initial.year : 1900,
                    ),
                    lastDate: DateTime(
                      initial.year > 2200 ? initial.year : 2200,
                      12,
                      31,
                    ),
                  );
                  if (selected != null && mounted)
                    setState(() => due = selected);
                },
              ),
              if (due != null)
                TextButton(
                  onPressed: () => setState(() => due = null),
                  child: const Text('Quitar vencimiento'),
                ),
              const SizedBox(height: 16),
              const Text(
                'Archivos adjuntos',
                style: TextStyle(fontWeight: FontWeight.w700),
              ),
              MovementReceiptsButton(
                table: widget.loan['card_transaction_id'] == null
                    ? 'receivable_loans'
                    : 'credit_card_transactions',
                record: {
                  ...widget.loan,
                  'id': widget.loan['card_transaction_id'] ?? widget.loan['id'],
                },
              ),
              const Text(
                'En Comprobantes puedes ver, agregar o quitar archivos guardados. Los cambios a esos archivos se aplican al momento.',
              ),
              const SizedBox(height: 8),
              ReceiptDraftField(draft: receipt),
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
      FilledButton(onPressed: save, child: const Text('Guardar')),
    ],
  );
}
