import '../../core/design_tokens.dart';
import 'backup_logic.dart' show validateZipSize;
import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:file_selector/file_selector.dart';
import 'package:excel/excel.dart' as excel;
import '../../utils/money.dart';
import '../help/app_help.dart';
import 'tools_repository.dart';
import 'queue_page.dart';

class BankImportPage extends StatefulWidget {
  const BankImportPage({super.key});
  @override
  State<BankImportPage> createState() => _BankImportPageState();
}

class _BankImportPageState extends State<BankImportPage> {
  ToolRow? catalog;
  List<List<String>> table = [];
  List<ToolRow> preview = [];
  Set<int> selected = {};
  String? account, error, filename;
  String separator = ';', decimals = '.', dateFormat = 'DMY', mode = 'signed';
  int previewPage = 0;
  int dateCol = 0,
      amountCol = 1,
      descriptionCol = 2,
      referenceCol = -1,
      creditCol = -1,
      currencyCol = -1;
  bool busy = false, confirmed = false;
  @override
  void initState() {
    super.initState();
    load();
  }

  Future<void> load() async {
    setState(() => busy = true);
    try {
      final c = await toolsCatalog();
      await cacheTools(c);
      if (mounted) setState(() => catalog = c);
    } catch (e) {
      if (mounted) setState(() => error = '$e');
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  String cell(List<String> r, int i) =>
      i < 0 || i >= r.length ? '' : r[i].trim();
  Future<void> pick() async {
    setState(() => busy = true);
    try {
      final f = await openFile(
        acceptedTypeGroups: [
          const XTypeGroup(label: 'CSV o Excel', extensions: ['csv', 'xlsx']),
        ],
      );
      if (f == null) return;
      if (await f.length() > 5 * 1024 * 1024)
        throw StateError('El archivo debe pesar como máximo 5 MB.');
      final bytes = await f.readAsBytes();
      List<List<String>> rows;
      if (f.name.toLowerCase().endsWith('.xlsx')) {
        validateZipSize(bytes, maxBytes: 32 * 1024 * 1024, maxFiles: 1000);
        final book = excel.Excel.decodeBytes(bytes);
        final sheets = book.tables.keys.toList();
        String? sheet;
        if (sheets.length == 1) {
          sheet = sheets.first;
        } else if (mounted) {
          sheet = await showDialog<String>(
            context: context,
            builder: (c) => SimpleDialog(
              title: const Text('Elige una hoja'),
              children: [
                for (final s in sheets)
                  SimpleDialogOption(
                    onPressed: () => Navigator.pop(c, s),
                    child: Text(s),
                  ),
              ],
            ),
          );
        }
        if (sheet == null) return;
        final raw = book.tables[sheet]!.rows;
        if (raw.length > 1001)
          throw StateError('Hasta 1,000 movimientos por archivo.');
        rows = [
          for (final r in raw)
            [
              for (final c in r)
                switch (c?.value) {
                  excel.FormulaCellValue() => throw StateError(
                    'El archivo contiene fórmulas. Exporta solo valores.',
                  ),
                  excel.TextCellValue(:final value) => value.toString(),
                  excel.DoubleCellValue(:final value) => '$value',
                  excel.IntCellValue(:final value) => '$value',
                  excel.DateCellValue v => toolDay(v.asDateTimeLocal()),
                  excel.DateTimeCellValue v => toolDay(v.asDateTimeLocal()),
                  null => '',
                  final v => '$v',
                },
            ],
        ];
        dateFormat = 'ISO';
      } else {
        rows = readBankCsv(utf8.decode(bytes), separator);
      }
      if (rows.length < 2)
        throw StateError('No hay movimientos después de los encabezados.');
      if (rows.first.length < 2)
        throw StateError(
          'Solo se detectó una columna. Cambia el separador y abre el archivo nuevamente.',
        );
      if (mounted)
        setState(() {
          table = rows;
          filename = f.name;
          preview = [];
          selected = {};
          error = null;
          amountCol = 1;
          dateCol = 0;
          descriptionCol = rows.first.length > 2 ? 2 : -1;
          referenceCol = -1;
          currencyCol = -1;
          creditCol = -1;
        });
    } catch (e) {
      if (mounted) setState(() => error = '$e');
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  Future<void> prepare() async {
    setState(() => busy = true);
    try {
      final a = toolRows(
        catalog!['accounts'],
      ).where((r) => r['id'] == account).firstOrNull;
      if (a == null) throw StateError('Selecciona la cuenta de destino.');
      final list = <ToolRow>[];
      final signatures = <String>{};
      for (var i = 1; i < table.length; i++) {
        final r = table[i];
        if (r.every((x) => x.trim().isEmpty)) continue;
        try {
          final date = bankDate(cell(r, dateCol), dateFormat);
          var n = cell(r, amountCol).isEmpty
              ? 0
              : bankAmount(cell(r, amountCol), decimals);
          if (mode == 'columns') {
            if (creditCol < 0 || creditCol == amountCol)
              throw StateError('Selecciona otra columna para abonos.');
            final credit = cell(r, creditCol).isEmpty
                ? 0
                : bankAmount(cell(r, creditCol), decimals);
            if (n < 0 || credit < 0 || n > 0 && credit > 0)
              throw StateError('Usa un cargo o un abono positivo por fila.');
            n = credit - n;
          }
          if (mode == 'expense') n = -n.abs();
          if (mode == 'income') n = n.abs();
          if (n == 0) throw StateError('Importe cero.');
          if (currencyCol >= 0) {
            final c = cell(r, currencyCol).toUpperCase();
            if (!({'USD', r'$', r'US$'}.contains(c) && a['currency'] == 'USD' ||
                {'NIO', r'C$'}.contains(c) && a['currency'] == 'NIO'))
              throw StateError(
                'La moneda no coincide con la cuenta. Divide el archivo por moneda.',
              );
          }
          final tx = <String, dynamic>{
            'account_id': account,
            'currency': a['currency'],
            'amount': decimalUnits(n.abs()),
            'transaction_type': n < 0 ? 'expense' : 'income',
            'transaction_date': date.toUtc().toIso8601String(),
            'description': cell(r, descriptionCol),
            'reference': cell(r, referenceCol),
            'apply_rules': false,
            'skip_duplicates': true,
          };
          final rule = matchingRule(
            validRules(catalog!),
            '${tx['transaction_type']}',
            '${tx['description']}',
          );
          if (rule != null) tx['category_id'] = rule['category_id'];
          final signature = jsonEncode(tx);
          list.add({
            'operation': toolOperationId(),
            'line': i + 1,
            'row': tx,
            'duplicate': !signatures.add(signature),
          });
        } catch (e) {
          throw StateError('Fila ${i + 1}: $e');
        }
      }
      if (list.isEmpty) throw StateError('No hay movimientos válidos.');
      for (var start = 0; start < list.length; start += 100) {
        final end = (start + 100).clamp(0, list.length);
        final flags = await toolRpc('app_import_preview_v1', {
          'p_rows': [for (final x in list.sublist(start, end)) x['row']],
        });
        for (var j = 0; j < (flags as List).length; j++)
          list[start + j]['duplicate'] =
              list[start + j]['duplicate'] == true || flags[j] == true;
      }
      if (mounted)
        setState(() {
          previewPage = 0;
          preview = list;
          selected = {
            for (var i = 0; i < list.length; i++)
              if (list[i]['duplicate'] != true) i,
          };
          confirmed = false;
          error = null;
        });
    } catch (e) {
      if (mounted) setState(() => error = '$e');
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  Future<void> commit() async {
    setState(() => busy = true);
    try {
      // Persistir cada fila antes de enviarla: permite recuperar un envío interrumpido.
      await enqueueBatch([
        for (final i in selected.toList()..sort())
          {
            'id': preview[i]['operation'],
            'row': Map<String, dynamic>.from(preview[i]['row'] as Map),
          },
      ]);
      if (mounted)
        setState(() {
          preview = [];
          table = [];
          selected = {};
          confirmed = false;
        });
      final issue = await syncPending();
      if (mounted) {
        setState(
          () => error =
              issue ??
              'Importación confirmada. Actualiza la cuenta para ver sus movimientos.',
        );
        if (issue != null)
          await Navigator.push(
            context,
            MaterialPageRoute(builder: (_) => const PendingQueuePage()),
          );
      }
    } catch (e) {
      if (mounted)
        setState(
          () => error =
              'Revisa Pendientes antes de intentar otra importación: $e',
        );
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  Widget choice(
    String title,
    String value,
    Map<String, String> values,
    void Function(String) v,
  ) => SizedBox(
    width: 260,
    child: DropdownButtonFormField<String>(
      key: ValueKey('$title$value'),
      initialValue: value,
      isExpanded: true,
      decoration: InputDecoration(labelText: title),
      items: [
        for (final e in values.entries)
          DropdownMenuItem(value: e.key, child: Text(e.value)),
      ],
      onChanged: busy
          ? null
          : (s) {
              if (s != null)
                setState(() {
                  v(s);
                  preview = [];
                });
            },
    ),
  );
  Widget column(
    String title,
    int value,
    void Function(int) v, {
    bool optional = false,
  }) => choice(title, '$value', {
    if (optional) '-1': 'No usar',
    for (var i = 0; i < table.first.length; i++)
      '$i': '${i + 1}. ${table.first[i]}',
  }, (s) => v(int.parse(s)));
  @override
  Widget build(BuildContext context) => GuideScope(
    topic: 'tools_import',
    ready: !busy,
    child: Scaffold(
      appBar: AppBar(
        title: const Text('Importar movimientos'),
        actions: const [AppHelpButton(topic: 'tools_import')],
      ),
      body: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 1100),
          child: ListView(
            padding: const EdgeInsets.all(AppSpace.md),
            children: [
              const GuideAnchor(
                id: 'intro',
                child: Text(
                  'Importa ingresos o gastos de una cuenta y moneda por archivo. Encabezados en la primera fila; hasta 1,000 movimientos y 5 MB. No importes pagos de tarjeta, abonos de préstamo ni transferencias como gastos: deben vincularse desde sus módulos.',
                ),
              ),
              if (busy) const LinearProgressIndicator(),
              if (error != null)
                Padding(
                  padding: const EdgeInsets.all(AppSpace.md),
                  child: SelectableText(error!),
                ),
              const SizedBox(height: AppSpace.md),
              GuideAnchor(
                id: 'controls',
                child: Wrap(
                  spacing: AppSpace.md,
                  runSpacing: AppSpace.md,
                  children: [
                    choice('Separador CSV', separator, {
                      ';': 'Punto y coma',
                      ',': 'Coma',
                      '\t': 'Tabulación',
                    }, (s) => separator = s),
                    FilledButton.icon(
                      onPressed: busy ? null : pick,
                      icon: const Icon(Icons.upload_file),
                      label: const Text('Abrir CSV o Excel'),
                    ),
                    if (catalog != null)
                      choice('Cuenta', account ?? '', {
                        '': 'Selecciona',
                        for (final a in toolRows(catalog!['accounts']))
                          if (a['is_active'] != false)
                            '${a['id']}': '${a['name']} · ${a['currency']}',
                      }, (s) => account = s),
                    if (table.isNotEmpty) ...[
                      column('Fecha', dateCol, (s) => dateCol = s),
                      column(
                        mode == 'columns' ? 'Cargos' : 'Importe',
                        amountCol,
                        (s) => amountCol = s,
                      ),
                      column(
                        'Descripción',
                        descriptionCol,
                        (s) => descriptionCol = s,
                        optional: true,
                      ),
                      column(
                        'Referencia',
                        referenceCol,
                        (s) => referenceCol = s,
                        optional: true,
                      ),
                      column(
                        'Moneda del archivo',
                        currencyCol,
                        (s) => currencyCol = s,
                        optional: true,
                      ),
                      choice('Formato fecha', dateFormat, {
                        'DMY': 'Día/mes/año',
                        'MDY': 'Mes/día/año',
                        'ISO': 'Año-mes-día',
                      }, (s) => dateFormat = s),
                      choice('Separador decimal', decimals, {
                        '.': 'Punto (1,234.56)',
                        ',': 'Coma (1.234,56)',
                      }, (s) => decimals = s),
                      choice('Interpretar importes', mode, {
                        'signed': 'Positivo ingreso / negativo gasto',
                        'expense': 'Todos son gastos',
                        'income': 'Todos son ingresos',
                        'columns': 'Cargos y abonos separados',
                      }, (s) => mode = s),
                      if (mode == 'columns')
                        column(
                          'Abonos',
                          creditCol,
                          (s) => creditCol = s,
                          optional: true,
                        ),
                      OutlinedButton(
                        onPressed: busy ? null : prepare,
                        child: const Text('Preparar vista previa'),
                      ),
                    ],
                  ],
                ),
              ),
              const SizedBox(height: AppSpace.md),
              GuideAnchor(
                id: 'results',
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    if (filename != null)
                      Text(
                        '$filename · ${table.isEmpty ? preview.length : table.length - 1} filas',
                      ),
                    if (preview.isNotEmpty) ...[
                      Text(
                        '${preview.length} movimientos · ${selected.length} seleccionados. Las coincidencias se excluyen para evitar duplicados.',
                      ),
                      for (
                        var i = previewPage * 25;
                        i < preview.length && i < (previewPage + 1) * 25;
                        i++
                      )
                        Builder(
                          builder: (_) {
                            final p = preview[i];
                            final r = p['row'] as Map;
                            return CheckboxListTile(
                              value: selected.contains(i),
                              onChanged: busy || p['duplicate'] == true
                                  ? null
                                  : (v) => setState(() {
                                      if (v == true)
                                        selected.add(i);
                                      else
                                        selected.remove(i);
                                    }),
                              title: Text('${p['line']}. ${r['description']}'),
                              subtitle: Text(
                                '${r['transaction_type'] == 'income' ? 'Ingreso' : 'Gasto'} · ${r['transaction_date']} ${p['duplicate'] == true ? '· Posible duplicado, excluido' : ''}',
                              ),
                              secondary: Text(
                                formatMoneyCents(
                                  moneyCents(r['amount']),
                                  '${r['currency']}',
                                ),
                              ),
                            );
                          },
                        ),
                      Wrap(
                        spacing: AppSpace.md,
                        children: [
                          TextButton(
                            onPressed: busy || previewPage == 0
                                ? null
                                : () => setState(() => previewPage--),
                            child: const Text('Anterior'),
                          ),
                          Text(
                            'Página ${previewPage + 1} de ${(preview.length + 24) ~/ 25}',
                          ),
                          TextButton(
                            onPressed:
                                busy || (previewPage + 1) * 25 >= preview.length
                                ? null
                                : () => setState(() => previewPage++),
                            child: const Text('Siguiente'),
                          ),
                        ],
                      ),
                      CheckboxListTile(
                        value: confirmed,
                        onChanged: busy
                            ? null
                            : (v) => setState(() => confirmed = v == true),
                        title: const Text(
                          'Revisé fechas, signos, moneda y que estos registros no sean pagos ni transferencias.',
                        ),
                      ),
                      FilledButton.icon(
                        onPressed: busy || !confirmed || selected.isEmpty
                            ? null
                            : commit,
                        icon: const Icon(Icons.check),
                        label: Text('Importar ${selected.length} movimientos'),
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
