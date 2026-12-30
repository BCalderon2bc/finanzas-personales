import '../../core/design_tokens.dart';
import 'package:flutter/material.dart';
import '../../core/supabase_client.dart';
import '../../data/productivity_repository.dart'
    show productivityUser, checkProductivityUser;
import '../../widgets/app_motion.dart';
import 'planning_logic.dart';

/// Una consulta indexada y hasta tres coincidencias; nunca descarga el historial.
Future<bool> approveMovement(
  BuildContext context,
  String source,
  Map<String, dynamic> row,
) async {
  final uid = productivityUser();
  final matches = await supabase.rpc(
    'app_movement_preflight_v1',
    params: {
      'p_source': source,
      'p_row': {
        for (final key in [
          'transaction_date',
          'amount',
          'currency',
          'account_id',
          'credit_card_id',
          'destination_account_id',
          'transaction_type',
          'description',
        ])
          if (row[key] != null) key: row[key],
      },
    },
  );
  checkProductivityUser(uid);
  if (!context.mounted) return false;
  final missingCategory =
      row['category_id'] == null &&
      row['parts'] is! List &&
      ((source == 'native' &&
              ['income', 'expense'].contains(row['transaction_type'])) ||
          (source == 'card' &&
              row['transaction_type'] == 'purchase' &&
              row['charge_kind'] == null));
  final peers = matches as List;
  if (peers.isEmpty && !missingCategory) return true;
  final approved =
      await showAppMotionDialog<bool>(
        context: context,
        builder: (ctx) => AlertDialog(
          title: const Text('Revisar antes de guardar'),
          content: SizedBox(
            width: 460,
            child: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  if (peers.isNotEmpty) ...[
                    const Text(
                      'Hay registros parecidos por origen, moneda, importe y descripción dentro de tres días. Podría tratarse de un duplicado.',
                    ),
                    for (final peer in peers)
                      ListTile(
                        contentPadding: EdgeInsets.zero,
                        leading: const Icon(Icons.content_copy_outlined),
                        title: Text(
                          '${peer['description'] ?? 'Sin descripción'}',
                        ),
                        subtitle: Text(
                          planDateText(
                            DateTime.parse(
                              '${peer['transaction_date']}',
                            ).toLocal(),
                          ),
                        ),
                      ),
                  ],
                  if (missingCategory)
                    const Text(
                      'Este movimiento no tiene categoría. Puedes asignarla para que tus reportes queden mejor organizados.',
                    ),
                  const SizedBox(height: AppSpace.md),
                  const Text(
                    'Tú decides. No se elimina ni corrige nada automáticamente.',
                  ),
                ],
              ),
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx, false),
              child: const Text('Volver al formulario'),
            ),
            FilledButton(
              onPressed: () => Navigator.pop(ctx, true),
              child: const Text('Guardar de todos modos'),
            ),
          ],
        ),
      ) ??
      false;
  checkProductivityUser(uid);
  return approved;
}
