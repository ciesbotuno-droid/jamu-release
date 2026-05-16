import 'dart:io';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:uuid/uuid.dart';
import 'package:file_picker/file_picker.dart';
import 'package:intl/intl.dart';
import '../services/app_state.dart';
import '../services/firebase_service.dart';
import '../services/excel_service.dart';
import '../models/models.dart';
import '../utils/theme.dart';
import '../widgets/shared_widgets.dart';

const _uuid = Uuid();

class DaftarStokScreen extends StatefulWidget {
  const DaftarStokScreen({super.key});

  @override
  State<DaftarStokScreen> createState() => _DaftarStokScreenState();
}

class _DaftarStokScreenState extends State<DaftarStokScreen> {
  // 'toko' | 'gudang' | 'semua'
  String _pageId = 'toko';
  bool _pageInitialized = false;
  bool get _isGudang => _pageId == 'gudang';
  String _catFilter = 'all';
  String _search = '';
  final _searchCtrl = TextEditingController();

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (!_pageInitialized) {
      _pageInitialized = true;
      final role = context.read<AppState>().role ?? 'karyawan';
      if (role == 'karyawan') _pageId = 'semua';
    }
  }

  List<String> _pageIds(String role, bool gudangEnabled) {
    if (role == 'karyawan') return ['semua'];
    // gudangEnabled = true  → Toko, Gudang, Semua (3 tabs)
    // gudangEnabled = false → Toko, Semua (2 tabs, Semua = view-only all toko)
    return gudangEnabled ? ['toko', 'gudang', 'semua'] : ['toko', 'semua'];
  }

  @override
  void dispose() {
    _searchCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final state = context.watch<AppState>();
    final role = state.role ?? 'karyawan';
    final ids = _pageIds(role, state.gudangEnabled);

    // Clamp current page to valid set (can change when gudangEnabled toggles)
    final safePageId = ids.contains(_pageId) ? _pageId : ids.first;
    if (safePageId != _pageId) {
      WidgetsBinding.instance.addPostFrameCallback(
          (_) { if (mounted) setState(() => _pageId = safePageId); });
    }

    final navIndex = ids.indexOf(safePageId).clamp(0, ids.length - 1);
    final isOwner = role == 'owner';

    Widget? bottomNav;
    if (ids.length > 1) {
      bottomNav = BottomNavigationBar(
        currentIndex: navIndex,
        selectedItemColor: AppColors.primary,
        unselectedItemColor: AppColors.text3,
        backgroundColor: AppColors.surface,
        type: BottomNavigationBarType.fixed,
        onTap: (i) => setState(() {
          _pageId = ids[i];
          _catFilter = 'all';
          _search = '';
          _searchCtrl.clear();
        }),
        items: ids.map((id) {
          switch (id) {
            case 'toko':
              return const BottomNavigationBarItem(
                  icon: Icon(Icons.storefront_outlined), label: 'Toko');
            case 'gudang':
              return const BottomNavigationBarItem(
                  icon: Icon(Icons.warehouse_outlined), label: 'Gudang');
            default:
              return const BottomNavigationBarItem(
                  icon: Icon(Icons.list_alt_outlined), label: 'Semua');
          }
        }).toList(),
      );
    }

    return Scaffold(
      backgroundColor: AppColors.bg,
      bottomNavigationBar: bottomNav,
      body: _pageId == 'semua'
          ? _buildSemuaBody(state, isOwner)
          : _buildManageBody(state, isOwner),
      floatingActionButton: isOwner
          ? Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                FloatingActionButton.small(
                  heroTag: 'excel',
                  onPressed: () => _showExcelMenu(context),
                  backgroundColor: AppColors.orange,
                  child: const Icon(Icons.table_chart_outlined, color: Colors.white, size: 20),
                ),
                if (_pageId != 'semua') ...[
                  const SizedBox(height: 10),
                  FloatingActionButton(
                    heroTag: 'add',
                    onPressed: () => _openItemModal(context),
                    backgroundColor: AppColors.primary,
                    child: const Icon(Icons.add, color: Colors.white),
                  ),
                ],
              ],
            )
          : null,
    );
  }

  // ── Manage body (Toko / Gudang tabs — owner only) ──────────────────────────
  Widget _buildManageBody(AppState state, bool isOwner) {
    final kats = state.kats;
    var items = _isGudang ? state.itemsGudang : state.items;
    // Saat gudangEnabled=false: sembunyikan item yang berasal dari gudang di tab Toko.
    // Item dariGudang=true adalah stok yang pernah dipindah dari gudang; kalau fitur
    // gudang dimatikan, item tersebut tidak boleh tampil di inventori toko.
    if (!_isGudang && !state.gudangEnabled) {
      items = items.where((i) => !i.dariGudang).toList();
    }
    if (_catFilter != 'all') items = items.where((i) => i.katId == _catFilter).toList();
    if (_search.isNotEmpty)
      items = items.where((i) => i.nama.toLowerCase().contains(_search.toLowerCase())).toList();
    items.sort((a, b) => a.nama.toLowerCase().compareTo(b.nama.toLowerCase()));

    return SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(14, 14, 14, 90),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(_isGudang ? 'Stok Gudang' : 'Stok Toko',
              style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w700)),
          Text(_isGudang ? 'Inventori gudang penyimpanan' : 'Inventori toko / display',
              style: const TextStyle(fontSize: 12, color: AppColors.text3)),
          const SizedBox(height: 12),
          // Kategori
          Container(
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: AppColors.surface,
              border: Border.all(color: AppColors.border, width: 1.5),
              borderRadius: BorderRadius.circular(14),
            ),
            child: Column(children: [
              Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
                const Text('🏷️ Kategori',
                    style: TextStyle(fontSize: 12, fontWeight: FontWeight.w700, color: AppColors.text2)),
                TextButton(
                  onPressed: () => _openKatModal(context),
                  child: const Text('+ Tambah',
                      style: TextStyle(fontSize: 12, fontWeight: FontWeight.w700, color: AppColors.primary)),
                ),
              ]),
              if (kats.isEmpty)
                const Text('Belum ada kategori', style: TextStyle(fontSize: 12, color: AppColors.text3))
              else
                Wrap(
                  spacing: 6,
                  runSpacing: 6,
                  children: kats.map((k) => GestureDetector(
                    onTap: () => _openKatModal(context, kat: k),
                    child: Container(
                      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 5),
                      decoration: BoxDecoration(
                        color: AppColors.surface2,
                        border: Border.all(color: AppColors.border, width: 1.5),
                        borderRadius: BorderRadius.circular(20),
                      ),
                      child: Row(mainAxisSize: MainAxisSize.min, children: [
                        Text('${k.emoji} ${k.nama}',
                            style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w600)),
                        const SizedBox(width: 4),
                        const Text('✏️', style: TextStyle(fontSize: 12)),
                      ]),
                    ),
                  )).toList(),
                ),
            ]),
          ),
          const SizedBox(height: 12),
          _SearchField(controller: _searchCtrl, onChanged: (v) => setState(() => _search = v)),
          const SizedBox(height: 12),
          _CatFilterRow(
            kats: kats,
            catFilter: _catFilter,
            onAll: () => setState(() => _catFilter = 'all'),
            onKat: (id) => setState(() => _catFilter = id),
          ),
          const SizedBox(height: 12),
          if (items.isEmpty)
            const _EmptyState()
          else
            ...items.map((item) => _ItemRow(
              item: item,
              katName: state.getKatName(item.katId),
              showGudangBadge: state.gudangEnabled,
              onEdit: () => _openItemModal(context, item: item),
              onTambah: () => _openTambahModal(context, item: item),
            )),
        ],
      ),
    );
  }

  // ── Semua body (union of toko + gudang items, matched by name) ─────────────
  Widget _buildSemuaBody(AppState state, bool isOwner) {
    final kats = state.kats;

    // Union toko + gudang by lowercased trimmed name.
    // Each entry has: display ItemModel + optional tokoItem + optional gudangItem.
    final Map<String, _SemuaEntry> byName = {};

    for (final t in state.items) {
      // Saat gudangEnabled=false: skip item yang asal dari gudang (dariGudang=true).
      if (!state.gudangEnabled && t.dariGudang) continue;
      final key = t.nama.toLowerCase().trim();
      byName[key] = _SemuaEntry(toko: t, gudang: null, display: t);
    }
    // Saat gudangEnabled = false: SKIP iterasi items_gudang.
    // Item yang dulu hanya ada di gudang TIDAK MUNCUL di Semua, juga tidak ada
    // qty gudang yang di-merge ke entry toko. Sesuai aturan "gudang berdiri sendiri".
    if (state.gudangEnabled) {
      for (final g in state.itemsGudang) {
        final key = g.nama.toLowerCase().trim();
        if (byName.containsKey(key)) {
          final cur = byName[key]!;
          byName[key] = _SemuaEntry(toko: cur.toko, gudang: g, display: cur.display);
        } else {
          byName[key] = _SemuaEntry(toko: null, gudang: g, display: g);
        }
      }
    }

    var entries = byName.values.toList();
    if (_catFilter != 'all')
      entries = entries.where((e) => e.display.katId == _catFilter).toList();
    if (_search.isNotEmpty)
      entries = entries
          .where((e) => e.display.nama.toLowerCase().contains(_search.toLowerCase()))
          .toList();
    entries.sort((a, b) => a.display.nama.toLowerCase().compareTo(b.display.nama.toLowerCase()));

    return SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(14, 14, 14, 90),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text('Semua Stok', style: TextStyle(fontSize: 20, fontWeight: FontWeight.w700)),
          Text(
            state.gudangEnabled ? 'Ringkasan stok toko dan gudang' : 'Ringkasan stok toko',
            style: const TextStyle(fontSize: 12, color: AppColors.text3),
          ),
          const SizedBox(height: 12),
          _SearchField(controller: _searchCtrl, onChanged: (v) => setState(() => _search = v)),
          const SizedBox(height: 12),
          _CatFilterRow(
            kats: kats,
            catFilter: _catFilter,
            onAll: () => setState(() => _catFilter = 'all'),
            onKat: (id) => setState(() => _catFilter = id),
          ),
          const SizedBox(height: 12),
          if (entries.isEmpty)
            const _EmptyState()
          else
            ...entries.map((e) => _SemuaItemRow(
                  tokoItem: e.toko,
                  gudangItem: e.gudang,
                  display: e.display,
                  katName: state.getKatName(e.display.katId),
                  isOwner: isOwner,
                  onEdit: isOwner
                      ? () => _openItemModal(context,
                            item: e.toko ?? e.gudang,
                            isGudangOverride: e.toko == null)
                      : null,
                )),
        ],
      ),
    );
  }

  void _openItemModal(BuildContext context, {ItemModel? item, bool? isGudangOverride}) {
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: AppColors.surface,
      shape: const RoundedRectangleBorder(
          borderRadius: BorderRadius.vertical(top: Radius.circular(20))),
      builder: (ctx) => _ItemModal(item: item, isGudang: isGudangOverride ?? _isGudang),
    );
  }

  void _openTambahModal(BuildContext context, {required ItemModel item}) {
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: AppColors.surface,
      shape: const RoundedRectangleBorder(
          borderRadius: BorderRadius.vertical(top: Radius.circular(20))),
      builder: (ctx) => _TambahStokModal(item: item, isGudang: _isGudang),
    );
  }

  void _openKatModal(BuildContext context, {KategoriModel? kat}) {
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: AppColors.surface,
      shape: const RoundedRectangleBorder(
          borderRadius: BorderRadius.vertical(top: Radius.circular(20))),
      builder: (ctx) => _KategoriModal(kat: kat),
    );
  }

  // ── Import/Export Excel ──────────────────────────────────────────────────

  Future<void> _exportData() async {
    final state = context.read<AppState>();
    LoadingOverlay.show(context, message: 'Menyiapkan file Excel...');
    try {
      final path = await ExcelService.exportProduk(
        tokoItems: state.items,
        gudangItems: state.itemsGudang,
        getKatName: state.getKatName,
      );
      if (mounted) LoadingOverlay.hide(context);
      await ExcelService.shareFile(path);
    } catch (e) {
      if (mounted) {
        LoadingOverlay.hide(context);
        showAppToast(context, 'Gagal export: $e');
      }
    }
  }

  Future<void> _exportTemplate() async {
    LoadingOverlay.show(context, message: 'Menyiapkan template...');
    try {
      final path = await ExcelService.exportTemplate();
      if (mounted) LoadingOverlay.hide(context);
      await ExcelService.shareFile(path);
    } catch (e) {
      if (mounted) {
        LoadingOverlay.hide(context);
        showAppToast(context, 'Gagal export template: $e');
      }
    }
  }

  Future<void> _importData() async {
    final result = await FilePicker.pickFiles(
      type: FileType.custom,
      allowedExtensions: ['xlsx', 'xls'],
    );
    if (result == null || result.files.isEmpty) return;
    final file = File(result.files.single.path!);
    final bytes = await file.readAsBytes();
    final parsed = ExcelService.parseImportFile(bytes);
    if (parsed.isEmpty) {
      if (mounted) showAppToast(context, 'File kosong atau format tidak valid!');
      return;
    }
    if (!mounted) return;
    // Show confirmation
    final ok = await showDialog<bool>(
      context: context,
      builder: (_) => AlertDialog(
        title: const Text('Import Data'),
        content: Text(
          'Ditemukan ${parsed.length} produk.\n\n'
          '⚠️ FULL UPSERT:\n'
          'Item yang sudah ada akan di-OVERWRITE seluruh fieldnya '
          '(harga, unit, kategori, stok). Pastikan file Excel sudah benar.\n\n'
          'Lanjutkan?',
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context, false), child: const Text('Batal')),
          TextButton(onPressed: () => Navigator.pop(context, true), child: const Text('Import', style: TextStyle(fontWeight: FontWeight.w700))),
        ],
      ),
    );
    if (ok != true || !mounted) return;

    LoadingOverlay.show(context, message: 'Mengimport ${parsed.length} produk...');
    final state = context.read<AppState>();

    // Helper: cari id kategori dari nama (case-insensitive)
    String resolveKatId(String katName) {
      if (katName.trim().isEmpty) return '';
      final match = state.kats.where((k) => k.nama.toLowerCase().trim() == katName.toLowerCase().trim()).firstOrNull;
      return match?.id ?? '';
    }

    try {
      for (final row in parsed) {
        final nama = row['nama'] as String;
        final emoji = row['emoji'] as String;
        final katName = row['kategori'] as String;
        final unit = row['unit'] as String;
        final stokToko = row['stokToko'] as int;
        final stokGudang = row['stokGudang'] as int;
        final isiPerBesar = row['isiPerBesar'] as int;
        final unitBesar = row['unitBesar'] as String;
        final hargaBesar = row['hargaBesar'] as int;
        final hargaBesarMember = row['hargaBesarMember'] as int;
        final hargaEceran = row['hargaEceran'] as int;
        final hargaEceranMember = row['hargaEceranMember'] as int;
        final min = row['min'] as int;
        final katId = resolveKatId(katName);

        // Builder ItemModel — full payload (overwrite semua field saat upsert)
        ItemModel buildItem(String id, int qty, {required bool dariGudang}) => ItemModel(
              id: id,
              nama: nama,
              qty: qty,
              unit: unit,
              min: min,
              emoji: emoji,
              katId: katId,
              harga: hargaBesar, // legacy sync
              isiPerBesar: isiPerBesar,
              unitBesar: unitBesar,
              hargaBesar: hargaBesar,
              hargaBesarMember: hargaBesarMember,
              hargaEceran: hargaEceran,
              hargaEceranMember: hargaEceranMember,
              dariGudang: dariGudang,
            );

        // Tentukan koleksi tujuan dari kolom Lokasi.
        // Backward-compat: jika kolom Lokasi tidak ada (file lama), fallback ke stokToko/stokGudang > 0.
        final lokasi = (row['lokasi'] as String? ?? '').toLowerCase().trim();
        final saveToToko = lokasi.isEmpty ? stokToko > 0 : lokasi == 'toko' || lokasi == 'toko+gudang';
        final saveToGudang = lokasi.isEmpty ? stokGudang > 0 : lokasi == 'gudang' || lokasi == 'toko+gudang';

        // ── Upsert Toko: FULL replace (harga + unit + qty + dll) ──
        if (saveToToko) {
          final existing = state.items.where((i) => i.nama.toLowerCase().trim() == nama.toLowerCase().trim()).firstOrNull;
          final id = existing?.id ?? _uuid.v4().replaceAll('-', '').substring(0, 12);
          // Pertahankan flag dariGudang dari item lama (kalau pernah dipindah dari gudang)
          await FirebaseService.saveItem(buildItem(id, stokToko, dariGudang: existing?.dariGudang ?? false));
        }

        // ── Upsert Gudang: FULL replace ──
        if (saveToGudang) {
          final existing = state.itemsGudang.where((i) => i.nama.toLowerCase().trim() == nama.toLowerCase().trim()).firstOrNull;
          final id = existing?.id ?? _uuid.v4().replaceAll('-', '').substring(0, 12);
          await FirebaseService.saveItemGudang(buildItem(id, stokGudang, dariGudang: false));
        }
      }
      if (mounted) {
        LoadingOverlay.hide(context);
        showAppToast(context, '✅ ${parsed.length} produk berhasil diimport!');
      }
    } catch (e) {
      if (mounted) {
        LoadingOverlay.hide(context);
        showAppToast(context, 'Gagal import: $e');
      }
    }
  }

  void _showExcelMenu(BuildContext context) {
    showModalBottomSheet(
      context: context,
      backgroundColor: AppColors.surface,
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(20))),
      builder: (ctx) => Padding(
        padding: const EdgeInsets.fromLTRB(20, 20, 20, 36),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const SheetHandle(),
            const Text('📊 Manajemen Data Excel', style: TextStyle(fontSize: 18, fontWeight: FontWeight.w700)),
            const SizedBox(height: 6),
            const Text('Export, import, atau download template', style: TextStyle(fontSize: 12, color: AppColors.text3)),
            const SizedBox(height: 18),
            PrimaryButton(label: '📤 Export Semua Produk (.xlsx)', onTap: () { Navigator.pop(ctx); _exportData(); }),
            const SizedBox(height: 8),
            PrimaryButton(label: '📋 Download Template Excel', onTap: () { Navigator.pop(ctx); _exportTemplate(); }, color: AppColors.primaryLight),
            const SizedBox(height: 8),
            PrimaryButton(label: '📥 Import dari File Excel', onTap: () { Navigator.pop(ctx); _importData(); }, color: AppColors.orange),
            const SizedBox(height: 8),
            PrimaryButton(label: 'Batal', onTap: () => Navigator.pop(ctx), color: AppColors.text2),
          ],
        ),
      ),
    );
  }
}

// ── Shared helper widgets ────────────────────────────────────────────────────

class _SearchField extends StatelessWidget {
  final TextEditingController controller;
  final ValueChanged<String> onChanged;
  const _SearchField({required this.controller, required this.onChanged});

  @override
  Widget build(BuildContext context) {
    return TextField(
      controller: controller,
      onChanged: onChanged,
      decoration: InputDecoration(
        hintText: '🔍 Cari item...',
        hintStyle: const TextStyle(color: AppColors.text3, fontSize: 14),
        filled: true,
        fillColor: AppColors.surface,
        border: OutlineInputBorder(
            borderRadius: BorderRadius.circular(10),
            borderSide: const BorderSide(color: AppColors.border, width: 1.5)),
        enabledBorder: OutlineInputBorder(
            borderRadius: BorderRadius.circular(10),
            borderSide: const BorderSide(color: AppColors.border, width: 1.5)),
        focusedBorder: OutlineInputBorder(
            borderRadius: BorderRadius.circular(10),
            borderSide: const BorderSide(color: AppColors.primary, width: 1.5)),
        contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
      ),
    );
  }
}

class _CatFilterRow extends StatelessWidget {
  final List<KategoriModel> kats;
  final String catFilter;
  final VoidCallback onAll;
  final ValueChanged<String> onKat;
  const _CatFilterRow({required this.kats, required this.catFilter, required this.onAll, required this.onKat});

  @override
  Widget build(BuildContext context) {
    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      child: Row(children: [
        _CatTab(label: '📦 Semua', active: catFilter == 'all', onTap: onAll),
        ...kats.map((k) => _CatTab(
          label: '${k.emoji} ${k.nama}',
          active: catFilter == k.id,
          onTap: () => onKat(k.id),
        )),
      ]),
    );
  }
}

class _EmptyState extends StatelessWidget {
  const _EmptyState();
  @override
  Widget build(BuildContext context) {
    return const Center(
      child: Padding(
        padding: EdgeInsets.all(40),
        child: Column(children: [
          Text('📦', style: TextStyle(fontSize: 44)),
          SizedBox(height: 10),
          Text('Belum ada item', style: TextStyle(fontSize: 16, fontWeight: FontWeight.w700)),
          Text('Tekan + untuk tambah', style: TextStyle(fontSize: 13, color: AppColors.text3)),
        ]),
      ),
    );
  }
}

// ── Semua Item Row ────────────────────────────────────────────────────────────

/// Holds the union of a toko + gudang item sharing the same product name.
/// `display` is whichever one represents the product visually (emoji, kategori).
class _SemuaEntry {
  final ItemModel? toko;
  final ItemModel? gudang;
  final ItemModel display;
  _SemuaEntry({required this.toko, required this.gudang, required this.display});
}

class _SemuaItemRow extends StatelessWidget {
  final ItemModel? tokoItem;
  final ItemModel? gudangItem;
  final ItemModel display;
  final String katName;
  final bool isOwner;
  final VoidCallback? onEdit;

  const _SemuaItemRow({
    required this.tokoItem,
    required this.gudangItem,
    required this.display,
    required this.katName,
    required this.isOwner,
    this.onEdit,
  });

  @override
  Widget build(BuildContext context) {
    // Border colour from worst-status of whichever stocks exist
    Color borderColor = AppColors.border;
    Color bgColor = AppColors.surface;
    final worst = _worstStatus();
    if (worst == 'empty') {
      borderColor = AppColors.red;
      bgColor = const Color(0xFFfff0f0);
    } else if (worst == 'low') {
      borderColor = AppColors.orange;
      bgColor = const Color(0xFFfff8f0);
    }

    return Container(
      margin: const EdgeInsets.only(bottom: 8),
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
      decoration: BoxDecoration(
        color: bgColor,
        border: Border.all(color: borderColor, width: 1.5),
        borderRadius: BorderRadius.circular(10),
      ),
      child: Row(children: [
        Container(
          width: 40,
          height: 40,
          decoration: BoxDecoration(
              color: AppColors.surface2, borderRadius: BorderRadius.circular(10)),
          child: Center(child: Text(display.emoji, style: const TextStyle(fontSize: 20))),
        ),
        const SizedBox(width: 10),
        Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(display.nama,
                style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w600)),
            if (display.harga > 0)
              Text('Rp ${NumberFormat.currency(locale: 'id_ID', symbol: '', decimalDigits: 0).format(display.harga)}',
                  style: const TextStyle(fontSize: 12, color: AppColors.primary, fontWeight: FontWeight.w700)),
            Text(
              'Min: ${display.min} ${display.unit}${katName.isNotEmpty ? ' · $katName' : ''}',
              style: const TextStyle(fontSize: 12, color: AppColors.text3),
            ),
            const SizedBox(height: 5),
            Wrap(spacing: 6, runSpacing: 4, children: [
              if (tokoItem != null)
                _QtyBadge(
                  label: 'Toko',
                  qty: tokoItem!.qty,
                  unit: tokoItem!.unit,
                  min: tokoItem!.min,
                  color: AppColors.primary,
                ),
              if (gudangItem != null)
                _QtyBadge(
                  label: 'Gudang',
                  qty: gudangItem!.qty,
                  unit: gudangItem!.unit,
                  min: gudangItem!.min,
                  color: AppColors.orange,
                ),
              if (tokoItem == null && gudangItem != null)
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                  decoration: BoxDecoration(
                    color: AppColors.text3.withOpacity(0.1),
                    borderRadius: BorderRadius.circular(20),
                    border: Border.all(color: AppColors.text3.withOpacity(0.4), width: 1),
                  ),
                  child: const Text('Belum di Toko',
                      style: TextStyle(
                          fontSize: 10,
                          fontStyle: FontStyle.italic,
                          color: AppColors.text3)),
                ),
            ]),
          ]),
        ),
        if (isOwner)
          IconButton(
            onPressed: onEdit,
            icon: const Icon(Icons.edit_outlined, color: AppColors.text2),
            iconSize: 20,
            padding: EdgeInsets.zero,
            constraints: const BoxConstraints(maxWidth: 32, maxHeight: 32),
          ),
      ]),
    );
  }

  String _worstStatus() {
    final statuses = <String>[];
    if (tokoItem != null) statuses.add(tokoItem!.statusClass);
    if (gudangItem != null) statuses.add(gudangItem!.statusClass);
    if (statuses.contains('empty')) return 'empty';
    if (statuses.contains('low')) return 'low';
    return 'ok';
  }
}

class _QtyBadge extends StatelessWidget {
  final String label;
  final int qty;
  final String unit;
  final int min;
  final Color color;

  const _QtyBadge({
    required this.label,
    required this.qty,
    required this.unit,
    required this.min,
    required this.color,
  });

  @override
  Widget build(BuildContext context) {
    Color fg;
    if (qty <= 0) fg = AppColors.red;
    else if (qty <= min) fg = AppColors.orange;
    else fg = color;

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
      decoration: BoxDecoration(
        color: fg.withOpacity(0.1),
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: fg.withOpacity(0.4), width: 1),
      ),
      child: Text('$label: $qty $unit',
          style: TextStyle(fontSize: 11, fontWeight: FontWeight.w700, color: fg)),
    );
  }
}

class _CatTab extends StatelessWidget {
  final String label;
  final bool active;
  final VoidCallback onTap;

  const _CatTab({required this.label, required this.active, required this.onTap});

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        margin: const EdgeInsets.only(right: 8),
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 7),
        decoration: BoxDecoration(
          color: active ? AppColors.primary : AppColors.surface,
          border: Border.all(
              color: active ? AppColors.primary : AppColors.border,
              width: 1.5),
          borderRadius: BorderRadius.circular(20),
        ),
        child: Text(label,
            style: TextStyle(
                fontSize: 13,
                fontWeight: FontWeight.w600,
                color: active ? Colors.white : AppColors.text2)),
      ),
    );
  }
}

class _ItemRow extends StatelessWidget {
  final ItemModel item;
  final String katName;
  final VoidCallback onEdit, onTambah;
  final bool showGudangBadge;

  const _ItemRow({
    required this.item,
    required this.katName,
    required this.onEdit,
    required this.onTambah,
    this.showGudangBadge = false,
  });

  @override
  Widget build(BuildContext context) {
    final c = item.statusClass;
    Color borderColor = AppColors.border;
    Color bgColor = AppColors.surface;
    if (c == 'empty') {
      borderColor = AppColors.red;
      bgColor = const Color(0xFFfff0f0);
    } else if (c == 'low') {
      borderColor = AppColors.orange;
      bgColor = const Color(0xFFfff8f0);
    }

    return Container(
      margin: const EdgeInsets.only(bottom: 8),
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
      decoration: BoxDecoration(
        color: bgColor,
        border: Border.all(color: borderColor, width: 1.5),
        borderRadius: BorderRadius.circular(10),
      ),
      child: Row(
        children: [
          Container(
            width: 40,
            height: 40,
            decoration: BoxDecoration(
              color: AppColors.surface2,
              borderRadius: BorderRadius.circular(10),
            ),
            child: Center(
              child: Text(item.emoji,
                  style: const TextStyle(fontSize: 20)),
            ),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(children: [
                  Flexible(
                    child: Text(item.nama,
                        style: const TextStyle(
                            fontSize: 14, fontWeight: FontWeight.w600),
                        overflow: TextOverflow.ellipsis),
                  ),
                  if (showGudangBadge && item.dariGudang) ...[
                    const SizedBox(width: 6),
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 1),
                      decoration: BoxDecoration(
                        color: AppColors.primary.withOpacity(0.12),
                        borderRadius: BorderRadius.circular(4),
                      ),
                      child: const Text('🏭 Gudang',
                          style: TextStyle(fontSize: 9, color: AppColors.primary, fontWeight: FontWeight.w700)),
                    ),
                  ],
                ]),
                Text(
                    'Min: ${item.min} ${item.unit}${katName.isNotEmpty ? ' · $katName' : ''}',
                    style: const TextStyle(
                        fontSize: 12, color: AppColors.text3)),
              ],
            ),
          ),
          StokBadge(
            qty: item.qty,
            min: item.min,
            unit: item.unit,
            isiPerBesar: item.isiPerBesar,
            unitBesar: item.unitBesar,
          ),
          const SizedBox(width: 6),
          IconButton(
            onPressed: onTambah,
            icon: const Icon(Icons.add_circle_outline,
                color: AppColors.green),
            iconSize: 22,
            padding: EdgeInsets.zero,
            constraints: const BoxConstraints(maxWidth: 32, maxHeight: 32),
          ),
          IconButton(
            onPressed: onEdit,
            icon: const Icon(Icons.edit_outlined, color: AppColors.text2),
            iconSize: 20,
            padding: EdgeInsets.zero,
            constraints: const BoxConstraints(maxWidth: 32, maxHeight: 32),
          ),
        ],
      ),
    );
  }
}

class _ItemModal extends StatefulWidget {
  final ItemModel? item;
  final bool isGudang;
  const _ItemModal({this.item, required this.isGudang});

  @override
  State<_ItemModal> createState() => _ItemModalState();
}

class _ItemModalState extends State<_ItemModal> {
  final _namaCtrl = TextEditingController();
  final _qtyCtrl = TextEditingController();
  final _minCtrl = TextEditingController();
  final _emojiCtrl = TextEditingController();
  final _hargaCtrl = TextEditingController(); // legacy / harga utama (Besar)
  final _customUnitCtrl = TextEditingController();
  // ── Multi-unit fields ──
  final _isiPerBesarCtrl = TextEditingController();
  final _unitBesarCtrl = TextEditingController();
  final _hargaBesarMemberCtrl = TextEditingController();
  final _hargaEceranCtrl = TextEditingController();
  final _hargaEceranMemberCtrl = TextEditingController();
  bool _multiUnit = false; // toggle satuan besar
  String _katId = '';
  String _selectedUnit = 'Pcs';
  bool _showCustomUnit = false;
  bool _saving = false;

  @override
  void initState() {
    super.initState();
    if (widget.item != null) {
      final i = widget.item!;
      _namaCtrl.text = i.nama;
      _qtyCtrl.text = '${i.qty}';
      _selectedUnit = i.hasBigUnit ? i.unitBesar : i.unit;
      _minCtrl.text = '${i.min}';
      _emojiCtrl.text = i.emoji;
      _hargaCtrl.text = i.hargaBesar > 0 ? '${i.hargaBesar}' : '';
      _katId = i.katId;
      _multiUnit = i.hasBigUnit;
      _isiPerBesarCtrl.text = i.isiPerBesar > 1 ? '${i.isiPerBesar}' : '';
      _unitBesarCtrl.text = i.hasBigUnit ? i.unit : '';
      _hargaBesarMemberCtrl.text = i.hargaBesarMember > 0 ? '${i.hargaBesarMember}' : '';
      _hargaEceranCtrl.text = i.hargaEceran > 0 ? '${i.hargaEceran}' : '';
      _hargaEceranMemberCtrl.text = i.hargaEceranMember > 0 ? '${i.hargaEceranMember}' : '';
    } else {
      _minCtrl.text = '5';
      _emojiCtrl.text = '🌿';
    }
  }

  @override
  void dispose() {
    _namaCtrl.dispose();
    _qtyCtrl.dispose();
    _minCtrl.dispose();
    _emojiCtrl.dispose();
    _hargaCtrl.dispose();
    _customUnitCtrl.dispose();
    _isiPerBesarCtrl.dispose();
    _unitBesarCtrl.dispose();
    _hargaBesarMemberCtrl.dispose();
    _hargaEceranCtrl.dispose();
    _hargaEceranMemberCtrl.dispose();
    super.dispose();
  }

  int _parseRp(TextEditingController c) =>
      int.tryParse(c.text.replaceAll(RegExp(r'[^0-9]'), '')) ?? 0;

  Future<void> _save() async {
    if (_saving) return;
    final nama = _namaCtrl.text.trim();
    if (nama.isEmpty) { showAppToast(context, 'Nama item wajib diisi!'); return; }
    // ── Validasi multi-unit ──
    int isiPerBesar = 1;
    String unitKecilName = '';
    if (_multiUnit) {
      isiPerBesar = int.tryParse(_isiPerBesarCtrl.text.trim()) ?? 0;
      unitKecilName = _unitBesarCtrl.text.trim();
      if (isiPerBesar <= 1) {
        showAppToast(context, 'Isi per Satuan Besar harus > 1');
        return;
      }
      if (unitKecilName.isEmpty) {
        showAppToast(context, 'Nama Satuan Kecil wajib diisi (cth. Pcs)');
        return;
      }
    }
    setState(() => _saving = true);
    final state = context.read<AppState>();
    state.setSyncing(true);
    try {
      final id = widget.item?.id ?? _uuid.v4().replaceAll('-', '').substring(0, 12);
      final bigUnit = _showCustomUnit
          ? (_customUnitCtrl.text.trim().isEmpty ? 'pcs' : _customUnitCtrl.text.trim())
          : _selectedUnit;
      // Persist custom unit if new
      if (_showCustomUnit && _customUnitCtrl.text.trim().isNotEmpty) {
        await FirebaseService.addCustomUnit(_customUnitCtrl.text.trim());
      }
      // Konsep baru: dropdown = satuan besar (atau satu-satunya satuan)
      // Toggle "Pakai Satuan Kecil?" ON → unit = kecil, unitBesar = bigUnit
      // Toggle OFF → unit = bigUnit (satuan tunggal), unitBesar = ''
      final savedUnit = _multiUnit ? unitKecilName : bigUnit;
      final savedUnitBesar = _multiUnit ? bigUnit : '';
      final hargaBesar = _parseRp(_hargaCtrl);
      final hargaBesarMember = _parseRp(_hargaBesarMemberCtrl);
      final hargaEceran = _multiUnit ? _parseRp(_hargaEceranCtrl) : 0;
      final hargaEceranMember = _multiUnit ? _parseRp(_hargaEceranMemberCtrl) : 0;
      final newItem = ItemModel(
        id: id,
        nama: nama,
        qty: int.tryParse(_qtyCtrl.text) ?? 0,
        unit: savedUnit,
        min: int.tryParse(_minCtrl.text) ?? 5,
        emoji: _emojiCtrl.text.trim().isEmpty ? '🌿' : _emojiCtrl.text.trim(),
        katId: _katId,
        harga: hargaBesar,
        isiPerBesar: isiPerBesar,
        unitBesar: savedUnitBesar,
        hargaBesar: hargaBesar,
        hargaBesarMember: hargaBesarMember > 0 ? hargaBesarMember : hargaBesar,
        hargaEceran: hargaEceran,
        hargaEceranMember: hargaEceranMember > 0 ? hargaEceranMember : hargaEceran,
        dariGudang: widget.item?.dariGudang ?? false,
      );
      if (widget.isGudang) {
        await FirebaseService.saveItemGudang(newItem);
      } else {
        await FirebaseService.saveItem(newItem);
      }
      state.setSyncing(false);
      if (mounted) {
        _namaCtrl.clear(); _qtyCtrl.clear(); _customUnitCtrl.clear();
        _minCtrl.clear(); _emojiCtrl.clear(); _hargaCtrl.clear();
        _isiPerBesarCtrl.clear(); _unitBesarCtrl.clear();
        _hargaBesarMemberCtrl.clear(); _hargaEceranCtrl.clear(); _hargaEceranMemberCtrl.clear();
        Navigator.pop(context);
        showAppToast(context, widget.item != null ? '✅ Item berhasil diperbarui!' : '✅ Item berhasil ditambahkan!');
      }
    } catch (e) {
      state.setSyncing(false);
      if (mounted) {
        setState(() => _saving = false);
        showAppToast(context, 'Gagal menyimpan: $e');
      }
    }
  }

  Future<void> _hapus() async {
    if (widget.item == null || _saving) return;
    final ok = await showDialog<bool>(
      context: context,
      builder: (_) => AlertDialog(
        title: const Text('Hapus Item?'),
        content: const Text('Item ini akan dihapus permanen.'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context, false), child: const Text('Batal')),
          TextButton(onPressed: () => Navigator.pop(context, true), child: const Text('Hapus', style: TextStyle(color: AppColors.red))),
        ],
      ),
    );
    if (ok != true || !mounted) return;
    setState(() => _saving = true);
    final state = context.read<AppState>();
    state.setSyncing(true);
    try {
      if (widget.isGudang) {
        await FirebaseService.deleteItemGudang(widget.item!.id);
      } else {
        await FirebaseService.deleteItem(widget.item!.id);
      }
      state.setSyncing(false);
      if (mounted) { Navigator.pop(context); showAppToast(context, '✅ Item dihapus.'); }
    } catch (e) {
      state.setSyncing(false);
      if (mounted) {
        setState(() => _saving = false);
        showAppToast(context, 'Gagal menghapus: $e');
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final state = context.watch<AppState>();
    final kats = state.kats;
    return Padding(
      padding: EdgeInsets.fromLTRB(20, 20, 20, MediaQuery.of(context).viewInsets.bottom + 36),
      child: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const SheetHandle(),
            Text(widget.item != null ? 'Edit Item' : 'Tambah Item',
                style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w700)),
            const SizedBox(height: 18),
            AppTextField(label: 'Nama Item', controller: _namaCtrl, hint: 'cth. Jamu Sakit Gigi'),
            const SizedBox(height: 12),
            Row(children: [
              Expanded(child: AppTextField(
                label: _multiUnit && _unitBesarCtrl.text.trim().isNotEmpty
                    ? 'Jumlah Stok (${_unitBesarCtrl.text.trim()})'
                    : 'Jumlah Stok',
                controller: _qtyCtrl,
                keyboardType: TextInputType.number,
                hint: '0',
              )),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(_multiUnit ? 'Satuan Besar' : 'Satuan', style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w600, color: AppColors.text2)),
                    const SizedBox(height: 5),
                    Builder(builder: (context) {
                      final units = state.allUnits;
                      // Ensure selected unit is in the list
                      final isKnown = units.contains(_selectedUnit);
                      return DropdownButtonFormField<String>(
                        value: _showCustomUnit ? '__custom__' : (isKnown ? _selectedUnit : '__custom__'),
                        decoration: InputDecoration(
                          filled: true,
                          fillColor: AppColors.surface2,
                          border: OutlineInputBorder(borderRadius: BorderRadius.circular(10), borderSide: const BorderSide(color: AppColors.border, width: 1.5)),
                          enabledBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(10), borderSide: const BorderSide(color: AppColors.border, width: 1.5)),
                          contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
                        ),
                        isExpanded: true,
                        items: [
                          ...units.map((u) => DropdownMenuItem(value: u, child: Text(u))),
                          const DropdownMenuItem(value: '__custom__', child: Text('+ Tambah Satuan Lainnya', style: TextStyle(color: AppColors.primary, fontWeight: FontWeight.w600))),
                        ],
                        onChanged: (v) {
                          if (v == '__custom__') {
                            setState(() { _showCustomUnit = true; });
                          } else {
                            setState(() { _showCustomUnit = false; _selectedUnit = v ?? 'Pcs'; });
                          }
                        },
                      );
                    }),
                  ],
                ),
              ),
            ]),
            if (_showCustomUnit) ...[
              const SizedBox(height: 8),
              AppTextField(label: 'Nama Satuan Baru', controller: _customUnitCtrl, hint: 'cth. Sachet'),
            ],
            const SizedBox(height: 12),
            AppTextField(label: 'Stok Minimum', controller: _minCtrl, keyboardType: TextInputType.number, hint: '5'),
            const SizedBox(height: 16),

            // ── Toggle Multi-Unit ────────────────────────────────────────
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
              decoration: BoxDecoration(
                color: AppColors.surface2,
                borderRadius: BorderRadius.circular(10),
                border: Border.all(color: AppColors.border, width: 1.5),
              ),
              child: Row(
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Text('Pakai Satuan Kecil?',
                            style: TextStyle(fontSize: 13, fontWeight: FontWeight.w700)),
                        Text(
                          _multiUnit
                              ? 'Item bisa dijual per $_selectedUnit & per ${_unitBesarCtrl.text.isEmpty ? "Satuan Kecil" : _unitBesarCtrl.text} (Eceran)'
                              : 'Item hanya dijual per $_selectedUnit',
                          style: const TextStyle(fontSize: 11, color: AppColors.text3),
                        ),
                      ],
                    ),
                  ),
                  Switch(
                    value: _multiUnit,
                    activeColor: AppColors.primary,
                    onChanged: (v) => setState(() => _multiUnit = v),
                  ),
                ],
              ),
            ),

            // ── Multi-Unit Inputs ───────────────────────────────────────
            if (_multiUnit) ...[
              const SizedBox(height: 12),
              Row(children: [
                Expanded(
                  child: AppTextField(
                    label: 'Isi per Satuan Besar',
                    controller: _isiPerBesarCtrl,
                    keyboardType: TextInputType.number,
                    hint: 'cth. 10',
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: AppTextField(
                    label: 'Nama Satuan Kecil',
                    controller: _unitBesarCtrl,
                    hint: 'cth. Pcs',
                  ),
                ),
              ]),
              const SizedBox(height: 4),
              Text(
                '💡 Stok disimpan dalam ${_unitBesarCtrl.text.isEmpty ? "satuan kecil" : _unitBesarCtrl.text}. ${_isiPerBesarCtrl.text.isEmpty ? "" : "1 $_selectedUnit = ${_isiPerBesarCtrl.text} ${_unitBesarCtrl.text.isEmpty ? "satuan kecil" : _unitBesarCtrl.text}"}',
                style: const TextStyle(fontSize: 11, color: AppColors.text3, fontStyle: FontStyle.italic),
              ),
            ],

            // ── Harga Section ───────────────────────────────────────────
            const SizedBox(height: 16),
            Text(_multiUnit ? '💰 Harga (4 skema)' : '💰 Harga',
                style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w700, color: AppColors.text)),
            const SizedBox(height: 8),
            Row(children: [
              Expanded(
                child: AppTextField(
                  label: _multiUnit
                      ? 'Harga 1 $_selectedUnit (Normal)'
                      : 'Harga Jual Normal (Rp)',
                  controller: _hargaCtrl,
                  keyboardType: TextInputType.number,
                  hint: '0',
                  inputFormatters: [CurrencyInputFormatter()],
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: AppTextField(
                  label: _multiUnit
                      ? 'Harga 1 $_selectedUnit (Member)'
                      : 'Harga Member (Rp)',
                  controller: _hargaBesarMemberCtrl,
                  keyboardType: TextInputType.number,
                  hint: '0 (opsional)',
                  inputFormatters: [CurrencyInputFormatter()],
                ),
              ),
            ]),
            if (_multiUnit) ...[
              const SizedBox(height: 10),
              Row(children: [
                Expanded(
                  child: AppTextField(
                    label: 'Harga Eceran 1 ${_unitBesarCtrl.text.isEmpty ? "Satuan Kecil" : _unitBesarCtrl.text} (Normal)',
                    controller: _hargaEceranCtrl,
                    keyboardType: TextInputType.number,
                    hint: '0',
                    inputFormatters: [CurrencyInputFormatter()],
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: AppTextField(
                    label: 'Harga Eceran 1 ${_unitBesarCtrl.text.isEmpty ? "Satuan Kecil" : _unitBesarCtrl.text} (Member)',
                    controller: _hargaEceranMemberCtrl,
                    keyboardType: TextInputType.number,
                    hint: '0 (opsional)',
                    inputFormatters: [CurrencyInputFormatter()],
                  ),
                ),
              ]),
            ],
            const SizedBox(height: 12),
            Row(children: [
              Expanded(child: AppTextField(label: 'Emoji', controller: _emojiCtrl, hint: '🌿', maxLength: 4)),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text('Kategori', style: TextStyle(fontSize: 12, fontWeight: FontWeight.w600, color: AppColors.text2)),
                    const SizedBox(height: 5),
                    DropdownButtonFormField<String>(
                      value: _katId.isEmpty ? '' : _katId,
                      decoration: InputDecoration(
                        filled: true,
                        fillColor: AppColors.surface2,
                        border: OutlineInputBorder(borderRadius: BorderRadius.circular(10), borderSide: const BorderSide(color: AppColors.border, width: 1.5)),
                        enabledBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(10), borderSide: const BorderSide(color: AppColors.border, width: 1.5)),
                        contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
                      ),
                      items: [
                        const DropdownMenuItem(value: '', child: Text('-- Tanpa --')),
                        ...kats.map((k) => DropdownMenuItem(value: k.id, child: Text('${k.emoji} ${k.nama}'))),
                      ],
                      onChanged: (v) => setState(() => _katId = v ?? ''),
                    ),
                  ],
                ),
              ),
            ]),
            const SizedBox(height: 18),
            PrimaryButton(label: _saving ? 'Menyimpan...' : 'Simpan', onTap: _saving ? () {} : _save),
            if (widget.item != null) ...[
              const SizedBox(height: 8),
              PrimaryButton(label: 'Hapus Item', onTap: _saving ? () {} : _hapus, color: AppColors.red),
            ],
            const SizedBox(height: 8),
            PrimaryButton(label: 'Batal', onTap: () => Navigator.pop(context), color: AppColors.text2),
          ],
        ),
      ),
    );
  }
}

class _TambahStokModal extends StatefulWidget {
  final ItemModel item;
  final bool isGudang;
  const _TambahStokModal({required this.item, required this.isGudang});

  @override
  State<_TambahStokModal> createState() => _TambahStokModalState();
}

class _TambahStokModalState extends State<_TambahStokModal> {
  final _qtyCtrl = TextEditingController();
  bool _saving = false;
  bool _inputBesar = false;

  @override
  void initState() {
    super.initState();
    _qtyCtrl.addListener(() { if (mounted) setState(() {}); });
  }

  @override
  void dispose() { _qtyCtrl.dispose(); super.dispose(); }

  Future<void> _confirm() async {
    if (_saving) return;
    final inputQty = int.tryParse(_qtyCtrl.text) ?? 0;
    if (inputQty <= 0) { showAppToast(context, 'Masukkan jumlah yang valid!'); return; }

    final hasBigUnit = widget.item.hasBigUnit;
    final int qtyToAdd = hasBigUnit && _inputBesar
        ? inputQty * widget.item.isiPerBesar
        : inputQty;

    setState(() => _saving = true);
    final state = context.read<AppState>();
    state.setSyncing(true);
    try {
      if (widget.isGudang) {
        await FirebaseService.updateItemGudangQty(widget.item.id, widget.item.qty + qtyToAdd);
      } else {
        await FirebaseService.updateItemQty(widget.item.id, widget.item.qty + qtyToAdd);
      }
      state.setSyncing(false);
      if (mounted) {
        _qtyCtrl.clear();
        Navigator.pop(context);
        final unitLabel = hasBigUnit && _inputBesar ? widget.item.unitBesar : widget.item.unit;
        showAppToast(context, '✅ +$inputQty $unitLabel ditambahkan! (+$qtyToAdd ${widget.item.unit})');
      }
    } catch (e) {
      state.setSyncing(false);
      if (mounted) {
        setState(() => _saving = false);
        showAppToast(context, 'Gagal menambah stok: $e');
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final hasBigUnit = widget.item.hasBigUnit;
    final inputQty = int.tryParse(_qtyCtrl.text) ?? 0;
    final actualPcs = hasBigUnit && _inputBesar ? inputQty * widget.item.isiPerBesar : inputQty;

    return Padding(
      padding: EdgeInsets.fromLTRB(20, 20, 20, MediaQuery.of(context).viewInsets.bottom + 36),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const SheetHandle(),
          Text('Tambah Stok: ${widget.item.nama}',
              style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w700)),
          const SizedBox(height: 4),
          Text('Stok saat ini: ${widget.item.qtyDisplay}',
              style: const TextStyle(fontSize: 12, color: AppColors.text3)),
          const SizedBox(height: 18),
          if (hasBigUnit) ...[
            const Text('Masukkan dalam satuan:', style: TextStyle(fontSize: 12, fontWeight: FontWeight.w600, color: AppColors.text2)),
            const SizedBox(height: 8),
            Row(children: [
              Expanded(
                child: GestureDetector(
                  onTap: () => setState(() => _inputBesar = false),
                  child: Container(
                    padding: const EdgeInsets.symmetric(vertical: 10),
                    decoration: BoxDecoration(
                      color: !_inputBesar ? AppColors.primary : AppColors.surface2,
                      border: Border.all(color: !_inputBesar ? AppColors.primary : AppColors.border, width: 1.5),
                      borderRadius: BorderRadius.circular(8),
                    ),
                    child: Center(child: Text(widget.item.unit,
                        style: TextStyle(fontWeight: FontWeight.w700,
                            color: !_inputBesar ? Colors.white : AppColors.text2))),
                  ),
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: GestureDetector(
                  onTap: () => setState(() => _inputBesar = true),
                  child: Container(
                    padding: const EdgeInsets.symmetric(vertical: 10),
                    decoration: BoxDecoration(
                      color: _inputBesar ? AppColors.primary : AppColors.surface2,
                      border: Border.all(color: _inputBesar ? AppColors.primary : AppColors.border, width: 1.5),
                      borderRadius: BorderRadius.circular(8),
                    ),
                    child: Center(child: Text(widget.item.unitBesar,
                        style: TextStyle(fontWeight: FontWeight.w700,
                            color: _inputBesar ? Colors.white : AppColors.text2))),
                  ),
                ),
              ),
            ]),
            const SizedBox(height: 12),
          ],
          AppTextField(
            label: hasBigUnit
                ? 'Jumlah Ditambahkan (${_inputBesar ? widget.item.unitBesar : widget.item.unit})'
                : 'Jumlah Ditambahkan (${widget.item.unit})',
            controller: _qtyCtrl,
            keyboardType: TextInputType.number,
            hint: '0',
          ),
          if (hasBigUnit && _inputBesar && inputQty > 0) ...[
            const SizedBox(height: 6),
            Text(
              '= $actualPcs ${widget.item.unit}  ($inputQty × ${widget.item.isiPerBesar})',
              style: const TextStyle(fontSize: 12, color: AppColors.primary, fontWeight: FontWeight.w600, fontStyle: FontStyle.italic),
            ),
          ],
          const SizedBox(height: 18),
          PrimaryButton(label: _saving ? 'Menyimpan...' : 'Tambah Stok', onTap: _saving ? () {} : _confirm),
          const SizedBox(height: 8),
          PrimaryButton(label: 'Batal', onTap: _saving ? () {} : () => Navigator.pop(context), color: AppColors.text2),
        ],
      ),
    );
  }
}

class _KategoriModal extends StatefulWidget {
  final KategoriModel? kat;
  const _KategoriModal({this.kat});

  @override
  State<_KategoriModal> createState() => _KategoriModalState();
}

class _KategoriModalState extends State<_KategoriModal> {
  final _namaCtrl = TextEditingController();
  final _emojiCtrl = TextEditingController();
  bool _saving = false;

  @override
  void initState() {
    super.initState();
    if (widget.kat != null) {
      _namaCtrl.text = widget.kat!.nama;
      _emojiCtrl.text = widget.kat!.emoji;
    }
  }

  @override
  void dispose() { _namaCtrl.dispose(); _emojiCtrl.dispose(); super.dispose(); }

  Future<void> _save() async {
    if (_saving) return;
    final nama = _namaCtrl.text.trim();
    if (nama.isEmpty) { showAppToast(context, 'Nama wajib diisi!'); return; }
    setState(() => _saving = true);
    final state = context.read<AppState>();
    state.setSyncing(true);
    try {
      final id = widget.kat?.id ?? _uuid.v4().replaceAll('-', '').substring(0, 12);
      await FirebaseService.saveKategori(KategoriModel(id: id, nama: nama, emoji: _emojiCtrl.text.trim().isEmpty ? '📦' : _emojiCtrl.text.trim()));
      state.setSyncing(false);
      if (mounted) {
        _namaCtrl.clear();
        _emojiCtrl.clear();
        Navigator.pop(context);
        showAppToast(context, '✅ Kategori berhasil disimpan!');
      }
    } catch (e) {
      state.setSyncing(false);
      if (mounted) {
        setState(() => _saving = false);
        showAppToast(context, 'Gagal menyimpan: $e');
      }
    }
  }

  Future<void> _hapus() async {
    if (widget.kat == null || _saving) return;
    final ok = await showDialog<bool>(context: context, builder: (_) => AlertDialog(title: const Text('Hapus Kategori?'), actions: [TextButton(onPressed: () => Navigator.pop(context, false), child: const Text('Batal')), TextButton(onPressed: () => Navigator.pop(context, true), child: const Text('Hapus', style: TextStyle(color: AppColors.red)))]));
    if (ok != true || !mounted) return;
    setState(() => _saving = true);
    final state = context.read<AppState>();
    state.setSyncing(true);
    try {
      await FirebaseService.clearKatItems(widget.kat!.id, state.items);
      await FirebaseService.deleteKategori(widget.kat!.id);
      state.setSyncing(false);
      if (mounted) { Navigator.pop(context); showAppToast(context, '✅ Kategori dihapus.'); }
    } catch (e) {
      state.setSyncing(false);
      if (mounted) {
        setState(() => _saving = false);
        showAppToast(context, 'Gagal menghapus: $e');
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: EdgeInsets.fromLTRB(20, 20, 20, MediaQuery.of(context).viewInsets.bottom + 36),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const SheetHandle(),
          Text(widget.kat != null ? 'Edit Kategori' : 'Tambah Kategori', style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w700)),
          const SizedBox(height: 18),
          AppTextField(label: 'Nama Kategori', controller: _namaCtrl, hint: 'cth. Jamu Herbal'),
          const SizedBox(height: 12),
          AppTextField(label: 'Emoji', controller: _emojiCtrl, hint: '🌿', maxLength: 4),
          const SizedBox(height: 18),
          PrimaryButton(
            label: _saving ? 'Menyimpan...' : 'Simpan',
            onTap: _saving ? () {} : _save,
          ),
          if (widget.kat != null) ...[const SizedBox(height: 8), PrimaryButton(label: _saving ? 'Menghapus...' : 'Hapus Kategori', onTap: _saving ? () {} : _hapus, color: AppColors.red)],
          const SizedBox(height: 8),
          PrimaryButton(label: 'Batal', onTap: _saving ? () {} : () => Navigator.pop(context), color: AppColors.text2),
        ],
      ),
    );
  }
}
