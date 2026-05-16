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
///  Nama | Emoji | Kategori | Lokasi
///  | Satuan | Stok Toko | Stok Gudang
///  | Pakai Satuan Kecil | Isi per Besar | Satuan Besar
///  | Harga Besar | Harga Besar Member
///  | Harga Eceran | Harga Eceran Member | Min Stok
///
/// Kolom "Lokasi" = 'Toko' | 'Gudang' | 'Toko+Gudang'
///   → Pada import, menentukan ke koleksi mana item disimpan.
///   → Backward-compat: jika kolom tidak ada, fallback ke stokToko/stokGudang > 0.
///
/// Backward-compat IMPORT: file lama dengan kolom `Harga`/`Satuan`/`Unit Kecil`/`Unit Besar`
/// tetap dapat di-parse.
class ExcelService {
  // ── Headers (master) ───────────────────────────────────────────────────────
  static const _headers = [
    'Nama',
    'Emoji',
    'Kategori',
    'Lokasi',              // 'Toko' | 'Gudang' | 'Toko+Gudang'
    'Satuan',              // satuan kecil (jika pakai satuan kecil) atau satuan tunggal
    'Stok Toko',
    'Stok Gudang',
    'Pakai Satuan Kecil',  // 'Ya' | 'Tidak' — toggle satuan besar+kecil
    'Isi per Besar',       // jumlah satuan kecil per satuan besar; isi 1 jika satuan tunggal
    'Satuan Besar',        // kosong jika satuan tunggal
    'Harga Besar',         // harga per satuan besar (atau harga utama jika satuan tunggal)
    'Harga Besar Member',
    'Harga Eceran',        // harga per satuan kecil; isi 0 jika satuan tunggal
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
        byName[key]!.lokasi = 'Toko+Gudang';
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
    w(3, TextCellValue(p.lokasi));
    w(4, TextCellValue(p.unitKecil));
    w(5, IntCellValue(p.stokToko));
    w(6, IntCellValue(p.stokGudang));
    w(7, TextCellValue(p.pakaiSatuanKecil ? 'Ya' : 'Tidak'));
    w(8, IntCellValue(p.isiPerBesar));
    w(9, TextCellValue(p.unitBesar));
    w(10, IntCellValue(p.hargaBesar));
    w(11, IntCellValue(p.hargaBesarMember));
    w(12, IntCellValue(p.hargaEceran));
    w(13, IntCellValue(p.hargaEceranMember));
    w(14, IntCellValue(p.min));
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

    // Contoh 1: Item satuan besar+kecil, ada di Toko dan Gudang
    final ex1 = [
      TextCellValue('Urat Madu Black'),
      TextCellValue('🌿'),
      TextCellValue('Suplemen'),
      TextCellValue('Toko+Gudang'),  // Lokasi: ada di toko DAN gudang
      TextCellValue('Pcs'),          // Satuan (satuan kecil)
      IntCellValue(50),              // Stok Toko (dalam Pcs)
      IntCellValue(100),             // Stok Gudang (dalam Pcs)
      TextCellValue('Ya'),           // Pakai Satuan Kecil: Ya = bisa jual per Pcs & per Kotak
      IntCellValue(10),              // Isi per Besar: 1 Kotak = 10 Pcs
      TextCellValue('Kotak'),        // Satuan Besar
      IntCellValue(85000),           // Harga Besar: harga per Kotak, pelanggan biasa
      IntCellValue(75000),           // Harga Besar Member: harga per Kotak, member
      IntCellValue(13000),           // Harga Eceran: harga per Pcs, pelanggan biasa
      IntCellValue(12000),           // Harga Eceran Member: harga per Pcs, member
      IntCellValue(5),               // Min Stok
    ];
    for (var i = 0; i < ex1.length; i++) {
      sheet.cell(CellIndex.indexByColumnRow(columnIndex: i, rowIndex: 1))
        ..value = ex1[i];
    }

    // Contoh 2: Item satuan tunggal, hanya di Toko
    final ex2 = [
      TextCellValue('Jamu Sakit Gigi'),
      TextCellValue('🌿'),
      TextCellValue('Tradisional'),
      TextCellValue('Toko'),         // Lokasi: hanya di toko
      TextCellValue('Botol'),        // Satuan (satuan tunggal — tidak ada satuan besar)
      IntCellValue(20),              // Stok Toko
      IntCellValue(0),               // Stok Gudang: 0 karena hanya di toko
      TextCellValue('Tidak'),        // Pakai Satuan Kecil: Tidak = hanya dijual per Botol
      IntCellValue(1),               // Isi per Besar: 1 = satuan tunggal (abaikan jika Tidak)
      TextCellValue(''),             // Satuan Besar: kosong = satuan tunggal
      IntCellValue(15000),           // Harga Besar: dipakai sebagai harga utama untuk satuan tunggal
      IntCellValue(13000),           // Harga Besar Member
      IntCellValue(0),               // Harga Eceran: 0 karena tidak ada satuan kecil terpisah
      IntCellValue(0),               // Harga Eceran Member: 0
      IntCellValue(5),               // Min Stok
    ];
    for (var i = 0; i < ex2.length; i++) {
      sheet.cell(CellIndex.indexByColumnRow(columnIndex: i, rowIndex: 2))
        ..value = ex2[i];
    }

    // Contoh 3: Item satuan besar+kecil, hanya di Gudang
    final ex3 = [
      TextCellValue('Akar Bajakah'),
      TextCellValue('🌿'),
      TextCellValue('Herbal'),
      TextCellValue('Gudang'),       // Lokasi: hanya di gudang
      TextCellValue('Sachet'),       // Satuan (satuan kecil)
      IntCellValue(0),               // Stok Toko: 0 karena hanya di gudang
      IntCellValue(200),             // Stok Gudang (dalam Sachet)
      TextCellValue('Ya'),           // Pakai Satuan Kecil: Ya = bisa jual per Sachet & per Renteng
      IntCellValue(10),              // Isi per Besar: 1 Renteng = 10 Sachet
      TextCellValue('Renteng'),      // Satuan Besar
      IntCellValue(50000),           // Harga Besar: harga per Renteng
      IntCellValue(45000),           // Harga Besar Member
      IntCellValue(7000),            // Harga Eceran: harga per Sachet
      IntCellValue(6000),            // Harga Eceran Member
      IntCellValue(10),              // Min Stok
    ];
    for (var i = 0; i < ex3.length; i++) {
      sheet.cell(CellIndex.indexByColumnRow(columnIndex: i, rowIndex: 3))
        ..value = ex3[i];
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
  /// Backward-compat: file lama (kolom `Harga`/`Satuan`/`Unit Kecil`/`Unit Besar`) tetap di-parse.
  /// Kolom `Lokasi` opsional — jika tidak ada, field 'lokasi' dikembalikan kosong
  /// dan caller menggunakan fallback stokToko/stokGudang > 0.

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
    final colLokasi = findCol(['lokasi', 'location']);
    final colUnit = findCol(['satuan kecil', 'unit kecil', 'satuan', 'unit']);
    final colToko = findCol(['stok toko', 'toko']);
    final colGudang = findCol(['stok gudang', 'gudang']);
    final colPakaiSatuanKecil = findCol(['pakai satuan kecil', 'pakaisatuankecil', 'satuan kecil aktif']);
    final colIsi = findCol(['isi per besar', 'isi per', 'isi besar', 'isi']);
    final colUnitBesar = findCol(['satuan besar', 'unit besar']);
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
      final unitBesar = cellStr(colUnitBesar);
      final hargaBesar = cellInt(colHargaBesar);
      final hargaBesarMem = cellInt(colHargaBesarMem);
      final hargaEceran = cellInt(colHargaEceran);
      final hargaEceranMem = cellInt(colHargaEceranMem);

      // Tentukan apakah pakai satuan kecil:
      // 1) Jika kolom "Pakai Satuan Kecil" ada → pakai nilainya
      // 2) Jika tidak ada (file lama) → derive dari isiPerBesar > 1 && unitBesar non-kosong
      final bool? pakaiSatuanKecilExplicit = colPakaiSatuanKecil != null
          ? (() {
              final v = cellStr(colPakaiSatuanKecil).toLowerCase().trim();
              return v == 'ya' || v == 'y' || v == '1' || v == 'true';
            })()
          : null;
      final bool pakaiSatuanKecil = pakaiSatuanKecilExplicit ??
          (isiPerBesar > 1 && unitBesar.isNotEmpty);

      results.add({
        'nama': nama,
        'emoji': cellStr(colEmoji).isEmpty ? '🌿' : cellStr(colEmoji),
        'kategori': cellStr(colKat),
        'lokasi': cellStr(colLokasi), // '' jika kolom tidak ada (backward compat)
        'unit': cellStr(colUnit).isEmpty ? 'Pcs' : cellStr(colUnit),
        'stokToko': cellInt(colToko),
        'stokGudang': cellInt(colGudang),
        'pakaiSatuanKecil': pakaiSatuanKecil,
        'isiPerBesar': pakaiSatuanKecil ? (isiPerBesar < 2 ? 2 : isiPerBesar) : 1,
        'unitBesar': pakaiSatuanKecil ? unitBesar : '',
        'hargaBesar': hargaBesar,
        'hargaBesarMember': hargaBesarMem > 0 ? hargaBesarMem : hargaBesar,
        'hargaEceran': pakaiSatuanKecil ? hargaEceran : 0,
        'hargaEceranMember': pakaiSatuanKecil
            ? (hargaEceranMem > 0 ? hargaEceranMem : hargaEceran)
            : 0,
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
  String lokasi;    // 'Toko' | 'Gudang' | 'Toko+Gudang'
  String unitKecil;
  int stokToko;
  int stokGudang;
  bool pakaiSatuanKecil;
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
    required this.lokasi,
    required this.unitKecil,
    required this.stokToko,
    required this.stokGudang,
    required this.pakaiSatuanKecil,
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
  }) {
    final lokasi = stokToko > 0 ? 'Toko' : 'Gudang';
    return _ProdRow(
      nama: item.nama,
      emoji: item.emoji,
      kategori: getKatName(item.katId),
      lokasi: lokasi,
      unitKecil: item.unit,
      stokToko: stokToko,
      stokGudang: stokGudang,
      pakaiSatuanKecil: item.hasBigUnit,
      isiPerBesar: item.isiPerBesar,
      unitBesar: item.unitBesar,
      hargaBesar: item.hargaBesar,
      hargaBesarMember: item.hargaBesarMember,
      hargaEceran: item.hargaEceran,
      hargaEceranMember: item.hargaEceranMember,
      min: item.min,
    );
  }
}
