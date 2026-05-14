import 'dart:io';
import 'package:excel/excel.dart';
import 'package:path_provider/path_provider.dart';
import 'package:share_plus/share_plus.dart';
import '../models/models.dart';

/// Excel I/O — sinkron dengan field model v2:
/// - 4-tier pricing (hargaBesar/hargaBesarMember/hargaEceran/hargaEceranMember)
/// - Multi-unit (isiPerBesar + unitBesar)
///
/// Kolom export/import (urutan):
///  Nama | Emoji | Kategori | Unit Kecil | Stok Toko | Stok Gudang
///  | Isi per Besar | Unit Besar | Harga Besar | Harga Besar Member
///  | Harga Eceran | Harga Eceran Member | Min Stok
///
/// Backward-compat IMPORT: file lama dengan kolom `Harga`/`Satuan` tetap
/// dapat di-parse — `Harga` → `hargaBesar`, `Satuan` → `unitKecil`.
class ExcelService {
  // ── Headers (master) ───────────────────────────────────────────────────────
  static const _headers = [
    'Nama',
    'Emoji',
    'Kategori',
    'Unit Kecil',
    'Stok Toko',
    'Stok Gudang',
    'Isi per Besar',
    'Unit Besar',
    'Harga Besar',
    'Harga Besar Member',
    'Harga Eceran',
    'Harga Eceran Member',
    'Min Stok',
  ];

  // ── Export: All products → .xlsx ───────────────────────────────────────────

  static Future<String> exportProduk({
    required List<ItemModel> tokoItems,
    required List<ItemModel> gudangItems,
    required String Function(String katId) getKatName,
  }) async {
    final excel = Excel.createExcel();
    final sheet = excel['Daftar Produk'];
    excel.delete('Sheet1');

    // Header row
    for (var i = 0; i < _headers.length; i++) {
      sheet.cell(CellIndex.indexByColumnRow(columnIndex: i, rowIndex: 0))
        ..value = TextCellValue(_headers[i]);
    }

    // Build union by name. Untuk field non-stok (harga, unit, dll) prioritas:
    // toko > gudang (pakai data toko jika ada, fallback ke gudang).
    final Map<String, _ProdRow> byName = {};

    for (final item in tokoItems) {
      final key = item.nama.toLowerCase().trim();
      byName[key] = _ProdRow.fromItem(item, getKatName, stokToko: item.qty, stokGudang: 0);
    }

    for (final item in gudangItems) {
      final key = item.nama.toLowerCase().trim();
      if (byName.containsKey(key)) {
        byName[key]!.stokGudang = item.qty;
      } else {
        byName[key] = _ProdRow.fromItem(item, getKatName, stokToko: 0, stokGudang: item.qty);
      }
    }

    var row = 1;
    for (final p in byName.values) {
      _writeRow(sheet, row, p);
      row++;
    }

    // Save file
    final dir = await getApplicationDocumentsDirectory();
    final timestamp = DateTime.now().millisecondsSinceEpoch;
    final filePath = '${dir.path}/produk_export_$timestamp.xlsx';
    final bytes = excel.encode();
    if (bytes != null) {
      final file = File(filePath);
      await file.writeAsBytes(bytes);
    }
    return filePath;
  }

  static void _writeRow(Sheet sheet, int row, _ProdRow p) {
    void w(int col, CellValue v) =>
        sheet.cell(CellIndex.indexByColumnRow(columnIndex: col, rowIndex: row)).value = v;

    w(0, TextCellValue(p.nama));
    w(1, TextCellValue(p.emoji));
    w(2, TextCellValue(p.kategori));
    w(3, TextCellValue(p.unitKecil));
    w(4, IntCellValue(p.stokToko));
    w(5, IntCellValue(p.stokGudang));
    w(6, IntCellValue(p.isiPerBesar));
    w(7, TextCellValue(p.unitBesar));
    w(8, IntCellValue(p.hargaBesar));
    w(9, IntCellValue(p.hargaBesarMember));
    w(10, IntCellValue(p.hargaEceran));
    w(11, IntCellValue(p.hargaEceranMember));
    w(12, IntCellValue(p.min));
  }

  // ── Export Template ────────────────────────────────────────────────────────

  static Future<String> exportTemplate() async {
    final excel = Excel.createExcel();
    final sheet = excel['Template Produk'];
    excel.delete('Sheet1');

    // Headers
    for (var i = 0; i < _headers.length; i++) {
      sheet.cell(CellIndex.indexByColumnRow(columnIndex: i, rowIndex: 0))
        ..value = TextCellValue(_headers[i]);
    }

    // Example row 1: Multi-unit item (Kotak + Pcs)
    final ex1 = [
      TextCellValue('Urat Madu Black'),
      TextCellValue('🌿'),
      TextCellValue('Suplemen'),
      TextCellValue('Pcs'),     // Unit Kecil
      IntCellValue(50),         // Stok Toko (dalam Pcs)
      IntCellValue(100),        // Stok Gudang (dalam Pcs)
      IntCellValue(10),         // Isi per Besar
      TextCellValue('Kotak'),   // Unit Besar
      IntCellValue(85000),      // Harga Besar (per Kotak)
      IntCellValue(75000),      // Harga Besar Member
      IntCellValue(13000),      // Harga Eceran (per Pcs)
      IntCellValue(12000),      // Harga Eceran Member
      IntCellValue(5),          // Min Stok
    ];
    for (var i = 0; i < ex1.length; i++) {
      sheet.cell(CellIndex.indexByColumnRow(columnIndex: i, rowIndex: 1))
        ..value = ex1[i];
    }

    // Example row 2: Single-unit item (no big unit)
    final ex2 = [
      TextCellValue('Jamu Sakit Gigi'),
      TextCellValue('🌿'),
      TextCellValue('Tradisional'),
      TextCellValue('Botol'),
      IntCellValue(20),
      IntCellValue(30),
      IntCellValue(1),          // 1 = no big unit
      TextCellValue(''),        // Empty unit besar
      IntCellValue(15000),      // Harga Normal
      IntCellValue(13000),      // Harga Member
      IntCellValue(0),          // Eceran tidak dipakai
      IntCellValue(0),
      IntCellValue(5),
    ];
    for (var i = 0; i < ex2.length; i++) {
      sheet.cell(CellIndex.indexByColumnRow(columnIndex: i, rowIndex: 2))
        ..value = ex2[i];
    }

    final dir = await getApplicationDocumentsDirectory();
    final filePath = '${dir.path}/template_produk.xlsx';
    final bytes = excel.encode();
    if (bytes != null) {
      final file = File(filePath);
      await file.writeAsBytes(bytes);
    }
    return filePath;
  }

  // ── Share File ─────────────────────────────────────────────────────────────

  static Future<void> shareFile(String filePath) async {
    await Share.shareXFiles([XFile(filePath)]);
  }

  // ── Import: Parse .xlsx → list of parsed row maps ─────────────────────────
  /// Backward-compat: file lama (kolom `Harga`/`Satuan`) tetap di-parse.

  static List<Map<String, dynamic>> parseImportFile(List<int> bytes) {
    final excel = Excel.decodeBytes(bytes);
    final results = <Map<String, dynamic>>[];

    if (excel.tables.isEmpty) return results;
    final sheetName = excel.tables.keys.first;
    final sheet = excel.tables[sheetName];
    if (sheet == null || sheet.rows.isEmpty) return results;

    // Map header (lowercase) → column index
    final header = sheet.rows.first;
    final headerMap = <String, int>{};
    for (var i = 0; i < header.length; i++) {
      final cell = header[i];
      final name = cell?.value?.toString().trim().toLowerCase() ?? '';
      if (name.isNotEmpty) headerMap[name] = i;
    }

    /// Cari index kolom dari beberapa kemungkinan nama (untuk backward compat).
    int? findCol(List<String> candidates) {
      for (final c in candidates) {
        if (headerMap.containsKey(c)) return headerMap[c];
        // partial match
        for (final h in headerMap.keys) {
          if (h.contains(c)) return headerMap[h];
        }
      }
      return null;
    }

    final colNama = findCol(['nama']);
    final colEmoji = findCol(['emoji']);
    final colKat = findCol(['kategori']);
    final colUnit = findCol(['unit kecil', 'satuan kecil', 'unit', 'satuan']);
    final colToko = findCol(['stok toko', 'toko']);
    final colGudang = findCol(['stok gudang', 'gudang']);
    final colIsi = findCol(['isi per besar', 'isi per', 'isi besar', 'isi']);
    final colUnitBesar = findCol(['unit besar', 'satuan besar']);
    final colHargaBesar = findCol(['harga besar', 'harga jual', 'harga']);
    final colHargaBesarMem = findCol(['harga besar member', 'harga member']);
    final colHargaEceran = findCol(['harga eceran']);
    final colHargaEceranMem = findCol(['harga eceran member', 'eceran member']);
    final colMin = findCol(['min stok', 'min']);

    if (colNama == null) return results;

    // Parse data rows
    for (var r = 1; r < sheet.rows.length; r++) {
      final row = sheet.rows[r];

      String cellStr(int? col) {
        if (col == null || col >= row.length) return '';
        final cell = row[col];
        return cell?.value?.toString().trim() ?? '';
      }

      int cellInt(int? col) {
        final s = cellStr(col).replaceAll('.', '').replaceAll(',', '').replaceAll(' ', '');
        return int.tryParse(s) ?? 0;
      }

      final nama = cellStr(colNama);
      if (nama.isEmpty) continue;

      final isiPerBesar = cellInt(colIsi);
      final hargaBesar = cellInt(colHargaBesar);
      final hargaBesarMem = cellInt(colHargaBesarMem);
      final hargaEceran = cellInt(colHargaEceran);
      final hargaEceranMem = cellInt(colHargaEceranMem);

      results.add({
        'nama': nama,
        'emoji': cellStr(colEmoji).isEmpty ? '🌿' : cellStr(colEmoji),
        'kategori': cellStr(colKat),
        'unit': cellStr(colUnit).isEmpty ? 'Pcs' : cellStr(colUnit),
        'stokToko': cellInt(colToko),
        'stokGudang': cellInt(colGudang),
        'isiPerBesar': isiPerBesar < 1 ? 1 : isiPerBesar,
        'unitBesar': cellStr(colUnitBesar),
        'hargaBesar': hargaBesar,
        'hargaBesarMember': hargaBesarMem > 0 ? hargaBesarMem : hargaBesar,
        'hargaEceran': hargaEceran,
        'hargaEceranMember': hargaEceranMem > 0 ? hargaEceranMem : hargaEceran,
        'min': cellInt(colMin) == 0 ? 5 : cellInt(colMin),
      });
    }

    return results;
  }
}

// ── Internal: row builder for export ─────────────────────────────────────────

class _ProdRow {
  String nama;
  String emoji;
  String kategori;
  String unitKecil;
  int stokToko;
  int stokGudang;
  int isiPerBesar;
  String unitBesar;
  int hargaBesar;
  int hargaBesarMember;
  int hargaEceran;
  int hargaEceranMember;
  int min;

  _ProdRow({
    required this.nama,
    required this.emoji,
    required this.kategori,
    required this.unitKecil,
    required this.stokToko,
    required this.stokGudang,
    required this.isiPerBesar,
    required this.unitBesar,
    required this.hargaBesar,
    required this.hargaBesarMember,
    required this.hargaEceran,
    required this.hargaEceranMember,
    required this.min,
  });

  factory _ProdRow.fromItem(
    ItemModel item,
    String Function(String) getKatName, {
    required int stokToko,
    required int stokGudang,
  }) =>
      _ProdRow(
        nama: item.nama,
        emoji: item.emoji,
        kategori: getKatName(item.katId),
        unitKecil: item.unit,
        stokToko: stokToko,
        stokGudang: stokGudang,
        isiPerBesar: item.isiPerBesar,
        unitBesar: item.unitBesar,
        hargaBesar: item.hargaBesar,
        hargaBesarMember: item.hargaBesarMember,
        hargaEceran: item.hargaEceran,
        hargaEceranMember: item.hargaEceranMember,
        min: item.min,
      );
}
