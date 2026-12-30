import '../../core/design_tokens.dart';
import 'package:flutter/material.dart';
import '../../utils/money.dart';
import '../tools/tools_logic.dart';

class CategorySplitEditor extends StatelessWidget {
  const CategorySplitEditor({
    super.key,
    required this.parts,
    required this.categories,
    required this.totalText,
    required this.currency,
    required this.onChanged,
    required this.addPart,
  });
  final List<ToolRow> parts, categories;
  final String totalText, currency;
  final VoidCallback onChanged, addPart;
  @override
  Widget build(BuildContext context) {
    int? remaining;
    try {
      remaining =
          moneyCents(totalText.trim().replaceAll(',', '.')) -
          parts.fold<int>(
            0,
            (s, p) =>
                s + moneyCents('${p['amount']}'.trim().replaceAll(',', '.')),
          );
    } catch (_) {
      remaining = null;
    }
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const Text(
          'Un solo movimiento en tu cuenta. Reparte el total entre estas categorías.',
        ),
        for (var i = 0; i < parts.length; i++)
          Padding(
            key: ValueKey(parts[i]['_key']),
            padding: const EdgeInsets.only(top: AppSpace.md),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        'Parte ${i + 1}',
                        style: Theme.of(context).textTheme.labelLarge,
                      ),
                    ),
                    if (parts.length > 2)
                      IconButton(
                        tooltip: 'Quitar esta parte',
                        onPressed: () {
                          parts.removeAt(i);
                          onChanged();
                        },
                        icon: const Icon(Icons.remove_circle_outline),
                      ),
                  ],
                ),
                DropdownButtonFormField<String>(
                  key: ValueKey(
                    '${parts[i]['_key']}:${parts[i]['category_id']}:${categories.map((c) => c['id']).join(',')}',
                  ),
                  initialValue:
                      categories.any((c) => c['id'] == parts[i]['category_id'])
                      ? parts[i]['category_id'] as String?
                      : null,
                  isExpanded: true,
                  decoration: const InputDecoration(labelText: 'Categoría'),
                  items: [
                    for (final c in categories)
                      DropdownMenuItem(
                        value: '${c['id']}',
                        child: Text('${c['name']}'),
                      ),
                  ],
                  onChanged: (s) {
                    parts[i]['category_id'] = s;
                    onChanged();
                  },
                  validator: (s) =>
                      s == null ? 'Selecciona una categoría' : null,
                ),
                const SizedBox(height: AppSpace.sm),
                TextFormField(
                  key: ValueKey('amount:${parts[i]['_key']}'),
                  initialValue: '${parts[i]['amount']}',
                  keyboardType: const TextInputType.numberWithOptions(
                    decimal: true,
                  ),
                  decoration: InputDecoration(labelText: 'Importe · $currency'),
                  onChanged: (s) {
                    parts[i]['amount'] = s;
                    onChanged();
                  },
                  validator: (s) {
                    try {
                      return moneyCents(s!.trim().replaceAll(',', '.')) > 0
                          ? null
                          : 'Usa un importe mayor a cero';
                    } catch (_) {
                      return 'Usa hasta seis decimales';
                    }
                  },
                ),
              ],
            ),
          ),
        TextButton.icon(
          onPressed: parts.length >= 30 ? null : addPart,
          icon: const Icon(Icons.add),
          label: const Text('Otra categoría'),
        ),
        Text(
          remaining == null
              ? 'Completa los importes de cada parte.'
              : remaining == 0
              ? 'Las partes coinciden con el total.'
              : 'Diferencia por distribuir: ${formatMoneyCents(remaining, currency)}',
          style: TextStyle(
            color: remaining == 0
                ? Theme.of(context).colorScheme.primary
                : Theme.of(context).colorScheme.error,
          ),
        ),
      ],
    );
  }
}
