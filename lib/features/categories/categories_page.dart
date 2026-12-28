import '../../widgets/responsive_app_bar.dart';

import '../../core/app_theme.dart' show appMuted, primaryColor;
import '../../widgets/collapsible_filters.dart';
import '../../widgets/page_intro.dart';
import '../../widgets/adaptive_layout.dart';
import '../help/app_help.dart';
import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import '../../core/supabase_client.dart';
import 'category_form_dialog.dart';
import 'category_tile.dart';

enum _CategoryStatus { all, active, inactive }

class CategoriesPage extends StatefulWidget {
  const CategoriesPage({super.key});
  @override
  State<CategoriesPage> createState() => _CategoriesPageState();
}

class _CategoriesPageState extends State<CategoriesPage> {
  List<Map<String, dynamic>> categories = [];
  bool loading = true, saving = false, opening = false;
  int readRevision = 0;
  String? error;
  String filter = 'all';
  _CategoryStatus statusFilter = _CategoryStatus.active;
  @override
  void initState() {
    super.initState();
    loadCategories();
  }

  void message(String text) =>
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(text)));
  Future<void> loadCategories() async {
    if (!mounted) return;
    final token = ++readRevision;
    setState(() {
      loading = true;
      error = null;
    });
    try {
      final user = supabase.auth.currentUser;
      if (user == null) throw Exception('Debes iniciar sesión nuevamente.');
      final rows = <Map<String, dynamic>>[];
      for (var offset = 0; ; offset += 500) {
        final result = await supabase
            .from('categories')
            .select('id, name, category_type, is_active, icon, color')
            .eq('user_id', user.id)
            .order('name')
            .order('id')
            .range(offset, offset + 499);
        final page = List<Map<String, dynamic>>.from(result);
        rows.addAll(page);
        if (page.length < 500) break;
      }
      if (!mounted || token != readRevision) return;
      if (supabase.auth.currentUser?.id != user.id)
        throw StateError('La sesión cambió. Vuelve a abrir Categorías.');
      setState(() {
        categories = rows;
        loading = false;
      });
    } catch (e) {
      if (mounted && token == readRevision)
        setState(() {
          error = e.toString();
          loading = false;
        });
    }
  }

  Future<void> editCategory([Map<String, dynamic>? category]) async {
    if (saving || loading || opening) return;
    final owner = supabase.auth.currentUser?.id;
    if (owner == null) {
      message('Debes iniciar sesión nuevamente.');
      return;
    }
    setState(() => opening = true);
    Map<String, dynamic>? data;
    try {
      data = await showDialog<Map<String, dynamic>>(
        context: context,
        builder: (_) =>
            CategoryFormDialog(category: category, categories: categories),
      );
    } finally {
      if (mounted) setState(() => opening = false);
    }
    if (data == null || !mounted) return;
    final user = supabase.auth.currentUser;
    if (user == null || user.id != owner) {
      message('La sesión cambió. Abre el formulario nuevamente.');
      return;
    }
    setState(() => saving = true);
    try {
      if (category == null) {
        await supabase
            .from('categories')
            .insert({...data, 'user_id': user.id})
            .select('id')
            .single();
      } else {
        await supabase
            .from('categories')
            .update({
              'name': data['name'],
              'icon': data['icon'],
              'color': data['color'],
            })
            .eq('id', category['id'])
            .eq('user_id', user.id)
            .select('id')
            .single();
      }
      if (!mounted) return;
      if (supabase.auth.currentUser?.id != user.id)
        throw StateError('La sesión cambió. Abre Categorías nuevamente.');
      message(
        category == null ? 'Categoría creada.' : 'Categoría actualizada.',
      );
      await loadCategories();
    } on PostgrestException catch (e) {
      if (mounted)
        message(
          e.code == '23505'
              ? 'Ya existe una categoría de ese tipo con ese nombre.'
              : 'No se pudo guardar: ${e.message}',
        );
    } catch (e) {
      if (mounted) message('No se pudo guardar: $e');
    } finally {
      if (mounted) setState(() => saving = false);
    }
  }

  Future<void> toggleCategory(Map<String, dynamic> category) async {
    if (saving || loading || opening) return;
    final user = supabase.auth.currentUser;
    if (user == null) {
      message('Debes iniciar sesión nuevamente.');
      return;
    }
    final active = category['is_active'] != true;
    setState(() => saving = true);
    try {
      await supabase
          .from('categories')
          .update({'is_active': active})
          .eq('id', category['id'])
          .eq('user_id', user.id)
          .select('id')
          .single();
      if (!mounted) return;
      if (supabase.auth.currentUser?.id != user.id)
        throw StateError('La sesión cambió. Abre Categorías nuevamente.');
      message(
        active
            ? 'Categoría activada.'
            : 'Categoría desactivada. Se conserva en el historial.',
      );
      await loadCategories();
    } on PostgrestException catch (e) {
      if (mounted) message('No se pudo actualizar: ${e.message}');
    } catch (e) {
      if (mounted) message('No se pudo actualizar: $e');
    } finally {
      if (mounted) setState(() => saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final visible = categories.where((category) {
      final matchesType =
          filter == 'all' || category['category_type'] == filter;
      final active = category['is_active'] == true;
      final matchesStatus = switch (statusFilter) {
        _CategoryStatus.all => true,
        _CategoryStatus.active => active,
        _CategoryStatus.inactive => !active,
      };
      return matchesType && matchesStatus;
    }).toList();
    return GuideScope(
      topic: 'categories',
      ready: !loading && !saving,
      child: Scaffold(
        appBar: responsiveAppBar(
          context,
          title: GuideAnchor(id: 'title', child: const Text('Categorías')),
          actions: [
            const AppHelpButton(topic: 'categories'),
            IconButton(
              tooltip: 'Actualizar',
              onPressed: loading || saving ? null : loadCategories,
              icon: const Icon(Icons.refresh),
            ),
          ],
        ),
        floatingActionButton: FloatingActionButton.extended(
          onPressed: loading || saving ? null : () => editCategory(),
          icon: const Icon(Icons.add),
          label: Text(saving ? 'Guardando...' : 'Nueva categoría'),
        ),
        body: GuideAnchor(
          id: 'overview',
          child: PageFrame(
            maxWidth: 940,
            child: loading
                ? const Center(child: CircularProgressIndicator())
                : error != null
                ? Center(
                    child: SingleChildScrollView(
                      padding: const EdgeInsets.all(24),
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          const Text('No se pudieron cargar las categorías.'),
                          const SizedBox(height: 8),
                          SelectableText(error!),
                          TextButton(
                            onPressed: loadCategories,
                            child: const Text('Reintentar'),
                          ),
                        ],
                      ),
                    ),
                  )
                : RefreshIndicator(
                    onRefresh: loadCategories,
                    child: ListView(
                      physics: const AlwaysScrollableScrollPhysics(),
                      padding: const EdgeInsets.fromLTRB(16, 16, 16, 100),
                      children: [
                        const PageIntro(
                          icon: Icons.category_outlined,
                          title: 'Organiza tus movimientos',
                          description:
                              'Usa categorías para separar ingresos y gastos en tus reportes.',
                        ),
                        CollapsibleFilters(
                          children: [
                            AdaptiveColumns(
                              minColumnWidth: 220,
                              children: [
                                DropdownButtonFormField<String>(
                                  initialValue: filter,
                                  isExpanded: true,
                                  decoration: const InputDecoration(
                                    labelText: 'Tipo',
                                  ),
                                  items: const [
                                    DropdownMenuItem(
                                      value: 'all',
                                      child: Text('Todos'),
                                    ),
                                    DropdownMenuItem(
                                      value: 'income',
                                      child: Text('Ingresos'),
                                    ),
                                    DropdownMenuItem(
                                      value: 'expense',
                                      child: Text('Gastos'),
                                    ),
                                  ],
                                  onChanged: (value) {
                                    if (value != null)
                                      setState(() => filter = value);
                                  },
                                ),
                                DropdownButtonFormField<_CategoryStatus>(
                                  initialValue: statusFilter,
                                  isExpanded: true,
                                  decoration: const InputDecoration(
                                    labelText: 'Estado',
                                  ),
                                  items: const [
                                    DropdownMenuItem(
                                      value: _CategoryStatus.all,
                                      child: Text('Todas'),
                                    ),
                                    DropdownMenuItem(
                                      value: _CategoryStatus.active,
                                      child: Text('Activas'),
                                    ),
                                    DropdownMenuItem(
                                      value: _CategoryStatus.inactive,
                                      child: Text('Inactivas'),
                                    ),
                                  ],
                                  onChanged: (value) {
                                    if (value != null)
                                      setState(() => statusFilter = value);
                                  },
                                ),
                              ],
                            ),
                          ],
                        ),
                        const SizedBox(height: 12),
                        if (visible.isEmpty)
                          Padding(
                            padding: const EdgeInsets.all(24),
                            child: Text(
                              categories.isEmpty
                                  ? 'No hay categorías. Crea una como Salario, Alimentación o Transporte.'
                                  : 'No hay categorías que coincidan con los filtros.',
                              textAlign: TextAlign.center,
                            ),
                          ),

                        for (final type in ['income', 'expense'])
                          if (visible.any(
                            (c) => c['category_type'] == type,
                          )) ...[
                            Padding(
                              padding: const EdgeInsets.fromLTRB(2, 16, 2, 12),
                              child: Row(
                                children: [
                                  Icon(
                                    type == 'income'
                                        ? Icons.south_west_rounded
                                        : Icons.north_east_rounded,
                                    size: 18,
                                    color: type == 'income'
                                        ? const Color(0xFF047857)
                                        : primaryColor,
                                  ),
                                  const SizedBox(width: 8),
                                  Expanded(
                                    child: Text(
                                      type == 'income' ? 'Ingresos' : 'Gastos',
                                      style: const TextStyle(
                                        fontSize: 17,
                                        fontWeight: FontWeight.w700,
                                      ),
                                    ),
                                  ),
                                  Text(
                                    '${visible.where((c) => c['category_type'] == type).length}',
                                    style: TextStyle(
                                      color: appMuted,
                                      fontSize: 14,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            ...visible
                                .where((c) => c['category_type'] == type)
                                .map(
                                  (category) => CategoryTile(
                                    category: category,
                                    onEdit: saving
                                        ? null
                                        : () => editCategory(category),
                                    onToggle: saving
                                        ? null
                                        : () => toggleCategory(category),
                                  ),
                                ),
                          ],
                      ],
                    ),
                  ),
          ),
        ),
      ),
    );
  }
}
