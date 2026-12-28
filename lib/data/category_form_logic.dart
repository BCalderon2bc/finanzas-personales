String? categoryNameError(
  String? value,
  String type,
  List<Map<String, dynamic>> categories, {
  Object? editingId,
}) {
  final name = (value ?? '').trim();
  if (name.isEmpty) return 'Escribe el nombre de la categoría';
  if (name.length > 100) return 'Usa como máximo 100 caracteres';
  final duplicate = categories.any(
    (c) =>
        c['id'] != editingId &&
        c['category_type'] == type &&
        '${c['name']}'.trim().toLowerCase() == name.toLowerCase(),
  );
  return duplicate
      ? 'Ya existe una categoría de este tipo con ese nombre'
      : null;
}
