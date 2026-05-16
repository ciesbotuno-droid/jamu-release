import 'dart:async';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:uuid/uuid.dart';
import 'package:intl/intl.dart';
import '../services/app_state.dart';
import '../services/firebase_service.dart';
import '../models/models.dart';
import '../utils/theme.dart';
import '../widgets/shared_widgets.dart';
import 'bluetooth_screen.dart';

const _uuidK = Uuid();
final _rupiah = NumberFormat('#,###', 'id_ID');

class KasirScreen extends StatefulWidget {
  const KasirScreen({super.key});
  @override
  State<KasirScreen> createState() => _KasirScreenState();
}

class _KasirScreenState extends State<KasirScreen> {
  int _tabIdx = 0;
  // Kasir cart — local state, separate from gudang cart
  final List<_KItem> _cart = [];
  String _search = '';
  String _catFilter = 'all';
  final _searchCtrl = TextEditingController();

  // ── Printer status ──
  bool _printerConnected = false;
  Timer? _printerPoll;

  @override
  void initState() {
    super.initState();
    _checkPrinter();
    _printerPoll = Timer.periodic(const Duration(seconds: 8), (_) => _checkPrinter());
  }

  @override
  void dispose() {
    _printerPoll?.cancel();
    _searchCtrl.dispose();
    super.dispose();
  }

  Future<void> _checkPrinter() async {
    final ok = await PrintService.isConnected;
    if (mounted && ok != _printerConnected) {
      setState(() => _printerConnected = ok);
    }
  }

  Future<void> _openPrinterSettings() async {
    await Navigator.of(context).push(
      MaterialPageRoute(builder: (_) => const BluetoothScreen()),
    );
    // Refresh status setelah balik dari settings
    if (mounted) _checkPrinter();
  }

  /// Tambah item ke cart. Jika item punya satuan besar, SELALU tampilkan picker
  /// agar user bisa beli campuran (misal 3 Kotak + 5 Pcs dari item yg sama).
  /// Jika unit yg dipilih sudah ada di cart → increment entry tersebut.
  Future<void> _addOrInc(ItemModel item) async {
    if (item.hasBigUnit) {
      final isEceran = await _pickUnit(item);
      if (isEceran == null) return;
      // Cek apakah unit yg dipilih sudah ada di cart
      final idx = _cart.indexWhere((c) => c.item.id == item.id && c.isEceran == isEceran);
      if (idx >= 0) {
        // Validasi: total qty dalam Pcs (semua entry untuk itemId ini) ≤ stok
        final totalAfter = _cart.fold<int>(0, (s, x) {
          if (x.item.id != item.id) return s;
          if (x.isEceran == isEceran) return s + ((x.qty + 1) * (x.isEceran ? 1 : (x.item.isiPerBesar > 0 ? x.item.isiPerBesar : 1)));
          return s + x.qtyInPcs;
        });
        if (totalAfter > item.qty) {
          if (mounted) showAppToast(context, 'Stok ${item.nama} tidak cukup');
          return;
        }
        setState(() => _cart[idx].qty++);
      } else {
        _addToCartInternal(item, isEceran: isEceran);
      }
    } else {
      // Single-unit
      final idx = _cart.indexWhere((c) => c.item.id == item.id);
      if (idx >= 0) {
        if (_cart[idx].qty < _cart[idx].maxQtyInUnit) {
          setState(() => _cart[idx].qty++);
        } else {
          if (mounted) showAppToast(context, 'Stok ${item.nama} tidak cukup');
        }
      } else {
        _addToCartInternal(item, isEceran: true);
      }
    }
  }

  void _addToCartInternal(ItemModel item, {required bool isEceran}) {
    final harga = item.hargaUntuk(isMember: false, isEceran: isEceran);
    setState(() {
      _cart.add(_KItem(
        item: item,
        qty: 1,
        isEceran: isEceran,
        harga: harga,
      ));
    });
  }

  Future<bool?> _pickUnit(ItemModel item) async {
    return showModalBottomSheet<bool>(
      context: context,
      backgroundColor: AppColors.surface,
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(20))),
      builder: (ctx) => Padding(
        padding: const EdgeInsets.fromLTRB(20, 20, 20, 36),
        child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
          const SheetHandle(),
          Row(children: [
            Text(item.emoji, style: const TextStyle(fontSize: 28)),
            const SizedBox(width: 10),
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(item.nama, style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w800)),
                Text('Stok: ${item.qtyDisplay}', style: const TextStyle(fontSize: 11, color: AppColors.text3)),
              ]),
            ),
          ]),
          const SizedBox(height: 16),
          const Text('Beli dalam satuan:', style: TextStyle(fontSize: 13, fontWeight: FontWeight.w600)),
          const SizedBox(height: 10),
          // Satuan Besar
          if (item.qty >= item.isiPerBesar)
            _UnitPickCard(
              title: '1 ${item.unitBesar}',
              subtitle: 'Isi ${item.isiPerBesar} ${item.unit}',
              hargaNormal: item.hargaBesar,
              hargaMember: item.hargaBesarMember,
              onTap: () => Navigator.pop(ctx, false),
            )
          else
            Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: AppColors.surface2,
                borderRadius: BorderRadius.circular(10),
                border: Border.all(color: AppColors.border, width: 1.5),
              ),
              child: Text('Stok kurang dari 1 ${item.unitBesar} — hanya bisa beli eceran',
                  style: const TextStyle(fontSize: 11, color: AppColors.text3, fontStyle: FontStyle.italic)),
            ),
          const SizedBox(height: 8),
          // Eceran
          _UnitPickCard(
            title: '1 ${item.unit} (Eceran)',
            subtitle: 'Per ${item.unit} satuan',
            hargaNormal: item.hargaEceran,
            hargaMember: item.hargaEceranMember,
            onTap: item.hargaEceran > 0 ? () => Navigator.pop(ctx, true) : null,
          ),
          if (item.hargaEceran <= 0) ...[
            const SizedBox(height: 4),
            const Text('⚠️ Harga eceran belum di-set untuk item ini',
                style: TextStyle(fontSize: 10, color: AppColors.red, fontStyle: FontStyle.italic)),
          ],
          const SizedBox(height: 14),
          PrimaryButton(label: 'Batal', onTap: () => Navigator.pop(ctx, null), color: AppColors.text2),
        ]),
      ),
    );
  }

  void _removeOrDec(String id, {bool? isEceran}) {
    final idx = isEceran == null
        ? _cart.indexWhere((c) => c.item.id == id)
        : _cart.indexWhere((c) => c.item.id == id && c.isEceran == isEceran);
    if (idx < 0) return;
    setState(() {
      if (_cart[idx].qty > 1) {
        _cart[idx].qty--;
      } else {
        _cart.removeAt(idx);
      }
    });
  }

  void _removeAll(String id) => setState(() => _cart.removeWhere((c) => c.item.id == id));

  int get _cartTotal => _cart.fold(0, (s, c) => s + c.subtotal);
  int get _cartCount => _cart.fold(0, (s, c) => s + c.qty);

  // Merged product list from toko + gudang (when enabled)
  // Returns _KProduct list with both toko and gudang qty for display
  List<_KProduct> _mergedProducts(AppState state) {
    final Map<String, _KProduct> map = {};

    // Build gudang qty lookup by name
    final gudangByName = <String, ItemModel>{};
    if (state.gudangEnabled) {
      for (final g in state.itemsGudang) {
        gudangByName[g.nama.toLowerCase().trim()] = g;
      }
    }

    for (final t in state.items) {
      // Saat gudangEnabled=false: skip item yang berasal dari gudang (dariGudang=true).
      if (!state.gudangEnabled && t.dariGudang) continue;
      final key = t.nama.toLowerCase().trim();
      final g = gudangByName[key];
      map[key] = _KProduct(item: t, tokoQty: t.qty, gudangQty: g?.qty ?? 0);
    }

    if (state.gudangEnabled) {
      for (final g in state.itemsGudang) {
        final key = g.nama.toLowerCase().trim();
        if (!map.containsKey(key)) {
          // Gudang-only item (not in toko yet)
          map[key] = _KProduct(item: g, tokoQty: 0, gudangQty: g.qty);
        }
      }
    }

    final list = map.values.toList();
    list.sort((a, b) => a.item.nama.compareTo(b.item.nama));
    return list;
  }

  @override
  Widget build(BuildContext context) {
    final state = context.watch<AppState>();
    return Scaffold(
      backgroundColor: AppColors.bg,
      bottomNavigationBar: BottomNavigationBar(
        currentIndex: _tabIdx,
        selectedItemColor: AppColors.primary,
        unselectedItemColor: AppColors.text3,
        backgroundColor: AppColors.surface,
        type: BottomNavigationBarType.fixed,
        onTap: (i) => setState(() => _tabIdx = i),
        items: const [
          BottomNavigationBarItem(icon: Icon(Icons.point_of_sale_outlined), label: 'Kasir'),
          BottomNavigationBarItem(icon: Icon(Icons.receipt_long_outlined), label: 'Riwayat'),
        ],
      ),
      body: _tabIdx == 0 ? _buildKasir(state) : _RiwayatKasirTab(),
    );
  }

  Widget _buildKasir(AppState state) {
    var products = _mergedProducts(state);
    if (_catFilter != 'all') products = products.where((p) => p.item.katId == _catFilter).toList();
    if (_search.isNotEmpty) {
      products = products.where((p) => p.item.nama.toLowerCase().contains(_search.toLowerCase())).toList();
    }

    return Scaffold(
      backgroundColor: AppColors.bg,
      floatingActionButton: _cart.isNotEmpty
          ? FloatingActionButton.extended(
              onPressed: () => _openCheckout(context, state),
              backgroundColor: AppColors.primary,
              icon: const Icon(Icons.shopping_cart_checkout, color: Colors.white),
              label: Row(children: [
                Text('Checkout · Rp ${_rupiah.format(_cartTotal)}',
                    style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w700)),
                const SizedBox(width: 8),
                Container(
                  width: 22, height: 22,
                  decoration: const BoxDecoration(color: AppColors.accent, shape: BoxShape.circle),
                  child: Center(child: Text('$_cartCount',
                      style: const TextStyle(fontSize: 11, fontWeight: FontWeight.w800, color: Colors.black))),
                ),
              ]),
            )
          : null,
      body: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(14, 14, 14, 110),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          // ── Summary Bar ─────────────────────────────────────────────────
          _buildSummaryBar(state),
          const SizedBox(height: 10),
          // ── Printer Status Badge ────────────────────────────────────────
          _PrinterBadge(
            connected: _printerConnected,
            onTap: _openPrinterSettings,
          ),
          const SizedBox(height: 10),
          // Search
          TextField(
            controller: _searchCtrl,
            onChanged: (v) => setState(() => _search = v),
            decoration: InputDecoration(
              hintText: '🔍 Cari produk...',
              hintStyle: const TextStyle(color: AppColors.text3, fontSize: 14),
              filled: true, fillColor: AppColors.surface,
              border: OutlineInputBorder(borderRadius: BorderRadius.circular(10), borderSide: const BorderSide(color: AppColors.border, width: 1.5)),
              enabledBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(10), borderSide: const BorderSide(color: AppColors.border, width: 1.5)),
              focusedBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(10), borderSide: const BorderSide(color: AppColors.primary, width: 1.5)),
              contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
            ),
          ),
          const SizedBox(height: 10),
          // Category filter
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: Row(children: [
              _KCatTab(label: '📦 Semua', active: _catFilter == 'all', onTap: () => setState(() => _catFilter = 'all')),
              ...state.kats.map((k) => _KCatTab(
                label: '${k.emoji} ${k.nama}',
                active: _catFilter == k.id,
                onTap: () => setState(() => _catFilter = k.id),
              )),
            ]),
          ),
          const SizedBox(height: 12),
          if (products.isEmpty)
            const Center(child: Padding(
              padding: EdgeInsets.all(40),
              child: Column(children: [
                Text('🛒', style: TextStyle(fontSize: 44)),
                SizedBox(height: 10),
                Text('Tidak ada produk', style: TextStyle(fontSize: 16, fontWeight: FontWeight.w700)),
                Text('Tambah produk di Daftar Stok', style: TextStyle(fontSize: 13, color: AppColors.text3)),
              ]),
            ))
          else
            GridView.builder(
              shrinkWrap: true,
              physics: const NeverScrollableScrollPhysics(),
              gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                crossAxisCount: 2,
                childAspectRatio: 0.75,
                mainAxisSpacing: 10,
                crossAxisSpacing: 10,
              ),
              itemCount: products.length,
              itemBuilder: (_, i) {
                final p = products[i];
                // Sum semua entry untuk item ini (Kotak + Pcs bisa berdampingan)
                final cartEntries = _cart.where((c) => c.item.id == p.item.id).toList();
                final inCart = cartEntries.isNotEmpty;
                final cartQtyTotal = cartEntries.fold<int>(0, (s, c) => s + c.qty);
                final out = p.tokoQty <= 0;
                return _KProductCard(
                  product: p,
                  inCart: inCart,
                  cartQty: cartQtyTotal,
                  gudangEnabled: state.gudangEnabled,
                  onTap: out ? null : () => _addOrInc(p.item),
                  onLongPress: inCart ? () => _removeOrDec(p.item.id) : null,
                  onInc: () => _addOrInc(p.item),
                  onDec: () => _removeOrDec(p.item.id),
                );
              },
            ),
        ]),
      ),
    );
  }

  void _openCheckout(BuildContext context, AppState state) {
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: AppColors.surface,
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(20))),
      builder: (ctx) => _CheckoutSheet(
        cart: _cart,
        state: state,
        onUpdate: () => setState(() {}),
        onDone: () {
          setState(() {
            _cart.clear();
            _tabIdx = 1;
            _search = '';
            _catFilter = 'all';
            _searchCtrl.clear();
          });
        },
      ),
    );
  }

  Widget _buildSummaryBar(AppState state) {
    final now = DateTime.now();
    final tgl = DateFormat('d MMM yyyy HH.mm.ss', 'id_ID').format(now);
    
    // Hitung omset dan transaksi
    final txList = state.transaksiHariIni;
    final int omset = state.pendapatanHariIni;
    final int txCount = txList.length;

    return Container(
      decoration: BoxDecoration(
        color: AppColors.primaryDark,
        borderRadius: BorderRadius.circular(14),
      ),
      child: Column(
        children: [
          // Top bar (Date)
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.end,
              children: [
                Text(tgl, style: const TextStyle(color: Colors.white, fontSize: 11, fontWeight: FontWeight.w600)),
              ],
            ),
          ),
          Container(
            padding: const EdgeInsets.symmetric(vertical: 14),
            decoration: const BoxDecoration(
              color: AppColors.primary,
              borderRadius: BorderRadius.only(
                bottomLeft: Radius.circular(14),
                bottomRight: Radius.circular(14),
              ),
            ),
            child: Row(
              children: [
                // Omset
                Expanded(
                  child: InkWell(
                    onTap: () => _showOmsetSheet(state),
                    child: Column(
                      children: [
                        Text('Rp ${_rupiah.format(omset)}', style: const TextStyle(color: Colors.white, fontSize: 16, fontWeight: FontWeight.w800)),
                        const SizedBox(height: 2),
                        Row(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            Text('Omzet Kasir ', style: TextStyle(color: Colors.white.withOpacity(0.8), fontSize: 11)),
                            Icon(Icons.play_arrow, color: Colors.white.withOpacity(0.8), size: 10),
                          ],
                        ),
                      ],
                    ),
                  ),
                ),
                Container(width: 1, height: 30, color: Colors.white.withOpacity(0.3)),
                // Transaksi
                Expanded(
                  child: Column(
                    children: [
                      Text('$txCount', style: const TextStyle(color: Colors.white, fontSize: 16, fontWeight: FontWeight.w800)),
                      const SizedBox(height: 2),
                      Text('Transaksi', style: TextStyle(color: Colors.white.withOpacity(0.8), fontSize: 11)),
                    ],
                  ),
                ),
                Container(width: 1, height: 30, color: Colors.white.withOpacity(0.3)),
                // Catat Pengeluaran
                Expanded(
                  child: InkWell(
                    onTap: () => _showTambahPengeluaran(state),
                    child: Column(
                      children: [
                        const Text('💸', style: TextStyle(fontSize: 16)),
                        const SizedBox(height: 2),
                        Row(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            Text('Catat Pengeluaran ', style: TextStyle(color: Colors.white.withOpacity(0.8), fontSize: 10)),
                            Icon(Icons.play_arrow, color: Colors.white.withOpacity(0.8), size: 10),
                          ],
                        ),
                      ],
                    ),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  void _showOmsetSheet(AppState state) {
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: AppColors.surface,
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(20))),
      builder: (ctx) => _OmsetSheet(state: state),
    );
  }

  void _showTambahPengeluaran(AppState state) {
    showDialog(
      context: context,
      builder: (ctx) => _TambahPengeluaranDialog(state: state),
    );
  }
}

// ── Checkout Sheet ─────────────────────────────────────────────────────────────

class _CheckoutSheet extends StatefulWidget {
  final List<_KItem> cart;
  final AppState state;
  final VoidCallback onDone;
  final VoidCallback onUpdate;
  const _CheckoutSheet({required this.cart, required this.state, required this.onDone, required this.onUpdate});

  @override
  State<_CheckoutSheet> createState() => _CheckoutSheetState();
}


class _SplitPay {
  String metode = 'tunai';
  final ctrl = TextEditingController();
  void dispose() => ctrl.dispose();
}

class _CheckoutSheetState extends State<_CheckoutSheet> {
  final List<_SplitPay> _splits = [_SplitPay()];
  String? _memberId;
  bool _saving = false;
  bool _done = false;
  bool _printing = false;
  TransaksiModel? _completedTx;
  int? _sisaHutangMember;

  bool _bayarHutang = false;
  bool _bayarFull = true;
  bool _pakaiDiskon = false;
  bool _bayarNanti = false;
  final _nominalCtrl = TextEditingController();
  final _diskonCtrl = TextEditingController();
  final Map<String, TextEditingController> _qtyCtrls = {};

  @override
  void initState() {
    super.initState();
    for (var c in widget.cart) {
      _qtyCtrls['${c.item.id}_${c.isEceran ? "e" : "b"}'] = TextEditingController(text: '${c.qty}');
    }
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) {
        setState(() {
          _splits[0].ctrl.text = '$_total';
        });
      }
    });
  }

  void _updateQty(_KItem c, int newQty) {
    if (newQty <= 0) {
      showDialog(
        context: context,
        builder: (ctx) => AlertDialog(
          title: const Text('Hapus Item'),
          content: Text('Hapus ${c.item.nama} dari keranjang?'),
          actions: [
            TextButton(onPressed: () {
              Navigator.pop(ctx);
              _qtyCtrls['${c.item.id}_${c.isEceran ? "e" : "b"}']?.text = '${c.qty}';
            }, child: const Text('Batal')),
            TextButton(onPressed: () {
              Navigator.pop(ctx);
              setState(() {
                widget.cart.remove(c);
                _qtyCtrls.remove('${c.item.id}_${c.isEceran ? "e" : "b"}')?.dispose();
                _splits[0].ctrl.text = '$_total';
              });
              widget.onUpdate();
              if (widget.cart.isEmpty) Navigator.pop(context);
            }, child: const Text('Hapus', style: TextStyle(color: Colors.red))),
          ],
        ),
      );
    } else {
      // Validasi total qty (semua entry cart untuk itemId ini, di-konversi ke Pcs) ≤ stok
      final totalDecIfApplied = widget.cart.fold<int>(0, (s, x) {
        if (x.item.id != c.item.id) return s;
        if (identical(x, c)) return s + (newQty * (x.isEceran ? 1 : (x.item.isiPerBesar > 0 ? x.item.isiPerBesar : 1)));
        return s + x.qtyInPcs;
      });
      if (totalDecIfApplied > c.item.qty) {
        showAppToast(context, 'Stok ${c.item.nama} tidak cukup (tersedia: ${c.item.qtyDisplay})');
        return;
      }
      setState(() {
        c.qty = newQty;
        _splits[0].ctrl.text = '$_total';
      });
      final k = '${c.item.id}_${c.isEceran ? "e" : "b"}';
      _qtyCtrls[k]?.text = '$newQty';
      _qtyCtrls[k]?.selection = TextSelection.collapsed(offset: '$newQty'.length);
      widget.onUpdate();
    }
  }

  int get _cartTotal => widget.cart.fold(0, (s, c) => s + c.subtotal);

  int get _nominalHutang {
    if (!_bayarHutang || _memberId == null) return 0;
    final m = widget.state.members.where((x) => x.id == _memberId).firstOrNull;
    if (m == null || m.totalHutang <= 0) return 0;
    if (_bayarFull) return m.totalHutang;
    final val = int.tryParse(_nominalCtrl.text.replaceAll(RegExp(r'[^0-9]'), '')) ?? 0;
    return val > m.totalHutang ? m.totalHutang : val;
  }

  int get _diskon => _pakaiDiskon
      ? (int.tryParse(_diskonCtrl.text.replaceAll(RegExp(r'[^0-9]'), '')) ?? 0).clamp(0, _cartTotal)
      : 0;

  int get _total => (_cartTotal + _nominalHutang - _diskon).clamp(0, 999999999);

  int get _totalBayarSekarang => _splits.fold(0, (sum, s) => sum + (int.tryParse(s.ctrl.text.replaceAll(RegExp(r'[^0-9]'), '')) ?? 0));
  int get _sisaHutangBaru => _total - _totalBayarSekarang;
  int get _kembalian => _totalBayarSekarang > _total ? _totalBayarSekarang - _total : 0;

  @override
  void dispose() {
    for (var ctrl in _qtyCtrls.values) { ctrl.dispose(); }
    _nominalCtrl.dispose();
    _diskonCtrl.dispose();
    for (var s in _splits) { s.dispose(); }
    super.dispose();
  }

  Future<void> _confirm() async {
    if (_saving) return;
    final sisa = _sisaHutangBaru;
    if (sisa > 0 && _memberId == null) {
      showAppToast(context, 'Pilih member dulu karena ada sisa tagihan yang masuk ke hutang!');
      return;
    }
    setState(() => _saving = true);
    final state = widget.state;

    final txId = _uuidK.v4().replaceAll('-', '').substring(0, 12);
    final now = DateTime.now().millisecondsSinceEpoch;
    MemberModel? member;
    if (_memberId != null) {
      member = state.members.where((m) => m.id == _memberId).firstOrNull;
    }

    final txItems = widget.cart.map((c) => TransaksiItemModel(
      itemId: c.item.id,
      nama: c.item.nama,
      emoji: c.item.emoji,
      unit: c.unitLabel,           // Pcs / Kotak (sesuai pilihan user)
      qty: c.qty,                   // qty dalam unit terpilih
      harga: c.harga,               // harga per unit terpilih (member-aware)
    )).toList();

    if (_bayarHutang && _nominalHutang > 0) {
      txItems.add(TransaksiItemModel(
        itemId: 'bayar_hutang',
        nama: 'Pembayaran Hutang',
        emoji: '💰',
        unit: '-',
        qty: 1,
        harga: _nominalHutang,
      ));
    }

    String metodes = _splits.where((s) => (int.tryParse(s.ctrl.text.replaceAll(RegExp(r'[^0-9]'), '')) ?? 0) > 0).map((s) => s.metode).toSet().join(', ');
    if (sisa > 0) {
       metodes = metodes.isEmpty ? 'hutang' : '$metodes, hutang';
    }
    if (metodes.isEmpty) metodes = 'tunai';

    int? sisaHutangTx;
    if (member != null) {
      final sisaBaru = sisa > 0 ? sisa : 0;
      sisaHutangTx = ((member.totalHutang - _nominalHutang) + sisaBaru).clamp(0, 999999999);
    }

    // ── Bayar Nanti (Pending) branch ────────────────────────────────────────
    if (_bayarNanti) {
      final pendingTx = TransaksiModel(
        id: txId,
        namaUser: state.user ?? '-',
        ts: now,
        items: txItems,
        total: _total,
        dibayar: 0,
        metodeBayar: 'pending',
        memberId: _memberId ?? '',
        namaMember: member?.nama ?? '',
        diskon: _diskon,
        status: 'pending',
      );

      state.setSyncing(true);
      try {
        final ok = await FirebaseService.checkConnection()
            .timeout(const Duration(seconds: 6), onTimeout: () => false);
        if (!ok) throw Exception('NoConnection');

        final Map<String, int> totalDecPerItem = {};
        for (final c in widget.cart) {
          totalDecPerItem.update(c.item.id, (v) => v + c.qtyInPcs, ifAbsent: () => c.qtyInPcs);
        }
        List<Map<String, dynamic>> tokoUpdates = [];
        for (final entry in totalDecPerItem.entries) {
          final tokoMatch = state.items.where((i) => i.id == entry.key).firstOrNull;
          if (tokoMatch != null) {
            tokoUpdates.add({
              'id': tokoMatch.id,
              'qty': (tokoMatch.qty - entry.value).clamp(0, 999999),
            });
          }
        }

        await FirebaseService.processCheckout(
          tx: pendingTx,
          tokoUpdates: tokoUpdates,
        ).timeout(const Duration(seconds: 5));

        if (mounted) {
          setState(() {
            _done = true;
            _saving = false;
            _completedTx = pendingTx;
          });
        }
      } catch (e) {
        if (mounted) {
          setState(() => _saving = false);
          final s = e.toString();
          if (s.contains('NoConnection') || s.contains('Timeout') || s.contains('TimeoutException')) {
            showAppToast(context, '⚠️ Koneksi Server Gagal — transaksi DIBATALKAN. Coba lagi saat online.');
          } else {
            showAppToast(context, 'Terjadi kesalahan. Coba lagi.\n${s.split('\n').first}');
          }
        }
      } finally {
        state.setSyncing(false);
      }
      return;
    }

    // ── Bayar Sekarang (normal) branch ───────────────────────────────────────
    HutangModel? hutangBaru;
    String hutangBaruId = '';
    if (sisa > 0 && member != null) {
      hutangBaruId = _uuidK.v4().replaceAll('-', '').substring(0, 12);
      hutangBaru = HutangModel(
        id: hutangBaruId,
        memberId: member.id,
        namaMember: member.nama,
        keterangan: 'Sisa transaksi kasir #${txId.substring(0, 6)}',
        jumlah: sisa,
        ts: now,
      );
    }

    final tx = TransaksiModel(
      id: txId,
      namaUser: state.user ?? '-',
      ts: now,
      items: txItems,
      total: _total,
      dibayar: _totalBayarSekarang,
      metodeBayar: metodes,
      memberId: _memberId ?? '',
      namaMember: member?.nama ?? '',
      sisaHutangMember: sisaHutangTx,
      diskon: _diskon,
      status: 'done',
      hutangBaruId: hutangBaruId,
    );

    // Write to Firebase
    state.setSyncing(true);
    try {
      // ── PRE-CHECK KONEKSI ─────────────────────────────────────────────
      // Firestore offline persistence akan queue write & flush saat online.
      // Kita cek ping dulu — jika gagal, tolak transaksi sebelum batch dibuat
      // agar tidak ada "ghost transaction" yang muncul belakangan.
      final ok = await FirebaseService.checkConnection()
          .timeout(const Duration(seconds: 6), onTimeout: () => false);
      if (!ok) {
        throw Exception('NoConnection');
      }

      // ── Decrement stok toko: SELALU dalam satuan terkecil (Pcs) ──
      // Beberapa cart item bisa share itemId (1 Kotak + 2 Pcs dari item yg sama)
      // → akumulasi dulu sebelum apply.
      final Map<String, int> totalDecPerItem = {};
      for (final c in widget.cart) {
        totalDecPerItem.update(c.item.id, (v) => v + c.qtyInPcs, ifAbsent: () => c.qtyInPcs);
      }
      List<Map<String, dynamic>> tokoUpdates = [];
      for (final entry in totalDecPerItem.entries) {
        final tokoMatch = state.items.where((i) => i.id == entry.key).firstOrNull;
        if (tokoMatch != null) {
          tokoUpdates.add({
            'id': tokoMatch.id,
            'qty': (tokoMatch.qty - entry.value).clamp(0, 999999),
          });
        }
      }

      List<Map<String, dynamic>> hutangBayarList = [];

      if (member != null) {
        // Kurangi hutang jika bayar
        if (_bayarHutang && _nominalHutang > 0) {
          final activeDebts = state.hutangList.where((h) => h.memberId == member!.id && !h.lunas).toList();
          activeDebts.sort((a, b) => a.ts.compareTo(b.ts)); // oldest first

          int remainingPayment = _nominalHutang;
          for (final debt in activeDebts) {
            if (remainingPayment <= 0) break;
            int payForThis = debt.sisaHutang < remainingPayment ? debt.sisaHutang : remainingPayment;
            bool newLunas = (debt.sisaHutang - payForThis) <= 0;

            hutangBayarList.add({
              'id': debt.id,
              'bayar': payForThis,
              'lunas': newLunas,
            });
            remainingPayment -= payForThis;
          }
        }
      }

      await FirebaseService.processCheckout(
        tx: tx,
        tokoUpdates: tokoUpdates,
        hutangBaru: hutangBaru,
        hutangBayarList: hutangBayarList,
      ).timeout(const Duration(seconds: 5));

      // Switch to success step on success
      if (mounted) {
        int? sisaHutang;
        if (member != null && (_bayarHutang && _nominalHutang > 0 || sisa > 0 || sisaHutangTx != null)) {
          sisaHutang = sisaHutangTx;
        }
        setState(() {
          _done = true;
          _saving = false;
          _completedTx = tx;
          _sisaHutangMember = sisaHutang;
        });
      }
    } catch (e) {
      if (mounted) {
        setState(() => _saving = false);
        final s = e.toString();
        if (s.contains('NoConnection') || s.contains('Timeout') || s.contains('TimeoutException')) {
          showAppToast(context, '⚠️ Koneksi Server Gagal — transaksi DIBATALKAN. Coba lagi saat online.');
        } else {
          showAppToast(context, 'Terjadi kesalahan. Coba lagi.\n${s.split('\n').first}');
        }
      }
    } finally {
      state.setSyncing(false);
    }
  }

  Future<void> _printStruk() async {
    if (_completedTx == null || _printing) return;
    setState(() => _printing = true);
    final ok = await PrintService.printStruk(tx: _completedTx!, sisaHutangMember: _sisaHutangMember);
    if (mounted) {
      showAppToast(context, ok ? '✅ Struk berhasil dicetak!' : '⚠️ Printer tidak terhubung. Buka Pengaturan Printer.');
    }
    if (mounted) setState(() => _printing = false);
  }

  @override
  Widget build(BuildContext context) {
    return _done ? _buildSuccess() : _buildCheckout();
  }

  Widget _buildSuccess() {
    final tx = _completedTx;
    final isBayarSebagian = tx?.isBayarSebagian ?? false;
    final hasBayarHutang  = _nominalHutang > 0;
    final diterima = _totalBayarSekarang;
    final kembalian = _kembalian;

    return Padding(
      padding: EdgeInsets.fromLTRB(20, 28, 20, MediaQuery.of(context).viewInsets.bottom + 36),
      child: SingleChildScrollView(
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          const SheetHandle(),
          const SizedBox(height: 8),
          Container(
            width: 60, height: 60,
            decoration: const BoxDecoration(color: Color(0xFFe8f5e9), shape: BoxShape.circle),
            child: const Center(child: Text('✅', style: TextStyle(fontSize: 28))),
          ),
          const SizedBox(height: 12),
          const Text('Transaksi Berhasil!', style: TextStyle(fontSize: 20, fontWeight: FontWeight.w800)),
          const SizedBox(height: 16),

          // ── Rincian Barang ───────────────────────────────────────────────────
          Container(
            width: double.infinity,
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: AppColors.surface2,
              borderRadius: BorderRadius.circular(14),
              border: Border.all(color: AppColors.border.withOpacity(0.5)),
            ),
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              const Text('Rincian Barang', style: TextStyle(fontSize: 11, fontWeight: FontWeight.w700, color: AppColors.text3)),
              const SizedBox(height: 8),
              Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
                const Text('Subtotal Barang', style: TextStyle(fontSize: 13, color: AppColors.text2)),
                Text('Rp ${_rupiah.format(_cartTotal)}',
                    style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w700)),
              ]),
              if (_diskon > 0) ...[
                const SizedBox(height: 6),
                Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
                  const Text('🏷️ Diskon', style: TextStyle(fontSize: 13, color: AppColors.green, fontWeight: FontWeight.w600)),
                  Text('- Rp ${_rupiah.format(_diskon)}',
                      style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w700, color: AppColors.green)),
                ]),
              ],
              const Padding(padding: EdgeInsets.symmetric(vertical: 10), child: Divider(height: 1)),
              Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
                Text(_diskon > 0 ? 'Total Setelah Diskon' : 'Total Barang',
                    style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w600, color: AppColors.text2)),
                Text('Rp ${_rupiah.format(_cartTotal - _diskon)}',
                    style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w700)),
              ]),
              const SizedBox(height: 6),
              Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
                const Text('Diterima dari Customer', style: TextStyle(fontSize: 13, fontWeight: FontWeight.w600)),
                Text('Rp ${_rupiah.format(diterima)}',
                    style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w800, color: AppColors.primary)),
              ]),
              if (kembalian > 0) ...[
                const SizedBox(height: 8),
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 9),
                  decoration: BoxDecoration(
                    color: AppColors.green.withOpacity(0.12),
                    borderRadius: BorderRadius.circular(8),
                    border: Border.all(color: AppColors.green.withOpacity(0.4)),
                  ),
                  child: Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
                    const Row(children: [
                      Text('💵', style: TextStyle(fontSize: 16)),
                      SizedBox(width: 6),
                      Text('KEMBALIAN', style: TextStyle(fontSize: 13, fontWeight: FontWeight.w800, color: AppColors.green, letterSpacing: 0.5)),
                    ]),
                    Text('Rp ${_rupiah.format(kembalian)}',
                        style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w900, color: AppColors.green)),
                  ]),
                ),
              ],
              if (isBayarSebagian) ...[
                const SizedBox(height: 8),
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 7),
                  decoration: BoxDecoration(
                    color: AppColors.orange.withOpacity(0.1),
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
                    const Text('⚠️ Sisa → Hutang Baru', style: TextStyle(fontSize: 12, fontWeight: FontWeight.w700, color: AppColors.orange)),
                    Text('Rp ${_rupiah.format(tx!.sisaTagihan)}',
                        style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w800, color: AppColors.orange)),
                  ]),
                ),
              ],
            ]),
          ),

          // ── Rincian Pelunasan Hutang (jika ada) ──────────────────────────────
          if (hasBayarHutang) ...[
            const SizedBox(height: 10),
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                color: AppColors.orange.withOpacity(0.06),
                borderRadius: BorderRadius.circular(14),
                border: Border.all(color: AppColors.orange.withOpacity(0.4)),
              ),
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                const Text('Pelunasan Hutang Lama', style: TextStyle(fontSize: 11, fontWeight: FontWeight.w700, color: AppColors.orange)),
                const SizedBox(height: 8),
                Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
                  const Text('Dibayarkan', style: TextStyle(fontSize: 13, color: AppColors.text2)),
                  Text('Rp ${_rupiah.format(_nominalHutang)}',
                      style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w800, color: AppColors.orange)),
                ]),
              ]),
            ),
          ],

          const SizedBox(height: 12),
          Text(tx?.metodeBayar ?? '-', style: const TextStyle(fontSize: 13, color: AppColors.text3)),
          if (tx?.namaMember.isNotEmpty == true) ...[
            const SizedBox(height: 4),
            Text('Member: ${tx!.namaMember}',
                style: const TextStyle(fontSize: 12, color: AppColors.orange, fontWeight: FontWeight.w600)),
          ],
          const SizedBox(height: 20),
          PrimaryButton(
            label: _printing ? '🖨️ Mencetak...' : '🖨️ Cetak Struk',
            onTap: _printing ? () {} : _printStruk,
            color: AppColors.text2,
          ),
          const SizedBox(height: 8),
          PrimaryButton(
            label: 'Selesai',
            onTap: () { Navigator.pop(context); widget.onDone(); },
          ),
        ]),
      ),
    );
  }

  Widget _buildCheckout() {
    final state = widget.state;
    final sisa = _sisaHutangBaru;
    final hasHutangDibayar = _bayarHutang && _nominalHutang > 0;

    return Padding(
      padding: EdgeInsets.fromLTRB(20, 20, 20, MediaQuery.of(context).viewInsets.bottom + 36),
      child: SingleChildScrollView(
        child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
          const SheetHandle(),
          const Text('🛒 Checkout', style: TextStyle(fontSize: 18, fontWeight: FontWeight.w700)),
          const SizedBox(height: 4),
          const Text('Ringkasan transaksi', style: TextStyle(fontSize: 12, color: AppColors.text3)),
          const SizedBox(height: 14),

          // ── Bagian 1: Daftar Barang ─────────────────────────────────────────
          ...widget.cart.map((c) => Padding(
            padding: const EdgeInsets.symmetric(vertical: 6),
            child: Row(children: [
              Text(c.item.emoji, style: const TextStyle(fontSize: 20)),
              const SizedBox(width: 8),
              Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(c.item.nama, style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 13)),
                Row(children: [
                  Text('Rp ${_rupiah.format(c.harga)} / ${c.unitLabel}',
                      style: const TextStyle(fontSize: 11, color: AppColors.text3)),
                  if (!c.isEceran && c.item.hasBigUnit) ...[
                    const SizedBox(width: 6),
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 1),
                      decoration: BoxDecoration(
                        color: AppColors.primaryLight.withOpacity(0.15),
                        borderRadius: BorderRadius.circular(4),
                      ),
                      child: Text('${c.item.unitBesar}',
                          style: const TextStyle(fontSize: 9, color: AppColors.primary, fontWeight: FontWeight.w700)),
                    ),
                  ],
                ]),
              ])),
              Row(children: [
                _KQtyBtn(label: '−', onTap: () => _updateQty(c, c.qty - 1)),
                Container(
                  width: 50,
                  margin: const EdgeInsets.symmetric(horizontal: 8),
                  child: TextField(
                    controller: _qtyCtrls['${c.item.id}_${c.isEceran ? "e" : "b"}'],
                    keyboardType: TextInputType.number,
                    textAlign: TextAlign.center,
                    style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w700),
                    decoration: InputDecoration(
                      isDense: true,
                      contentPadding: const EdgeInsets.symmetric(vertical: 6),
                      border: OutlineInputBorder(borderRadius: BorderRadius.circular(6), borderSide: const BorderSide(color: AppColors.border)),
                    ),
                    onSubmitted: (val) => _updateQty(c, int.tryParse(val) ?? c.qty),
                  ),
                ),
                _KQtyBtn(label: '＋', onTap: () => _updateQty(c, c.qty + 1)),
              ]),
              const SizedBox(width: 12),
              SizedBox(
                width: 75,
                child: Text('Rp ${_rupiah.format(c.subtotal)}',
                    textAlign: TextAlign.right,
                    style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 13, color: AppColors.primary)),
              ),
            ]),
          )),
          Divider(color: AppColors.border, height: 20),
          Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
            const Text('Subtotal Barang', style: TextStyle(fontSize: 14, fontWeight: FontWeight.w700)),
            Text('Rp ${_rupiah.format(_cartTotal)}',
                style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w800, color: AppColors.primary)),
          ]),

          // ── Diskon ─────────────────────────────────────────────────────────
          const SizedBox(height: 10),
          Container(
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: _pakaiDiskon ? AppColors.green.withOpacity(0.06) : AppColors.surface,
              border: Border.all(
                color: _pakaiDiskon ? AppColors.green.withOpacity(0.5) : AppColors.border,
                width: 1.5,
              ),
              borderRadius: BorderRadius.circular(12),
            ),
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Row(children: [
                SizedBox(
                  height: 24, width: 24,
                  child: Checkbox(
                    value: _pakaiDiskon,
                    activeColor: AppColors.green,
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(5)),
                    onChanged: (v) => setState(() {
                      _pakaiDiskon = v ?? false;
                      if (!_pakaiDiskon) _diskonCtrl.clear();
                      if (_splits.length == 1) _splits[0].ctrl.text = '$_total';
                    }),
                  ),
                ),
                const SizedBox(width: 10),
                const Text('🏷️ Pakai Diskon', style: TextStyle(fontSize: 13, fontWeight: FontWeight.w700)),
              ]),
              if (_pakaiDiskon) ...[
                const SizedBox(height: 10),
                TextField(
                  controller: _diskonCtrl,
                  keyboardType: TextInputType.number,
                  inputFormatters: [CurrencyInputFormatter()],
                  onTap: () => _diskonCtrl.selection = TextSelection(baseOffset: 0, extentOffset: _diskonCtrl.text.length),
                  onChanged: (_) => setState(() {
                    if (_splits.length == 1) _splits[0].ctrl.text = '$_total';
                  }),
                  decoration: InputDecoration(
                    prefixText: 'Rp ',
                    hintText: '0',
                    labelText: 'Jumlah Diskon',
                    isDense: true,
                    contentPadding: const EdgeInsets.symmetric(horizontal: 10, vertical: 12),
                    filled: true,
                    fillColor: AppColors.surface,
                    border: OutlineInputBorder(borderRadius: BorderRadius.circular(10), borderSide: const BorderSide(color: AppColors.border)),
                    focusedBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(10), borderSide: const BorderSide(color: AppColors.green, width: 1.5)),
                    enabledBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(10), borderSide: const BorderSide(color: AppColors.border)),
                  ),
                ),
                if (_diskon > 0) ...[
                  const SizedBox(height: 8),
                  Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
                    const Text('Setelah Diskon', style: TextStyle(fontSize: 13, fontWeight: FontWeight.w700, color: AppColors.green)),
                    Text('Rp ${_rupiah.format(_cartTotal - _diskon)}',
                        style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w800, color: AppColors.green)),
                  ]),
                ],
              ],
            ]),
          ),

          // ── Bagian 2: Member & Hutang ───────────────────────────────────────
          const SizedBox(height: 20),
          Container(
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              color: AppColors.surface,
              border: Border.all(color: AppColors.border, width: 1.5),
              borderRadius: BorderRadius.circular(12),
            ),
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              const Text('👤 Member', style: TextStyle(fontSize: 12, fontWeight: FontWeight.w700, color: AppColors.text3)),
              const SizedBox(height: 8),
              GestureDetector(
                onTap: () => _openMemberPicker(state),
                child: Container(
                  decoration: BoxDecoration(
                    color: AppColors.surface2,
                    border: Border.all(
                        color: sisa > 0 && _memberId == null ? AppColors.red : AppColors.border, width: 1.5),
                    borderRadius: BorderRadius.circular(10),
                  ),
                  padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
                  child: Row(children: [
                    Expanded(child: Builder(builder: (_) {
                      if (_memberId == null) {
                        return Text(
                          sisa > 0 ? '⚠️ Wajib pilih member' : 'Pilih member (Opsional)',
                          style: TextStyle(fontSize: 14, color: sisa > 0 ? AppColors.red : AppColors.text3),
                        );
                      }
                      final m = state.members.where((m) => m.id == _memberId).firstOrNull;
                      return Text(
                        m?.nama ?? '-- Pilih member --',
                        style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w700),
                      );
                    })),
                    const Icon(Icons.search, color: AppColors.text3, size: 18),
                  ]),
                ),
              ),
              ..._buildMemberDebtSection(state),
            ]),
          ),

          // ── Bagian 3: Pembayaran Barang ─────────────────────────────────────
          const SizedBox(height: 16),
          Container(
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              color: AppColors.surface,
              border: Border.all(color: AppColors.border, width: 1.5),
              borderRadius: BorderRadius.circular(12),
            ),
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
                const Text('💵 Pembayaran Barang', style: TextStyle(fontSize: 12, fontWeight: FontWeight.w700, color: AppColors.text3)),
                Text('Total: Rp ${_rupiah.format(_cartTotal)}',
                    style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w600, color: AppColors.text2)),
              ]),
              const SizedBox(height: 10),
              ..._splits.asMap().entries.map((e) {
                int i = e.key;
                var s = e.value;
                return Padding(
                  padding: const EdgeInsets.only(bottom: 8),
                  child: Row(children: [
                    Expanded(
                      flex: 2,
                      child: Container(
                        decoration: BoxDecoration(
                          color: AppColors.surface2,
                          border: Border.all(color: AppColors.border, width: 1.5),
                          borderRadius: BorderRadius.circular(10),
                        ),
                        padding: const EdgeInsets.symmetric(horizontal: 10),
                        child: DropdownButton<String>(
                          value: s.metode,
                          isExpanded: true,
                          underline: const SizedBox(),
                          items: const [
                            DropdownMenuItem(value: 'tunai', child: Text('💵 Tunai')),
                            DropdownMenuItem(value: 'transfer', child: Text('🏦 Transfer')),
                          ],
                          onChanged: (v) => setState(() => s.metode = v ?? 'tunai'),
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      flex: 3,
                      child: TextField(
                        controller: s.ctrl,
                        keyboardType: TextInputType.number,
                        inputFormatters: [CurrencyInputFormatter()],
                        onTap: () {
                          s.ctrl.selection = TextSelection(
                            baseOffset: 0,
                            extentOffset: s.ctrl.text.length,
                          );
                        },
                        onChanged: (val) {
                          setState(() {});
                          if (_splits.length > 1 && i == 0) {
                            int p1 = int.tryParse(_splits[0].ctrl.text.replaceAll(RegExp(r'[^0-9]'), '')) ?? 0;
                            int rem = _total - p1;
                            _splits[1].ctrl.text = rem > 0 ? rem.toString() : '0';
                          }
                        },
                        decoration: InputDecoration(
                          prefixText: 'Rp ',
                          isDense: true,
                          contentPadding: const EdgeInsets.symmetric(horizontal: 10, vertical: 12),
                          filled: true,
                          fillColor: AppColors.surface,
                          border: OutlineInputBorder(borderRadius: BorderRadius.circular(10), borderSide: const BorderSide(color: AppColors.border)),
                          focusedBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(10), borderSide: const BorderSide(color: AppColors.primary)),
                        ),
                      ),
                    ),
                    if (_splits.length > 1) ...[
                      const SizedBox(width: 8),
                      GestureDetector(
                        onTap: () => setState(() => _splits.removeAt(i)),
                        child: const Icon(Icons.delete_outline, color: AppColors.red, size: 24),
                      ),
                    ],
                  ]),
                );
              }),
              if (_splits.length < 2)
                GestureDetector(
                  onTap: () {
                    final firstMetode = _splits.isNotEmpty ? _splits[0].metode : 'tunai';
                    final newSplit = _SplitPay();
                    newSplit.metode = firstMetode == 'tunai' ? 'transfer' : 'tunai';
                    setState(() => _splits.add(newSplit));
                  },
                  child: const Padding(
                    padding: EdgeInsets.symmetric(vertical: 2),
                    child: Text('+ Tambah Metode Pembayaran',
                        style: TextStyle(color: AppColors.primary, fontWeight: FontWeight.w700, fontSize: 13)),
                  ),
                ),
              // Kembalian barang
              if (_kembalian > 0) ...[
                const SizedBox(height: 10),
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 9),
                  decoration: BoxDecoration(
                    color: AppColors.green.withOpacity(0.1),
                    border: Border.all(color: AppColors.green, width: 1.5),
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
                    const Row(children: [
                      Icon(Icons.check_circle_outline, color: AppColors.green, size: 18),
                      SizedBox(width: 6),
                      Text('Kembalian', style: TextStyle(color: AppColors.green, fontWeight: FontWeight.w700, fontSize: 13)),
                    ]),
                    Text('Rp ${_rupiah.format(_kembalian)}',
                        style: const TextStyle(color: AppColors.green, fontWeight: FontWeight.w900, fontSize: 15)),
                  ]),
                ),
              ],
              // Sisa belanja → hutang baru
              if (sisa > 0 && !hasHutangDibayar) ...[
                const SizedBox(height: 10),
                Container(
                  padding: const EdgeInsets.all(10),
                  decoration: BoxDecoration(
                    color: AppColors.orange.withOpacity(0.1),
                    border: Border.all(color: AppColors.orange, width: 1.5),
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: Row(children: [
                    const Icon(Icons.info_outline, color: AppColors.orange, size: 18),
                    const SizedBox(width: 8),
                    Expanded(child: Text(
                      'Sisa Rp ${_rupiah.format(sisa)} akan masuk Hutang Member.',
                      style: const TextStyle(color: AppColors.orange, fontWeight: FontWeight.w600, fontSize: 12),
                    )),
                  ]),
                ),
              ],
              if (sisa > 0 && hasHutangDibayar) ...[
                const SizedBox(height: 10),
                Container(
                  padding: const EdgeInsets.all(10),
                  decoration: BoxDecoration(
                    color: AppColors.orange.withOpacity(0.1),
                    border: Border.all(color: AppColors.orange, width: 1.5),
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: Row(children: [
                    const Icon(Icons.info_outline, color: AppColors.orange, size: 18),
                    const SizedBox(width: 8),
                    Expanded(child: Text(
                      'Sisa Rp ${_rupiah.format(sisa)} (barang+hutang) masuk Hutang Member.',
                      style: const TextStyle(color: AppColors.orange, fontWeight: FontWeight.w600, fontSize: 12),
                    )),
                  ]),
                ),
              ],
            ]),
          ),

          // ── Bagian 4: Pelunasan Hutang Lama ────────────────────────────────
          // (hanya muncul jika section hutang di member debt section diaktifkan)
          if (hasHutangDibayar) ...[
            const SizedBox(height: 10),
            Container(
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(
                color: AppColors.orange.withOpacity(0.06),
                border: Border.all(color: AppColors.orange.withOpacity(0.5), width: 1.5),
                borderRadius: BorderRadius.circular(12),
              ),
              child: Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
                const Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text('📝 Pelunasan Hutang Lama', style: TextStyle(fontSize: 12, fontWeight: FontWeight.w700, color: AppColors.orange)),
                  SizedBox(height: 2),
                  Text('Sudah termasuk dalam total pembayaran', style: TextStyle(fontSize: 11, color: AppColors.text3)),
                ]),
                Text('Rp ${_rupiah.format(_nominalHutang)}',
                    style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w800, color: AppColors.orange)),
              ]),
            ),
          ],

          // ── Total Keseluruhan ───────────────────────────────────────────────
          if (hasHutangDibayar) ...[
            const SizedBox(height: 12),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
              decoration: BoxDecoration(
                color: AppColors.primary.withOpacity(0.07),
                border: Border.all(color: AppColors.primary.withOpacity(0.3), width: 1.5),
                borderRadius: BorderRadius.circular(10),
              ),
              child: Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
                const Text('Total Semua', style: TextStyle(fontSize: 14, fontWeight: FontWeight.w700)),
                Text('Rp ${_rupiah.format(_total)}',
                    style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w900, color: AppColors.primary)),
              ]),
            ),
          ],

          // ── Toggle Bayar Nanti ──────────────────────────────────────────────
          const SizedBox(height: 16),
          Container(
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: _bayarNanti ? AppColors.orange.withOpacity(0.06) : AppColors.surface,
              border: Border.all(
                color: _bayarNanti ? AppColors.orange : AppColors.border,
                width: 1.5,
              ),
              borderRadius: BorderRadius.circular(12),
            ),
            child: Row(children: [
              SizedBox(
                height: 24,
                width: 24,
                child: Checkbox(
                  value: _bayarNanti,
                  activeColor: AppColors.orange,
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(5)),
                  onChanged: (v) => setState(() => _bayarNanti = v ?? false),
                ),
              ),
              const SizedBox(width: 10),
              const Expanded(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text('Bayar Nanti (Pending)',
                      style: TextStyle(fontSize: 13, fontWeight: FontWeight.w700)),
                  Text(
                    'Stok langsung dikurangi, bayar dilakukan nanti melalui Riwayat',
                    style: TextStyle(fontSize: 10, color: AppColors.text3),
                  ),
                ]),
              ),
            ]),
          ),

          const SizedBox(height: 20),
          PrimaryButton(
              label: _saving
                  ? 'Memproses...'
                  : _bayarNanti
                      ? '💾 Simpan (Bayar Nanti)'
                      : '✅ Konfirmasi Transaksi',
              onTap: _saving ? () {} : _confirm),
          const SizedBox(height: 8),
          PrimaryButton(label: 'Batal', onTap: () => Navigator.pop(context), color: AppColors.text2),
        ]),
      ),
    );
  }

  Future<void> _openMemberPicker(AppState state) async {
    String search = '';
    final result = await showModalBottomSheet<String?>(
      context: context,
      isScrollControlled: true,
      backgroundColor: AppColors.surface,
      shape: const RoundedRectangleBorder(
          borderRadius: BorderRadius.vertical(top: Radius.circular(20))),
      builder: (ctx) => StatefulBuilder(
        builder: (ctx2, setS) {
          final filtered = search.isEmpty
              ? state.members
              : state.members
                  .where((m) => m.nama.toLowerCase().contains(search.toLowerCase()))
                  .toList();
          return Padding(
            padding: EdgeInsets.fromLTRB(
                20, 16, 20, MediaQuery.of(ctx2).viewInsets.bottom + 24),
            child: SizedBox(
              height: MediaQuery.of(ctx2).size.height * 0.6,
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                const SheetHandle(),
                const Text('Pilih Member',
                    style: TextStyle(fontSize: 16, fontWeight: FontWeight.w700)),
                const SizedBox(height: 12),
                TextField(
                  autofocus: true,
                  onChanged: (v) => setS(() => search = v),
                  decoration: InputDecoration(
                    hintText: '🔍 Cari nama member...',
                    hintStyle: const TextStyle(color: AppColors.text3, fontSize: 14),
                    filled: true,
                    fillColor: AppColors.surface2,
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
                ),
                const SizedBox(height: 6),
                Expanded(
                  child: ListView(children: [
                    ListTile(
                      title: const Text('— Tanpa Member —',
                          style: TextStyle(color: AppColors.text3, fontStyle: FontStyle.italic)),
                      onTap: () => Navigator.pop(ctx2, '__none__'),
                    ),
                    ...filtered.map((m) => ListTile(
                          title: Text(m.nama,
                              style: const TextStyle(fontWeight: FontWeight.w600)),
                          subtitle: m.totalHutang > 0
                              ? Text('Hutang: Rp ${_rupiah.format(m.totalHutang)}',
                                  style: const TextStyle(color: AppColors.orange, fontSize: 12))
                              : null,
                          onTap: () => Navigator.pop(ctx2, m.id),
                        )),
                  ]),
                ),
              ]),
            ),
          );
        },
      ),
    );

    if (result == null) return;
    setState(() {
      _memberId = result == '__none__' ? null : result;
      _bayarHutang = false;
      _nominalCtrl.clear();
      final isMember = _memberId != null;
      for (final c in widget.cart) {
        c.recomputePrice(isMember: isMember);
      }
      if (_splits.length == 1) {
        _splits[0].ctrl.text = '$_total';
      }
      widget.onUpdate();
    });
  }

  List<Widget> _buildMemberDebtSection(AppState state) {
    if (_memberId == null) return [];
    final m = state.members.where((x) => x.id == _memberId).firstOrNull;
    if (m == null) return [];

    final hasHutang = m.totalHutang > 0;

    return [
      const SizedBox(height: 10),
      // ── Sisa hutang — selalu tampil ────────────────────────────────────────
      Container(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
        decoration: BoxDecoration(
          color: hasHutang ? AppColors.orange.withOpacity(0.08) : AppColors.green.withOpacity(0.08),
          borderRadius: BorderRadius.circular(10),
          border: Border.all(
            color: hasHutang ? AppColors.orange.withOpacity(0.6) : AppColors.green.withOpacity(0.6),
            width: 1.5,
          ),
        ),
        child: Row(children: [
          Icon(
            hasHutang ? Icons.account_balance_wallet_outlined : Icons.check_circle_outline,
            color: hasHutang ? AppColors.orange : AppColors.green,
            size: 18,
          ),
          const SizedBox(width: 8),
          Expanded(child: Text(
            hasHutang
                ? 'Sisa hutang ${m.nama}: Rp ${_rupiah.format(m.totalHutang)}'
                : '${m.nama} tidak memiliki hutang',
            style: TextStyle(
              fontSize: 13,
              fontWeight: FontWeight.w700,
              color: hasHutang ? AppColors.orange : AppColors.green,
            ),
          )),
        ]),
      ),

      // ── Opsi bayar hutang (hanya jika ada hutang) ──────────────────────────
      if (hasHutang) ...[
        const SizedBox(height: 10),
        Container(
          padding: const EdgeInsets.all(12),
          decoration: BoxDecoration(
            color: AppColors.orange.withOpacity(0.06),
            borderRadius: BorderRadius.circular(10),
            border: Border.all(color: AppColors.orange.withOpacity(0.4), width: 1.5),
          ),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            const Text('Bayar Hutang Sekarang?',
                style: TextStyle(fontSize: 11, fontWeight: FontWeight.w700, color: AppColors.text3)),
            const SizedBox(height: 8),
            Row(children: [
              SizedBox(
                height: 24, width: 24,
                child: Checkbox(
                  value: _bayarHutang,
                  activeColor: AppColors.orange,
                  onChanged: (v) => setState(() {
                    _bayarHutang = v ?? false;
                    if (!_bayarHutang) _nominalCtrl.clear();
                    if (_splits.length == 1) _splits[0].ctrl.text = '$_total';
                  }),
                ),
              ),
              const SizedBox(width: 8),
              Expanded(child: Text(
                'Lunasi hutang Rp ${_rupiah.format(m.totalHutang)}',
                style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 13),
              )),
            ]),
            if (_bayarHutang) ...[
              const SizedBox(height: 10),
              Row(children: [
                SizedBox(height: 24, width: 24,
                  child: Radio<bool>(
                    value: true, groupValue: _bayarFull,
                    activeColor: AppColors.orange,
                    onChanged: (v) => setState(() {
                      _bayarFull = true;
                      if (_splits.length == 1) _splits[0].ctrl.text = '$_total';
                    }),
                  ),
                ),
                const SizedBox(width: 4),
                Text('Full  Rp ${_rupiah.format(m.totalHutang)}',
                    style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w600)),
                const SizedBox(width: 16),
                SizedBox(height: 24, width: 24,
                  child: Radio<bool>(
                    value: false, groupValue: _bayarFull,
                    activeColor: AppColors.orange,
                    onChanged: (v) => setState(() {
                      _bayarFull = false;
                      if (_splits.length == 1) _splits[0].ctrl.text = '$_total';
                    }),
                  ),
                ),
                const SizedBox(width: 4),
                const Text('Sebagian', style: TextStyle(fontSize: 13, fontWeight: FontWeight.w600)),
              ]),
              if (!_bayarFull) ...[
                const SizedBox(height: 8),
                TextField(
                  controller: _nominalCtrl,
                  keyboardType: TextInputType.number,
                  inputFormatters: [CurrencyInputFormatter()],
                  onChanged: (_) => setState(() {
                    if (_splits.length == 1) _splits[0].ctrl.text = '$_total';
                  }),
                  style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w600),
                  decoration: InputDecoration(
                    hintText: 'Masukkan nominal hutang yang dibayar',
                    prefixText: 'Rp ',
                    isDense: true,
                    contentPadding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
                    filled: true,
                    fillColor: AppColors.surface,
                    border: OutlineInputBorder(borderRadius: BorderRadius.circular(8), borderSide: const BorderSide(color: AppColors.border)),
                    focusedBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(8), borderSide: const BorderSide(color: AppColors.orange)),
                  ),
                ),
              ],
            ],
          ]),
        ),
      ],
    ];
  }
}

// ── Omset Sheet ───────────────────────────────────────────────────────────────

class _OmsetSheet extends StatelessWidget {
  final AppState state;
  const _OmsetSheet({required this.state});

  @override
  Widget build(BuildContext context) {
    final now = DateTime.now();
    final tglFormat = DateFormat('EEEE, d MMMM yyyy', 'id_ID').format(now);
    
    // Hanya transaksi done dan bukan retur untuk breakdown
    final txList = state.transaksiHariIni.where((t) => t.isDone && !t.isRetur).toList();
    final int totalOmset = state.pendapatanHariIni;

    // Hitung per metode
    int totalCash = 0;
    int txCash = 0;
    int totalTransfer = 0;
    int txTransfer = 0;

    for (var tx in txList) {
      if (tx.metodeBayar.toLowerCase().contains('tunai')) {
        totalCash += tx.dibayar;
        txCash++;
      }
      if (tx.metodeBayar.toLowerCase().contains('transfer')) {
        totalTransfer += tx.dibayar;
        txTransfer++;
      }
    }
    
    final int totalPengeluaran = state.totalPengeluaranHariIni;
    final bool hasPengeluaran = totalPengeluaran > 0;
    final int sisaBersih = totalOmset - totalPengeluaran;

    // Proporsi (hanya jika tidak ada pengeluaran, sesuai gambar)
    double cashProp = totalOmset > 0 ? totalCash / totalOmset : 0.0;
    double transferProp = totalOmset > 0 ? totalTransfer / totalOmset : 0.0;

    return Padding(
      padding: EdgeInsets.fromLTRB(20, 20, 20, MediaQuery.of(context).viewInsets.bottom + 36),
      child: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const SheetHandle(),
            const Row(
              children: [
                Text('💰 ', style: TextStyle(fontSize: 20)),
                Text('Omzet Kasir Hari Ini', style: TextStyle(fontSize: 18, fontWeight: FontWeight.w700)),
              ],
            ),
            const SizedBox(height: 6),
            Row(
              children: [
                const Icon(Icons.calendar_today, size: 12, color: AppColors.text3),
                const SizedBox(width: 6),
                Text(tglFormat, style: const TextStyle(fontSize: 12, color: AppColors.text3)),
              ],
            ),
            const SizedBox(height: 16),
            
            // Total Omset Card
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 20),
              decoration: BoxDecoration(
                color: AppColors.primaryDark,
                borderRadius: BorderRadius.circular(12),
              ),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  const Text('Total Omzet Kasir', style: TextStyle(color: Colors.white, fontSize: 13)),
                  Text('Rp ${_rupiah.format(totalOmset)}', style: const TextStyle(color: Colors.white, fontSize: 22, fontWeight: FontWeight.w800)),
                ],
              ),
            ),
            const SizedBox(height: 12),
            
            // Breakdown Cards
            Row(
              children: [
                Expanded(
                  child: Container(
                    padding: const EdgeInsets.symmetric(vertical: 16),
                    decoration: BoxDecoration(
                      color: const Color(0xFFf0fdf4),
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(color: const Color(0xFFbbf7d0)),
                    ),
                    child: Column(
                      children: [
                        const Text('💵', style: TextStyle(fontSize: 24)),
                        const SizedBox(height: 4),
                        const Text('Cash', style: TextStyle(fontSize: 12, color: AppColors.text3)),
                        const SizedBox(height: 4),
                        Text('Rp ${_rupiah.format(totalCash)}', style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w800, color: AppColors.green)),
                        if (hasPengeluaran) ...[
                          Text('- pengeluaran Rp ${_rupiah.format(totalPengeluaran)}', style: const TextStyle(fontSize: 9, color: AppColors.text3)),
                        ],
                        const SizedBox(height: 4),
                        Text('$txCash transaksi', style: const TextStyle(fontSize: 10, color: AppColors.text3)),
                      ],
                    ),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Container(
                    padding: const EdgeInsets.symmetric(vertical: 16),
                    decoration: BoxDecoration(
                      color: const Color(0xFFeff6ff),
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(color: const Color(0xFFbfdbfe)),
                    ),
                    child: Column(
                      children: [
                        const Text('📱', style: TextStyle(fontSize: 24)),
                        const SizedBox(height: 4),
                        const Text('Transfer', style: TextStyle(fontSize: 12, color: AppColors.text3)),
                        const SizedBox(height: 4),
                        Text('Rp ${_rupiah.format(totalTransfer)}', style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w800, color: Colors.blue)),
                        if (hasPengeluaran) ...[
                          const SizedBox(height: 13), // balance the layout
                        ],
                        const SizedBox(height: 4),
                        Text('$txTransfer transaksi', style: const TextStyle(fontSize: 10, color: AppColors.text3)),
                      ],
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 16),
            
            if (!hasPengeluaran) ...[
              const Text('Proporsi Pembayaran', style: TextStyle(fontSize: 13, fontWeight: FontWeight.w700, color: AppColors.text2)),
              const SizedBox(height: 8),
              ClipRRect(
                borderRadius: BorderRadius.circular(10),
                child: SizedBox(
                  height: 12,
                  child: Row(
                    children: [
                      if (cashProp > 0) Expanded(flex: (cashProp * 100).toInt(), child: Container(color: AppColors.green)),
                      if (transferProp > 0) Expanded(flex: (transferProp * 100).toInt(), child: Container(color: Colors.blue)),
                      if (totalOmset == 0) Expanded(child: Container(color: AppColors.border)),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 6),
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Row(children: [
                    const Icon(Icons.square, size: 10, color: AppColors.green),
                    const SizedBox(width: 4),
                    Text('Cash ${(cashProp * 100).toStringAsFixed(0)}%', style: const TextStyle(fontSize: 10, color: AppColors.green)),
                  ]),
                  Row(children: [
                    const Icon(Icons.square, size: 10, color: Colors.blue),
                    const SizedBox(width: 4),
                    Text('Transfer ${(transferProp * 100).toStringAsFixed(0)}%', style: const TextStyle(fontSize: 10, color: Colors.blue)),
                  ]),
                ],
              ),
            ] else ...[
              Container(
                padding: const EdgeInsets.all(16),
                decoration: BoxDecoration(
                  color: AppColors.surface,
                  border: Border.all(color: AppColors.border, width: 1.5),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Column(
                  children: [
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        const Text('Total Omzet', style: TextStyle(fontSize: 13, color: AppColors.text2)),
                        Text('Rp ${_rupiah.format(totalOmset)}', style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w600)),
                      ],
                    ),
                    const SizedBox(height: 8),
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        const Text('- Pengeluaran (Cash)', style: TextStyle(fontSize: 13, color: AppColors.red)),
                        Text('- Rp ${_rupiah.format(totalPengeluaran)}', style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w600, color: AppColors.red)),
                      ],
                    ),
                    const Padding(
                      padding: EdgeInsets.symmetric(vertical: 10),
                      child: Divider(height: 1),
                    ),
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        const Text('Total setelah pengeluaran', style: TextStyle(fontSize: 14, fontWeight: FontWeight.w700)),
                        Text('Rp ${_rupiah.format(sisaBersih)}', style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w800, color: AppColors.primary)),
                      ],
                    ),
                  ],
                ),
              ),
            ],
            
            const SizedBox(height: 20),
            const Text('Riwayat Transaksi Hari Ini', style: TextStyle(fontSize: 13, fontWeight: FontWeight.w700, color: AppColors.text2)),
            const SizedBox(height: 12),
            
            if (txList.isEmpty)
              const Center(
                child: Padding(
                  padding: EdgeInsets.symmetric(vertical: 20),
                  child: Text('Belum ada transaksi kasir hari ini', style: TextStyle(color: AppColors.text3, fontSize: 13)),
                ),
              )
            else
              ListView.builder(
                shrinkWrap: true,
                physics: const NeverScrollableScrollPhysics(),
                itemCount: txList.length,
                itemBuilder: (ctx, i) {
                  final tx = txList[i];
                  final time = DateFormat('HH.mm', 'id_ID').format(tx.dateTime);
                  final firstItem = tx.items.isNotEmpty ? tx.items.first : null;
                  final title = firstItem != null ? '${firstItem.nama} ×${firstItem.qty}' : 'Transaksi';
                  
                  return Container(
                    margin: const EdgeInsets.only(bottom: 8),
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(
                      color: AppColors.surface,
                      borderRadius: BorderRadius.circular(10),
                      border: Border.all(color: AppColors.surface3),
                    ),
                    child: Row(
                      children: [
                        Container(
                          width: 32, height: 32,
                          decoration: BoxDecoration(color: AppColors.surface2, borderRadius: BorderRadius.circular(8)),
                          child: const Center(child: Text('📱', style: TextStyle(fontSize: 16))),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(title, style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 13)),
                              const SizedBox(height: 2),
                              Text('$time · #${tx.id.substring(0,4)} · ${tx.namaUser}', style: const TextStyle(fontSize: 10, color: AppColors.text3)),
                            ],
                          ),
                        ),
                        Text('Rp ${_rupiah.format(tx.total)}', style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 14, color: AppColors.primary)),
                      ],
                    ),
                  );
                },
              ),
              
            const SizedBox(height: 16),
            PrimaryButton(
              label: 'Tutup',
              onTap: () => Navigator.pop(context),
            ),
          ],
        ),
      ),
    );
  }
}

// ── Tambah Pengeluaran Dialog ─────────────────────────────────────────────────

class _TambahPengeluaranDialog extends StatefulWidget {
  final AppState state;
  const _TambahPengeluaranDialog({required this.state});

  @override
  State<_TambahPengeluaranDialog> createState() => _TambahPengeluaranDialogState();
}

class _TambahPengeluaranDialogState extends State<_TambahPengeluaranDialog> {
  final _ketCtrl = TextEditingController();
  final _jumCtrl = TextEditingController();
  bool _saving = false;

  @override
  void dispose() {
    _ketCtrl.dispose();
    _jumCtrl.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    final ket = _ketCtrl.text.trim();
    final jumStr = _jumCtrl.text.replaceAll(RegExp(r'[^0-9]'), '');
    final jum = int.tryParse(jumStr) ?? 0;

    if (ket.isEmpty) {
      showAppToast(context, 'Keterangan tidak boleh kosong');
      return;
    }
    if (jum <= 0) {
      showAppToast(context, 'Jumlah pengeluaran tidak valid');
      return;
    }

    setState(() => _saving = true);
    
    final pId = const Uuid().v4().replaceAll('-', '').substring(0, 12);
    final p = PengeluaranModel(
      id: pId,
      keterangan: ket,
      jumlah: jum,
      namaUser: widget.state.user ?? 'User',
      ts: DateTime.now().millisecondsSinceEpoch,
    );

    try {
      await FirebaseService.savePengeluaran(p);
      if (mounted) {
        showAppToast(context, '✅ Pengeluaran berhasil dicatat');
        Navigator.pop(context);
      }
    } catch (e) {
      if (mounted) {
        showAppToast(context, 'Terjadi kesalahan: $e');
        setState(() => _saving = false);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return Dialog(
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
      backgroundColor: AppColors.surface,
      insetPadding: const EdgeInsets.symmetric(horizontal: 20),
      child: Padding(
        padding: const EdgeInsets.all(20),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Center(
              child: Container(
                width: 36, height: 4,
                margin: const EdgeInsets.only(bottom: 16),
                decoration: const BoxDecoration(color: AppColors.border, borderRadius: BorderRadius.all(Radius.circular(2))),
              ),
            ),
            const Row(
              children: [
                Text('💸 ', style: TextStyle(fontSize: 18)),
                Text('Tambah Pengeluaran', style: TextStyle(fontSize: 16, fontWeight: FontWeight.w700)),
              ],
            ),
            const SizedBox(height: 20),
            
            const Text('Keterangan', style: TextStyle(fontSize: 12, fontWeight: FontWeight.w600, color: AppColors.text2)),
            const SizedBox(height: 6),
            TextField(
              controller: _ketCtrl,
              decoration: InputDecoration(
                hintText: 'Contoh: Beli gas, plastik...',
                hintStyle: const TextStyle(color: AppColors.text3, fontSize: 13),
                filled: true,
                fillColor: AppColors.surface2,
                border: OutlineInputBorder(borderRadius: BorderRadius.circular(10), borderSide: const BorderSide(color: AppColors.border, width: 1.5)),
                enabledBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(10), borderSide: const BorderSide(color: AppColors.border, width: 1.5)),
                focusedBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(10), borderSide: const BorderSide(color: AppColors.primary, width: 1.5)),
                contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
              ),
            ),
            const SizedBox(height: 16),
            
            const Text('Jumlah (Rp)', style: TextStyle(fontSize: 12, fontWeight: FontWeight.w600, color: AppColors.text2)),
            const SizedBox(height: 6),
            TextField(
              controller: _jumCtrl,
              keyboardType: TextInputType.number,
              inputFormatters: [CurrencyInputFormatter()],
              decoration: InputDecoration(
                hintText: '0',
                hintStyle: const TextStyle(color: AppColors.text3, fontSize: 13),
                filled: true,
                fillColor: AppColors.surface2,
                border: OutlineInputBorder(borderRadius: BorderRadius.circular(10), borderSide: const BorderSide(color: AppColors.border, width: 1.5)),
                enabledBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(10), borderSide: const BorderSide(color: AppColors.border, width: 1.5)),
                focusedBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(10), borderSide: const BorderSide(color: AppColors.primary, width: 1.5)),
                contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
              ),
            ),
            const SizedBox(height: 24),
            
            Row(
              mainAxisAlignment: MainAxisAlignment.end,
              children: [
                TextButton(
                  onPressed: _saving ? null : () => Navigator.pop(context),
                  style: TextButton.styleFrom(
                    backgroundColor: AppColors.surface2,
                    foregroundColor: AppColors.text2,
                    padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 12),
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                  ),
                  child: const Text('Batal', style: TextStyle(fontWeight: FontWeight.w600)),
                ),
                const SizedBox(width: 12),
                ElevatedButton(
                  onPressed: _saving ? null : _save,
                  style: ElevatedButton.styleFrom(
                    backgroundColor: AppColors.primary,
                    foregroundColor: Colors.white,
                    padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 12),
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                    elevation: 0,
                  ),
                  child: _saving 
                      ? const SizedBox(width: 16, height: 16, child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white))
                      : const Text('Simpan', style: TextStyle(fontWeight: FontWeight.w700)),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

// ── Riwayat Kasir Tab ─────────────────────────────────────────────────────────

class _RiwayatKasirTab extends StatefulWidget {
  @override
  State<_RiwayatKasirTab> createState() => _RiwayatKasirTabState();
}

class _RiwayatKasirTabState extends State<_RiwayatKasirTab> {
  String _calType = 'today';
  int _calYear = DateTime.now().year;
  int _calMonth = DateTime.now().month;
  final Set<String> _expanded = {};

  String _toDs(int ts) {
    final d = DateTime.fromMillisecondsSinceEpoch(ts);
    return '${d.year}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';
  }

  List<TransaksiModel> _filtered(List<TransaksiModel> all, String? user, String role) {
    final now = DateTime.now();
    final todayStr = _toDs(now.millisecondsSinceEpoch);
    var list = all;
    if (role == 'karyawan' && user != null) list = list.where((t) => t.namaUser == user).toList();
    if (_calType == 'today') return list.where((t) => _toDs(t.ts) == todayStr).toList();
    if (_calType == 'month') {
      final prefix = '$_calYear-${_calMonth.toString().padLeft(2, '0')}';
      return list.where((t) => _toDs(t.ts).startsWith(prefix)).toList();
    }
    if (_calType == 'year') return list.where((t) => _toDs(t.ts).startsWith('$_calYear')).toList();
    return list.where((t) => _toDs(t.ts) == todayStr).toList();
  }

  Future<void> _batalTransaksi(BuildContext context, AppState state, TransaksiModel tx) async {
    final reason = await showDialog<String>(
      context: context,
      builder: (ctx) => _BatalDialog(),
    );
    if (reason == null || reason.isEmpty) return;

    // Build stockRestores
    final stockRestores = <Map<String, dynamic>>[];
    for (final item in tx.items) {
      if (item.itemId.isEmpty || item.itemId == 'bayar_hutang') continue;
      final stokItem = state.items.where((i) => i.id == item.itemId).firstOrNull;
      if (stokItem == null) continue;
      int qtyInPcs = item.qty;
      if (stokItem.hasBigUnit && item.unit == stokItem.unitBesar) {
        qtyInPcs = item.qty * (stokItem.isiPerBesar > 0 ? stokItem.isiPerBesar : 1);
      }
      stockRestores.add({'id': item.itemId, 'qty': qtyInPcs});
    }

    try {
      await FirebaseService.cancelTransaksi(
        txId: tx.id,
        reason: reason,
        stockRestores: stockRestores,
        hutangBaruId: tx.hutangBaruId.isNotEmpty ? tx.hutangBaruId : null,
      );
      if (mounted) showAppToast(context, 'Transaksi berhasil dibatalkan');
    } catch (e) {
      if (mounted) showAppToast(context, 'Gagal membatalkan: $e');
    }
  }

  void _openFinalizePending(BuildContext context, AppState state, TransaksiModel tx) {
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: AppColors.surface,
      shape: const RoundedRectangleBorder(
          borderRadius: BorderRadius.vertical(top: Radius.circular(20))),
      builder: (ctx) => _FinalizePendingSheet(tx: tx, state: state),
    );
  }

  void _openRetur(BuildContext context, AppState state, TransaksiModel tx) {
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: AppColors.surface,
      shape: const RoundedRectangleBorder(
          borderRadius: BorderRadius.vertical(top: Radius.circular(20))),
      builder: (ctx) => _ReturSheet(tx: tx, state: state),
    );
  }

  @override
  Widget build(BuildContext context) {
    final state = context.watch<AppState>();
    final role = state.role ?? 'karyawan';
    final list = _filtered(state.transaksi, state.user, role);
    final totalPendapatan = list.where((t) => t.isDone && !t.isRetur).fold(0, (s, t) => s + t.dibayar)
        - list.where((t) => t.isDone && t.isRetur).fold(0, (s, t) => s + t.total);

    return SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(14, 14, 14, 90),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        const Text('Riwayat Kasir', style: TextStyle(fontSize: 20, fontWeight: FontWeight.w700)),
        const Text('Rekap transaksi penjualan', style: TextStyle(fontSize: 12, color: AppColors.text3)),
        const SizedBox(height: 12),
        // Date filter — owner only
        if (role == 'owner') _buildDateFilter()
        else Container(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 7),
          decoration: BoxDecoration(color: AppColors.primary, borderRadius: BorderRadius.circular(20)),
          child: const Text('Hari Ini', style: TextStyle(fontSize: 12, fontWeight: FontWeight.w700, color: Colors.white)),
        ),
        const SizedBox(height: 12),
        // Stats
        Row(children: [
          Expanded(child: _KStatCard('${list.length}', 'Transaksi')),
          const SizedBox(width: 8),
          Expanded(child: _KStatCard('Rp ${_rupiah.format(totalPendapatan)}', 'Pendapatan')),
        ]),
        const SizedBox(height: 12),
        if (list.isEmpty)
          const Center(child: Padding(
            padding: EdgeInsets.all(40),
            child: Column(children: [
              Icon(Icons.receipt_long, size: 52, color: AppColors.text3),
              SizedBox(height: 10),
              Text('Belum ada transaksi', style: TextStyle(fontSize: 16, color: AppColors.text3)),
            ]),
          ))
        else
          ...list.map((tx) {
            final d = DateTime.fromMillisecondsSinceEpoch(tx.ts);
            final tgl = DateFormat('d MMM yyyy, HH:mm', 'id_ID').format(d);
            final isOpen = _expanded.contains(tx.id);
            // Zero-Error Data Rule: gunakan isBayarSebagian (dibayar < total), bukan metodeBayar string
            final isHutang = tx.isBayarSebagian && tx.isDone;
            final isCancelled = tx.isCancelled;
            final isPending = tx.isPending;
            final isRetur = tx.isRetur;
            return Container(
              margin: const EdgeInsets.only(bottom: 8),
              decoration: BoxDecoration(
                color: isCancelled ? AppColors.surface2 : AppColors.surface,
                border: Border.all(
                  color: isCancelled
                      ? AppColors.border
                      : isPending
                          ? AppColors.orange
                          : AppColors.border,
                  width: 1.5,
                ),
                borderRadius: BorderRadius.circular(10),
              ),
              child: Column(children: [
                InkWell(
                  onTap: () => setState(() { if (isOpen) _expanded.remove(tx.id); else _expanded.add(tx.id); }),
                  borderRadius: BorderRadius.circular(10),
                  child: Padding(
                    padding: const EdgeInsets.all(14),
                    child: Row(children: [
                      CircleAvatar(
                        radius: 18,
                        backgroundColor: isCancelled ? AppColors.text3 : AppColors.primaryLight,
                        child: Text(tx.namaUser[0].toUpperCase(),
                            style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w700)),
                      ),
                      const SizedBox(width: 10),
                      Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                        Text(tx.namaUser,
                            style: TextStyle(
                                fontSize: 13,
                                fontWeight: FontWeight.w700,
                                color: isCancelled ? AppColors.text3 : AppColors.text)),
                        Text(tgl, style: const TextStyle(fontSize: 11, color: AppColors.text3)),
                        if (isHutang && tx.namaMember.isNotEmpty)
                          Text('Hutang: ${tx.namaMember}',
                              style: const TextStyle(fontSize: 11, color: AppColors.orange, fontWeight: FontWeight.w600)),
                        if (isPending && tx.namaMember.isNotEmpty)
                          Text('Member: ${tx.namaMember}',
                              style: const TextStyle(fontSize: 11, color: AppColors.orange, fontWeight: FontWeight.w600)),
                      ])),
                      Column(crossAxisAlignment: CrossAxisAlignment.end, children: [
                        Text('Rp ${_rupiah.format(tx.total)}',
                            style: TextStyle(
                                fontSize: 13,
                                fontWeight: FontWeight.w800,
                                color: isCancelled
                                    ? AppColors.text3
                                    : isHutang && tx.dibayar < tx.total
                                        ? AppColors.orange
                                        : AppColors.primary)),
                        Row(children: [
                          if (isPending)
                            Container(
                              margin: const EdgeInsets.only(right: 4),
                              padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 1),
                              decoration: BoxDecoration(
                                color: const Color(0xFFfff8e1),
                                border: Border.all(color: AppColors.orange, width: 1),
                                borderRadius: BorderRadius.circular(4),
                              ),
                              child: const Text('PENDING',
                                  style: TextStyle(fontSize: 8, fontWeight: FontWeight.w800, color: AppColors.orange)),
                            ),
                          if (isCancelled)
                            Container(
                              margin: const EdgeInsets.only(right: 4),
                              padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 1),
                              decoration: BoxDecoration(
                                color: AppColors.surface3,
                                border: Border.all(color: AppColors.text3, width: 1),
                                borderRadius: BorderRadius.circular(4),
                              ),
                              child: const Text('BATAL',
                                  style: TextStyle(fontSize: 8, fontWeight: FontWeight.w800, color: AppColors.text3)),
                            ),
                          if (isRetur)
                            Container(
                              margin: const EdgeInsets.only(right: 4),
                              padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 1),
                              decoration: BoxDecoration(
                                color: const Color(0xFFfce4ec),
                                border: Border.all(color: AppColors.red, width: 1),
                                borderRadius: BorderRadius.circular(4),
                              ),
                              child: const Text('RETUR', style: TextStyle(fontSize: 8, fontWeight: FontWeight.w800, color: AppColors.red)),
                            ),
                          if (!isPending && !isCancelled && !isRetur && tx.isBayarSebagian)
                            Container(
                              margin: const EdgeInsets.only(right: 4),
                              padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 1),
                              decoration: BoxDecoration(
                                color: const Color(0xFFfff3e0),
                                border: Border.all(color: AppColors.orange, width: 1),
                                borderRadius: BorderRadius.circular(4),
                              ),
                              child: const Text('BAYAR SEBAGIAN',
                                  style: TextStyle(fontSize: 8, fontWeight: FontWeight.w800, color: AppColors.orange)),
                            ),
                          Text(isOpen ? '▲' : '▼',
                              style: TextStyle(
                                  fontSize: 10,
                                  color: isCancelled ? AppColors.text3 : AppColors.primary)),
                        ]),
                      ]),
                    ]),
                  ),
                ),
                if (isOpen)
                  Padding(
                    padding: const EdgeInsets.fromLTRB(14, 0, 14, 12),
                    child: Column(children: [
                      Divider(color: AppColors.border, height: 1),
                      const SizedBox(height: 4),
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          const Text('Detail Item', style: TextStyle(fontSize: 12, fontWeight: FontWeight.w600, color: AppColors.text2)),
                          if (!isCancelled && !isPending)
                            GestureDetector(
                              onTap: () async {
                                int? sisa = tx.sisaHutangMember;
                                if (sisa == null && tx.memberId.isNotEmpty) {
                                  final m = state.members.where((x) => x.id == tx.memberId).firstOrNull;
                                  if (m != null && m.totalHutang > 0) sisa = m.totalHutang;
                                }
                                final ok = await PrintService.printStruk(tx: tx, sisaHutangMember: sisa);
                                if (mounted) showAppToast(context, ok ? 'Struk dicetak' : 'Gagal mencetak');
                              },
                              child: Container(
                                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                                decoration: BoxDecoration(
                                    color: AppColors.primaryLight.withOpacity(0.15),
                                    borderRadius: BorderRadius.circular(6)),
                                child: const Row(children: [
                                  Icon(Icons.print, size: 14, color: AppColors.primary),
                                  SizedBox(width: 4),
                                  Text('Cetak Struk',
                                      style: TextStyle(fontSize: 11, fontWeight: FontWeight.w700, color: AppColors.primary)),
                                ]),
                              ),
                            ),
                        ],
                      ),
                      const SizedBox(height: 8),
                      ...tx.items.map((item) => Padding(
                        padding: const EdgeInsets.symmetric(vertical: 5),
                        child: Row(children: [
                          Text(item.emoji,
                              style: TextStyle(
                                  fontSize: 16,
                                  color: isCancelled ? AppColors.text3 : null)),
                          const SizedBox(width: 8),
                          Expanded(
                              child: Text('${item.nama} x${item.qty}',
                                  style: TextStyle(
                                      fontSize: 13,
                                      fontWeight: FontWeight.w600,
                                      color: isCancelled ? AppColors.text3 : AppColors.text))),
                          Text('Rp ${_rupiah.format(item.subtotal)}',
                              style: TextStyle(
                                  fontSize: 13,
                                  fontWeight: FontWeight.w700,
                                  color: isCancelled ? AppColors.text3 : AppColors.primary)),
                        ]),
                      )),
                      // ── Status Pembayaran (Format Consistency: selalu tampil) ──
                      const Divider(height: 16, thickness: 0.5),
                      Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
                        const Text('Total Tagihan', style: TextStyle(fontSize: 12, color: AppColors.text3)),
                        Text('Rp ${_rupiah.format(tx.total)}',
                            style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w700, color: AppColors.text)),
                      ]),
                      if (!isPending) ...[
                        const SizedBox(height: 4),
                        Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
                          const Text('Dibayar', style: TextStyle(fontSize: 12, color: AppColors.text3)),
                          Text('Rp ${_rupiah.format(tx.dibayar)}',
                              style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w700, color: AppColors.primary)),
                        ]),
                      ],
                      if (tx.isBayarSebagian && tx.isDone) ...[
                        const SizedBox(height: 4),
                        Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
                          const Text('Sisa Hutang',
                              style: TextStyle(fontSize: 12, color: AppColors.orange, fontWeight: FontWeight.w600)),
                          Text('Rp ${_rupiah.format(tx.sisaTagihan)}',
                              style: const TextStyle(
                                  fontSize: 12, fontWeight: FontWeight.w800, color: AppColors.orange)),
                        ]),
                      ],
                      const SizedBox(height: 6),
                      Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
                        const Text('Status', style: TextStyle(fontSize: 12, color: AppColors.text3)),
                        Container(
                          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                          decoration: BoxDecoration(
                            color: isCancelled
                                ? AppColors.text3.withOpacity(0.1)
                                : isPending
                                    ? AppColors.orange.withOpacity(0.1)
                                    : tx.isBayarSebagian
                                        ? AppColors.orange.withOpacity(0.1)
                                        : AppColors.green.withOpacity(0.1),
                            borderRadius: BorderRadius.circular(6),
                          ),
                          child: Text(
                            isCancelled
                                ? 'Dibatalkan'
                                : isPending
                                    ? 'Menunggu Bayar'
                                    : tx.statusBayar,
                            style: TextStyle(
                                fontSize: 11,
                                fontWeight: FontWeight.w800,
                                color: isCancelled
                                    ? AppColors.text3
                                    : isPending
                                        ? AppColors.orange
                                        : tx.isBayarSebagian
                                            ? AppColors.orange
                                            : AppColors.green),
                          ),
                        ),
                      ]),
                      if (isCancelled && tx.cancelReason.isNotEmpty) ...[
                        const SizedBox(height: 6),
                        Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                          const Text('Alasan: ',
                              style: TextStyle(fontSize: 11, color: AppColors.text3)),
                          Expanded(
                            child: Text(tx.cancelReason,
                                style: const TextStyle(fontSize: 11, color: AppColors.text3,
                                    fontStyle: FontStyle.italic)),
                          ),
                        ]),
                      ],
                      // ── Action Buttons ──────────────────────────────────────
                      if (isPending || (!isCancelled && !isRetur && role == 'owner') || (tx.isDone && !isRetur && role == 'owner')) ...[
                        const SizedBox(height: 12),
                        const Divider(height: 1),
                        const SizedBox(height: 8),
                        Row(children: [
                          if (isPending) ...[
                            Expanded(
                              child: ElevatedButton(
                                style: ElevatedButton.styleFrom(
                                  backgroundColor: AppColors.primary,
                                  foregroundColor: Colors.white,
                                  padding: const EdgeInsets.symmetric(vertical: 10),
                                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
                                  elevation: 0,
                                ),
                                onPressed: () => _openFinalizePending(context, state, tx),
                                child: const Text('Edit & Bayar',
                                    style: TextStyle(fontSize: 13, fontWeight: FontWeight.w700)),
                              ),
                            ),
                            const SizedBox(width: 8),
                          ],
                          if (!isCancelled && !isRetur)
                            Expanded(
                              child: TextButton(
                                style: TextButton.styleFrom(
                                  foregroundColor: AppColors.red,
                                  padding: const EdgeInsets.symmetric(vertical: 10),
                                  shape: RoundedRectangleBorder(
                                    borderRadius: BorderRadius.circular(8),
                                    side: const BorderSide(color: AppColors.red, width: 1),
                                  ),
                                ),
                                onPressed: () => _batalTransaksi(context, state, tx),
                                child: const Text('Batal Transaksi',
                                    style: TextStyle(fontSize: 13, fontWeight: FontWeight.w700)),
                              ),
                            ),
                        ]),
                        // Retur: hanya untuk transaksi done biasa (bukan retur), owner only
                        if (tx.isDone && !isRetur && role == 'owner') ...[
                          const SizedBox(height: 8),
                          SizedBox(
                            width: double.infinity,
                            child: OutlinedButton.icon(
                              icon: const Icon(Icons.assignment_return_outlined, size: 16),
                              label: const Text('Retur Barang', style: TextStyle(fontSize: 13, fontWeight: FontWeight.w700)),
                              style: OutlinedButton.styleFrom(
                                foregroundColor: AppColors.orange,
                                padding: const EdgeInsets.symmetric(vertical: 10),
                                side: const BorderSide(color: AppColors.orange, width: 1.5),
                                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
                              ),
                              onPressed: () => _openRetur(context, state, tx),
                            ),
                          ),
                        ],
                      ],
                    ]),
                  ),
              ]),
            );
          }),
      ]),
    );
  }

  Widget _buildDateFilter() {
    const bulan = ['Jan','Feb','Mar','Apr','Mei','Jun','Jul','Agu','Sep','Okt','Nov','Des'];
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(color: AppColors.surface, border: Border.all(color: AppColors.border, width: 1.5), borderRadius: BorderRadius.circular(14)),
      child: Column(children: [
        SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          child: Row(children: [
            for (final t in [['today','Hari Ini'],['month','Bulanan'],['year','Tahunan']])
              Padding(padding: const EdgeInsets.only(right: 6), child: GestureDetector(
                onTap: () => setState(() => _calType = t[0]),
                child: Container(
                  padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 7),
                  decoration: BoxDecoration(
                    color: _calType == t[0] ? AppColors.primary : AppColors.surface,
                    border: Border.all(color: _calType == t[0] ? AppColors.primary : AppColors.border, width: 1.5),
                    borderRadius: BorderRadius.circular(20),
                  ),
                  child: Text(t[1], style: TextStyle(fontSize: 12, fontWeight: FontWeight.w600,
                      color: _calType == t[0] ? Colors.white : AppColors.text2)),
                ),
              )),
          ]),
        ),
        if (_calType == 'month') ...[
          const SizedBox(height: 10),
          Row(children: [
            IconButton(onPressed: () => setState(() => _calYear--), icon: const Icon(Icons.arrow_left)),
            Expanded(child: Center(child: Text('$_calYear', style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 15)))),
            IconButton(onPressed: () => setState(() => _calYear++), icon: const Icon(Icons.arrow_right)),
          ]),
          GridView.count(
            crossAxisCount: 4, shrinkWrap: true, physics: const NeverScrollableScrollPhysics(),
            mainAxisSpacing: 6, crossAxisSpacing: 6, childAspectRatio: 1.5,
            children: List.generate(12, (i) {
              final active = i + 1 == _calMonth;
              return GestureDetector(
                onTap: () => setState(() => _calMonth = i + 1),
                child: Container(
                  decoration: BoxDecoration(
                    color: active ? AppColors.primary : AppColors.surface2,
                    border: Border.all(color: active ? AppColors.primary : AppColors.border, width: 1.5),
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: Center(child: Text(bulan[i], style: TextStyle(fontSize: 12, fontWeight: FontWeight.w600, color: active ? Colors.white : AppColors.text2))),
                ),
              );
            }),
          ),
        ],
      ]),
    );
  }
}

// ── Batal Dialog ─────────────────────────────────────────────────────────────

class _BatalDialog extends StatefulWidget {
  @override
  State<_BatalDialog> createState() => _BatalDialogState();
}

class _BatalDialogState extends State<_BatalDialog> {
  final _ctrl = TextEditingController();

  @override
  void dispose() {
    _ctrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: const Text('Batal Transaksi', style: TextStyle(fontWeight: FontWeight.w700)),
      content: Column(mainAxisSize: MainAxisSize.min, children: [
        const Text('Stok akan dikembalikan. Masukkan alasan pembatalan:'),
        const SizedBox(height: 12),
        TextField(
          controller: _ctrl,
          decoration: const InputDecoration(
            hintText: 'Alasan (opsional)',
            border: OutlineInputBorder(),
          ),
          autofocus: true,
        ),
      ]),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context, null),
          child: const Text('Tutup'),
        ),
        ElevatedButton(
          style: ElevatedButton.styleFrom(
              backgroundColor: AppColors.red, foregroundColor: Colors.white),
          onPressed: () => Navigator.pop(
              context,
              _ctrl.text.trim().isNotEmpty ? _ctrl.text.trim() : 'Dibatalkan'),
          child: const Text('Konfirmasi Batal'),
        ),
      ],
    );
  }
}

// ── Finalize Pending Sheet ────────────────────────────────────────────────────

class _FinalizePendingSheet extends StatefulWidget {
  final TransaksiModel tx;
  final AppState state;
  const _FinalizePendingSheet({required this.tx, required this.state});

  @override
  State<_FinalizePendingSheet> createState() => _FinalizePendingSheetState();
}

class _FinalizePendingSheetState extends State<_FinalizePendingSheet> {
  late List<_KItem> _cart;
  final List<_SplitPay> _splits = [_SplitPay()];
  String? _memberId;
  bool _saving = false;
  bool _done = false;
  bool _showItemPicker = false;
  final _diskonCtrl = TextEditingController();
  bool _pakaiDiskon = false;
  final Map<String, TextEditingController> _qtyCtrls = {};

  @override
  void initState() {
    super.initState();
    _cart = [];
    _memberId = widget.tx.memberId.isNotEmpty ? widget.tx.memberId : null;
    for (final txItem in widget.tx.items) {
      if (txItem.itemId == 'bayar_hutang') continue;
      final stokItem = widget.state.items.where((i) => i.id == txItem.itemId).firstOrNull;
      if (stokItem == null) continue;
      final isEceran = stokItem.hasBigUnit ? txItem.unit == stokItem.unit : true;
      _cart.add(_KItem(
        item: stokItem,
        qty: txItem.qty,
        isEceran: isEceran,
        harga: txItem.harga,
      ));
      _qtyCtrls['${txItem.itemId}_${isEceran ? "e" : "b"}'] =
          TextEditingController(text: '${txItem.qty}');
    }
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) setState(() => _splits[0].ctrl.text = '$_cartTotal');
    });
  }

  int get _cartTotal => _cart.fold(0, (s, c) => s + c.subtotal);
  int get _diskon => _pakaiDiskon
      ? (int.tryParse(_diskonCtrl.text.replaceAll(RegExp(r'[^0-9]'), '')) ?? 0).clamp(0, _cartTotal)
      : 0;
  int get _total => (_cartTotal - _diskon).clamp(0, 999999999);
  int get _totalBayar =>
      _splits.fold(0, (s, sp) => s + (int.tryParse(sp.ctrl.text.replaceAll(RegExp(r'[^0-9]'), '')) ?? 0));
  int get _kembalian => _totalBayar > _total ? _totalBayar - _total : 0;
  int get _sisa => _total > _totalBayar ? _total - _totalBayar : 0;

  // Available qty for an item: current stok + qty already reserved in pending cart
  int _availableQtyForItem(ItemModel item, bool isEceran) {
    int reservedPcs = 0;
    for (final txItem in widget.tx.items) {
      if (txItem.itemId != item.id) continue;
      if (txItem.itemId == 'bayar_hutang') continue;
      final txIsEceran = item.hasBigUnit ? txItem.unit == item.unit : true;
      reservedPcs += txIsEceran ? txItem.qty : txItem.qty * (item.isiPerBesar > 0 ? item.isiPerBesar : 1);
    }
    final effectiveStock = item.qty + reservedPcs;
    return isEceran ? effectiveStock : effectiveStock ~/ (item.isiPerBesar > 0 ? item.isiPerBesar : 1);
  }

  @override
  void dispose() {
    for (var c in _qtyCtrls.values) { c.dispose(); }
    _diskonCtrl.dispose();
    for (var s in _splits) { s.dispose(); }
    super.dispose();
  }

  Future<void> _confirm() async {
    if (_saving || _cart.isEmpty) return;
    final sisa = _sisa;
    if (sisa > 0 && _memberId == null) {
      showAppToast(context, 'Pilih member dulu karena ada sisa tagihan!');
      return;
    }
    setState(() => _saving = true);
    final state = widget.state;
    final oldTx = widget.tx;

    try {
      final ok = await FirebaseService.checkConnection()
          .timeout(const Duration(seconds: 6), onTimeout: () => false);
      if (!ok) throw Exception('NoConnection');

      // Old stock restores
      final oldStockRestores = <Map<String, dynamic>>[];
      for (final txItem in oldTx.items) {
        if (txItem.itemId.isEmpty || txItem.itemId == 'bayar_hutang') continue;
        final stokItem = state.items.where((i) => i.id == txItem.itemId).firstOrNull;
        if (stokItem == null) continue;
        final txIsEceran = stokItem.hasBigUnit ? txItem.unit == stokItem.unit : true;
        int qtyInPcs = txIsEceran
            ? txItem.qty
            : txItem.qty * (stokItem.isiPerBesar > 0 ? stokItem.isiPerBesar : 1);
        oldStockRestores.add({'id': txItem.itemId, 'qty': qtyInPcs});
      }

      // New stock decrements
      final Map<String, int> totalDecPerItem = {};
      for (final c in _cart) {
        totalDecPerItem.update(c.item.id, (v) => v + c.qtyInPcs, ifAbsent: () => c.qtyInPcs);
      }
      final newStockDecrements =
          totalDecPerItem.entries.map((e) => {'id': e.key, 'qty': e.value}).toList();

      // Build member
      MemberModel? member;
      if (_memberId != null) {
        member = state.members.where((m) => m.id == _memberId).firstOrNull;
      }

      // Build txItems
      final txItems = _cart
          .map((c) => TransaksiItemModel(
                itemId: c.item.id,
                nama: c.item.nama,
                emoji: c.item.emoji,
                unit: c.unitLabel,
                qty: c.qty,
                harga: c.harga,
              ))
          .toList();

      // Metode
      String metodes = _splits
          .where((s) => (int.tryParse(s.ctrl.text.replaceAll(RegExp(r'[^0-9]'), '')) ?? 0) > 0)
          .map((s) => s.metode)
          .toSet()
          .join(', ');
      if (sisa > 0) metodes = metodes.isEmpty ? 'hutang' : '$metodes, hutang';
      if (metodes.isEmpty) metodes = 'tunai';

      // Hutang baru jika ada sisa
      HutangModel? hutangBaru;
      String hutangBaruId = '';
      if (sisa > 0 && member != null) {
        hutangBaruId = _uuidK.v4().replaceAll('-', '').substring(0, 12);
        hutangBaru = HutangModel(
          id: hutangBaruId,
          memberId: member.id,
          namaMember: member.nama,
          keterangan: 'Sisa transaksi kasir #${oldTx.id.substring(0, 6)}',
          jumlah: sisa,
          ts: DateTime.now().millisecondsSinceEpoch,
        );
      }

      int? sisaHutangTx;
      if (member != null) sisaHutangTx = sisa > 0 ? sisa : 0;

      final newTx = TransaksiModel(
        id: oldTx.id,
        namaUser: oldTx.namaUser,
        ts: oldTx.ts,
        items: txItems,
        total: _total,
        dibayar: _totalBayar,
        metodeBayar: metodes,
        memberId: _memberId ?? '',
        namaMember: member?.nama ?? '',
        sisaHutangMember: sisaHutangTx,
        diskon: _diskon,
        status: 'done',
        hutangBaruId: hutangBaruId,
      );

      await FirebaseService.finalizePending(
        newTx: newTx,
        oldStockRestores: oldStockRestores,
        newStockDecrements: newStockDecrements,
        hutangBaru: hutangBaru,
      );

      if (mounted) setState(() { _done = true; _saving = false; });
    } catch (e) {
      if (mounted) {
        setState(() => _saving = false);
        final s = e.toString();
        showAppToast(
          context,
          s.contains('NoConnection')
              ? 'Koneksi gagal. Coba lagi saat online.'
              : 'Error: ${s.split('\n').first}',
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    if (_done) return _buildSuccess();
    return _buildSheet();
  }

  Widget _buildSuccess() {
    return Padding(
      padding: EdgeInsets.fromLTRB(20, 28, 20, MediaQuery.of(context).viewInsets.bottom + 36),
      child: Column(mainAxisSize: MainAxisSize.min, children: [
        const SheetHandle(),
        const Text('✅', style: TextStyle(fontSize: 48)),
        const SizedBox(height: 12),
        const Text('Pembayaran Berhasil!',
            style: TextStyle(fontSize: 20, fontWeight: FontWeight.w800)),
        const SizedBox(height: 20),
        PrimaryButton(label: 'Selesai', onTap: () => Navigator.pop(context)),
      ]),
    );
  }

  Widget _buildSheet() {
    final state = widget.state;
    return Padding(
      padding: EdgeInsets.fromLTRB(20, 20, 20, MediaQuery.of(context).viewInsets.bottom + 36),
      child: SingleChildScrollView(
        child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
          const SheetHandle(),
          const Text('Edit & Bayar (Pending)',
              style: TextStyle(fontSize: 18, fontWeight: FontWeight.w700)),
          const SizedBox(height: 14),

          // Item list
          ..._cart.map((c) {
            final key = '${c.item.id}_${c.isEceran ? "e" : "b"}';
            return Padding(
              padding: const EdgeInsets.symmetric(vertical: 6),
              child: Row(children: [
                Text(c.item.emoji, style: const TextStyle(fontSize: 20)),
                const SizedBox(width: 8),
                Expanded(
                    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text(c.item.nama,
                      style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 13)),
                  Text('${c.unitLabel} · Rp ${_rupiah.format(c.harga)}',
                      style: const TextStyle(fontSize: 11, color: AppColors.text3)),
                ])),
                Row(children: [
                  _KQtyBtn(
                      label: '−',
                      onTap: () {
                        if (c.qty <= 1) {
                          setState(() {
                            _cart.remove(c);
                            _qtyCtrls.remove(key)?.dispose();
                            if (_splits.length == 1) _splits[0].ctrl.text = '$_total';
                          });
                        } else {
                          setState(() {
                            c.qty--;
                            _qtyCtrls[key]?.text = '${c.qty}';
                            if (_splits.length == 1) _splits[0].ctrl.text = '$_total';
                          });
                        }
                      }),
                  SizedBox(
                    width: 44,
                    child: TextField(
                      controller: _qtyCtrls[key],
                      keyboardType: TextInputType.number,
                      textAlign: TextAlign.center,
                      style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w700),
                      decoration: InputDecoration(
                        isDense: true,
                        contentPadding: const EdgeInsets.symmetric(vertical: 6),
                        border: OutlineInputBorder(borderRadius: BorderRadius.circular(6)),
                      ),
                      onSubmitted: (val) {
                        final newQty = int.tryParse(val) ?? c.qty;
                        final maxQ = _availableQtyForItem(c.item, c.isEceran);
                        setState(() {
                          c.qty = newQty.clamp(0, maxQ);
                          _qtyCtrls[key]?.text = '${c.qty}';
                          if (_splits.length == 1) _splits[0].ctrl.text = '$_total';
                        });
                      },
                    ),
                  ),
                  _KQtyBtn(
                      label: '+',
                      onTap: () {
                        final maxQ = _availableQtyForItem(c.item, c.isEceran);
                        if (c.qty < maxQ) {
                          setState(() {
                            c.qty++;
                            _qtyCtrls[key]?.text = '${c.qty}';
                            if (_splits.length == 1) _splits[0].ctrl.text = '$_total';
                          });
                        } else {
                          showAppToast(context, 'Stok ${c.item.nama} tidak cukup');
                        }
                      }),
                ]),
                const SizedBox(width: 8),
                Text('Rp ${_rupiah.format(c.subtotal)}',
                    style: const TextStyle(
                        fontWeight: FontWeight.w700, fontSize: 13, color: AppColors.primary)),
              ]),
            );
          }),

          // Tambah barang
          const SizedBox(height: 8),
          GestureDetector(
            onTap: () => setState(() => _showItemPicker = !_showItemPicker),
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
              decoration: BoxDecoration(
                border: Border.all(color: AppColors.primary, width: 1.5),
                borderRadius: BorderRadius.circular(10),
              ),
              child: Row(mainAxisSize: MainAxisSize.min, children: [
                const Icon(Icons.add, color: AppColors.primary, size: 18),
                const SizedBox(width: 6),
                Text(
                  _showItemPicker ? 'Tutup Pilih Barang' : 'Tambah Barang',
                  style: const TextStyle(
                      color: AppColors.primary, fontWeight: FontWeight.w700, fontSize: 13),
                ),
              ]),
            ),
          ),

          // Simple item picker
          if (_showItemPicker) ...[
            const SizedBox(height: 10),
            Container(
              height: 200,
              decoration: BoxDecoration(
                border: Border.all(color: AppColors.border),
                borderRadius: BorderRadius.circular(10),
              ),
              child: ListView.builder(
                itemCount: state.items.length,
                itemBuilder: (_, i) {
                  final item = state.items[i];
                  if (item.qty <= 0) return const SizedBox.shrink();
                  return ListTile(
                    leading: Text(item.emoji, style: const TextStyle(fontSize: 20)),
                    title: Text(item.nama,
                        style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w600)),
                    subtitle: Text(
                        'Stok: ${item.qtyDisplay} · Rp ${_rupiah.format(item.hargaBesar)}',
                        style: const TextStyle(fontSize: 11)),
                    onTap: () {
                      final idx = _cart.indexWhere(
                          (c) => c.item.id == item.id && c.isEceran == true);
                      if (idx >= 0) {
                        final maxQ = _availableQtyForItem(item, true);
                        if (_cart[idx].qty < maxQ) {
                          setState(() {
                            _cart[idx].qty++;
                            _qtyCtrls['${item.id}_e']?.text = '${_cart[idx].qty}';
                            if (_splits.length == 1) _splits[0].ctrl.text = '$_total';
                          });
                        } else {
                          showAppToast(context, 'Stok tidak cukup');
                        }
                      } else {
                        final maxQ = _availableQtyForItem(item, true);
                        if (maxQ <= 0) {
                          showAppToast(context, 'Stok habis');
                          return;
                        }
                        final key = '${item.id}_e';
                        setState(() {
                          _cart.add(_KItem(
                            item: item,
                            qty: 1,
                            isEceran: true,
                            harga: item.hargaUntuk(
                                isMember: _memberId != null, isEceran: true),
                          ));
                          _qtyCtrls[key] = TextEditingController(text: '1');
                          if (_splits.length == 1) _splits[0].ctrl.text = '$_total';
                        });
                      }
                    },
                  );
                },
              ),
            ),
          ],

          const Divider(height: 20),
          Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
            const Text('Total', style: TextStyle(fontSize: 14, fontWeight: FontWeight.w700)),
            Text('Rp ${_rupiah.format(_total)}',
                style: const TextStyle(
                    fontSize: 16, fontWeight: FontWeight.w800, color: AppColors.primary)),
          ]),

          // Payment section
          const SizedBox(height: 16),
          const Text('Pembayaran',
              style: TextStyle(fontSize: 13, fontWeight: FontWeight.w700, color: AppColors.text3)),
          const SizedBox(height: 8),
          ..._splits.asMap().entries.map((e) {
            final s = e.value;
            return Padding(
              padding: const EdgeInsets.only(bottom: 8),
              child: Row(children: [
                Expanded(
                  flex: 2,
                  child: Container(
                    decoration: BoxDecoration(
                      color: AppColors.surface2,
                      border: Border.all(color: AppColors.border, width: 1.5),
                      borderRadius: BorderRadius.circular(10),
                    ),
                    padding: const EdgeInsets.symmetric(horizontal: 10),
                    child: DropdownButton<String>(
                      value: s.metode,
                      isExpanded: true,
                      underline: const SizedBox(),
                      items: const [
                        DropdownMenuItem(value: 'tunai', child: Text('Tunai')),
                        DropdownMenuItem(value: 'transfer', child: Text('Transfer')),
                      ],
                      onChanged: (v) => setState(() => s.metode = v ?? 'tunai'),
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  flex: 3,
                  child: TextField(
                    controller: s.ctrl,
                    keyboardType: TextInputType.number,
                    inputFormatters: [CurrencyInputFormatter()],
                    onChanged: (_) => setState(() {}),
                    decoration: InputDecoration(
                      prefixText: 'Rp ',
                      isDense: true,
                      contentPadding:
                          const EdgeInsets.symmetric(horizontal: 10, vertical: 12),
                      filled: true,
                      fillColor: AppColors.surface,
                      border: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(10),
                          borderSide: const BorderSide(color: AppColors.border)),
                    ),
                  ),
                ),
              ]),
            );
          }),

          if (_kembalian > 0) ...[
            const SizedBox(height: 8),
            Container(
              padding: const EdgeInsets.all(10),
              decoration: BoxDecoration(
                color: AppColors.green.withOpacity(0.1),
                border: Border.all(color: AppColors.green, width: 1.5),
                borderRadius: BorderRadius.circular(8),
              ),
              child: Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
                const Text('Kembalian',
                    style: TextStyle(color: AppColors.green, fontWeight: FontWeight.w700)),
                Text('Rp ${_rupiah.format(_kembalian)}',
                    style: const TextStyle(
                        color: AppColors.green, fontWeight: FontWeight.w800, fontSize: 15)),
              ]),
            ),
          ],
          if (_sisa > 0) ...[
            const SizedBox(height: 8),
            Container(
              padding: const EdgeInsets.all(10),
              decoration: BoxDecoration(
                color: AppColors.orange.withOpacity(0.1),
                border: Border.all(color: AppColors.orange, width: 1.5),
                borderRadius: BorderRadius.circular(8),
              ),
              child: Row(children: [
                const Icon(Icons.info_outline, color: AppColors.orange, size: 18),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    'Sisa Rp ${_rupiah.format(_sisa)} akan masuk Hutang Member',
                    style: const TextStyle(
                        color: AppColors.orange, fontWeight: FontWeight.w600, fontSize: 12),
                  ),
                ),
              ]),
            ),
          ],

          const SizedBox(height: 20),
          PrimaryButton(
            label: _saving ? 'Memproses...' : 'Konfirmasi Bayar',
            onTap: _saving ? () {} : _confirm,
          ),
          const SizedBox(height: 8),
          PrimaryButton(
            label: 'Tutup',
            onTap: () => Navigator.pop(context),
            color: AppColors.text2,
          ),
        ]),
      ),
    );
  }
}

// ── Data classes ──────────────────────────────────────────────────────────────

/// Cart item kasir — mendukung 4-tier pricing.
/// Uniqueness key di cart: `item.id + isEceran` (1 item bisa muncul 2x: 1 Kotak + 3 Pcs).
class _KItem {
  final ItemModel item;
  int qty;                  // qty dalam unit yang dipilih
  bool isEceran;            // true = per Pcs, false = per Kotak
  int harga;                // mutable — di-recompute saat member berubah

  _KItem({
    required this.item,
    required this.qty,
    required this.isEceran,
    required this.harga,
  });

  int get subtotal => qty * harga;

  /// Konversi qty cart → satuan terkecil (Pcs) — untuk decrement stok toko.
  int get qtyInPcs => isEceran ? qty : qty * (item.isiPerBesar > 0 ? item.isiPerBesar : 1);

  /// Label unit yang dipilih ("Pcs" / "Kotak")
  String get unitLabel => isEceran ? item.unit : item.unitBesar;

  /// Max qty dalam unit yang dipilih, dibatasi stok toko.
  int get maxQtyInUnit {
    if (isEceran) return item.qty;
    final perBesar = item.isiPerBesar > 0 ? item.isiPerBesar : 1;
    return item.qty ~/ perBesar;
  }

  /// Recompute harga berdasarkan flag member.
  void recomputePrice({required bool isMember}) {
    harga = item.hargaUntuk(isMember: isMember, isEceran: isEceran);
  }
}

/// Card pilihan satuan saat add ke cart (untuk item multi-unit).
class _UnitPickCard extends StatelessWidget {
  final String title;
  final String subtitle;
  final int hargaNormal;
  final int hargaMember;
  final VoidCallback? onTap;
  const _UnitPickCard({
    required this.title,
    required this.subtitle,
    required this.hargaNormal,
    required this.hargaMember,
    this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final disabled = onTap == null;
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(12),
      child: Container(
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
          color: disabled ? AppColors.surface2 : Colors.white,
          border: Border.all(color: disabled ? AppColors.border : AppColors.primary, width: 1.5),
          borderRadius: BorderRadius.circular(12),
        ),
        child: Row(children: [
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(title, style: TextStyle(fontSize: 14, fontWeight: FontWeight.w800, color: disabled ? AppColors.text3 : AppColors.text)),
              Text(subtitle, style: const TextStyle(fontSize: 11, color: AppColors.text3)),
            ]),
          ),
          Column(crossAxisAlignment: CrossAxisAlignment.end, children: [
            Text('Rp ${_rupiah.format(hargaNormal)}', style: TextStyle(fontSize: 14, fontWeight: FontWeight.w800, color: disabled ? AppColors.text3 : AppColors.primary)),
            if (hargaMember > 0 && hargaMember != hargaNormal)
              Text('Member: Rp ${_rupiah.format(hargaMember)}', style: const TextStyle(fontSize: 10, color: AppColors.accent, fontWeight: FontWeight.w600)),
          ]),
        ]),
      ),
    );
  }
}

/// Merged product with both toko + gudang qty for kasir display
class _KProduct {
  final ItemModel item;
  final int tokoQty;
  final int gudangQty;
  const _KProduct({required this.item, required this.tokoQty, required this.gudangQty});
}

// ── Product Card (Grid) ───────────────────────────────────────────────────────

class _KProductCard extends StatelessWidget {
  final _KProduct product;
  final bool inCart;
  final int cartQty;
  final bool gudangEnabled;
  final VoidCallback? onTap;
  final VoidCallback? onLongPress;
  final VoidCallback onInc;
  final VoidCallback onDec;

  const _KProductCard({
    required this.product,
    required this.inCart,
    required this.cartQty,
    required this.gudangEnabled,
    required this.onTap,
    required this.onLongPress,
    required this.onInc,
    required this.onDec,
  });

  @override
  Widget build(BuildContext context) {
    final item = product.item;
    final out = product.tokoQty <= 0;

    return GestureDetector(
      onTap: onTap,
      onLongPress: onLongPress,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 120),
        decoration: BoxDecoration(
          color: out ? const Color(0xFFF5F5F5) : inCart ? const Color(0xFFe8f5e9) : AppColors.surface,
          border: Border.all(
            color: out ? AppColors.border : inCart ? AppColors.primary : AppColors.border,
            width: inCart ? 2 : 1.5,
          ),
          borderRadius: BorderRadius.circular(14),
          boxShadow: inCart
              ? [BoxShadow(color: AppColors.primary.withOpacity(0.15), blurRadius: 8, offset: const Offset(0, 2))]
              : [],
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // Icon area
            Stack(
              children: [
                Container(
                  height: 80,
                  decoration: BoxDecoration(
                    color: out
                        ? const Color(0xFFEEEEEE)
                        : inCart
                            ? AppColors.primaryLight.withOpacity(0.25)
                            : AppColors.primaryLight.withOpacity(0.12),
                    borderRadius: const BorderRadius.vertical(top: Radius.circular(13)),
                  ),
                  child: Center(
                    child: Text(item.emoji, style: TextStyle(fontSize: out ? 28 : 32)),
                  ),
                ),
                // Cart qty badge
                if (inCart)
                  Positioned(
                    top: 8,
                    right: 8,
                    child: Container(
                      width: 24, height: 24,
                      decoration: const BoxDecoration(
                        color: AppColors.primary,
                        shape: BoxShape.circle,
                      ),
                      child: Center(
                        child: Text('$cartQty',
                            style: const TextStyle(color: Colors.white, fontSize: 12, fontWeight: FontWeight.w800)),
                      ),
                    ),
                  ),
                // Habis badge
                if (out)
                  Positioned(
                    top: 8,
                    right: 8,
                    child: Container(
                      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                      decoration: BoxDecoration(
                        color: AppColors.red.withOpacity(0.9),
                        borderRadius: BorderRadius.circular(6),
                      ),
                      child: const Text('Habis', style: TextStyle(color: Colors.white, fontSize: 9, fontWeight: FontWeight.w700)),
                    ),
                  ),
              ],
            ),
            // Info area
            Expanded(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(10, 8, 10, 8),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      item.nama,
                      style: TextStyle(
                        fontSize: 13,
                        fontWeight: FontWeight.w700,
                        color: out ? AppColors.text3 : AppColors.text,
                      ),
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                    ),
                    const SizedBox(height: 4),
                    // Harga utama (Besar = Kotak; atau harga single-unit Pcs)
                    Text(
                      item.hargaBesar > 0 ? 'Rp ${_rupiah.format(item.hargaBesar)}${item.hasBigUnit ? " / ${item.unitBesar}" : ""}' : '-',
                      style: TextStyle(
                        fontSize: 13,
                        fontWeight: FontWeight.w800,
                        color: out ? AppColors.text3 : AppColors.primary,
                      ),
                    ),
                    if (item.hasBigUnit && item.hargaEceran > 0)
                      Text('Eceran: Rp ${_rupiah.format(item.hargaEceran)} / ${item.unit}',
                          style: const TextStyle(fontSize: 10, color: AppColors.text3, fontWeight: FontWeight.w500)),
                    const Spacer(),
                    // Stock info — unit-aware: "5 Kotak, 2 Pcs" or "12 Pcs"
                    Row(children: [
                      const Icon(Icons.storefront_outlined, size: 11, color: AppColors.text3),
                      const SizedBox(width: 3),
                      Flexible(
                        child: Text(
                          formatStokDisplay(
                            product.tokoQty,
                            unit: item.unit,
                            isiPerBesar: item.isiPerBesar,
                            unitBesar: item.unitBesar,
                          ),
                          style: const TextStyle(fontSize: 11, color: AppColors.text3),
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                    ]),
                    if (gudangEnabled && product.gudangQty > 0) ...[
                      const SizedBox(height: 2),
                      Row(children: [
                        const Icon(Icons.warehouse_outlined, size: 11, color: AppColors.orange),
                        const SizedBox(width: 3),
                        Flexible(
                          child: Text(
                            formatStokDisplay(
                              product.gudangQty,
                              unit: item.unit,
                              isiPerBesar: item.isiPerBesar,
                              unitBesar: item.unitBesar,
                            ),
                            style: const TextStyle(fontSize: 11, color: AppColors.orange),
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                      ]),
                    ],
                    // +/- controls if in cart
                    if (inCart) ...[
                      const SizedBox(height: 6),
                      Row(children: [
                        _KQtyBtn(label: '−', onTap: onDec),
                        Expanded(child: Center(
                          child: Text('$cartQty',
                              style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w800, color: AppColors.primary)),
                        )),
                        _KQtyBtn(label: '＋', onTap: onInc),
                      ]),
                    ],
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _KStatCard extends StatelessWidget {
  final String value, label;
  const _KStatCard(this.value, this.label);

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
      decoration: BoxDecoration(color: AppColors.surface, border: Border.all(color: AppColors.border, width: 1.5), borderRadius: BorderRadius.circular(10)),
      child: Column(children: [
        Text(value, style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w800), textAlign: TextAlign.center),
        const SizedBox(height: 2),
        Text(label, style: const TextStyle(fontSize: 10, color: AppColors.text3)),
      ]),
    );
  }
}

class _KCatTab extends StatelessWidget {
  final String label;
  final bool active;
  final VoidCallback onTap;
  const _KCatTab({required this.label, required this.active, required this.onTap});

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        margin: const EdgeInsets.only(right: 8),
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 7),
        decoration: BoxDecoration(
          color: active ? AppColors.primary : AppColors.surface,
          border: Border.all(color: active ? AppColors.primary : AppColors.border, width: 1.5),
          borderRadius: BorderRadius.circular(20),
        ),
        child: Text(label, style: TextStyle(fontSize: 13, fontWeight: FontWeight.w600, color: active ? Colors.white : AppColors.text2)),
      ),
    );
  }
}

class _KQtyBtn extends StatelessWidget {
  final String label;
  final VoidCallback onTap;
  const _KQtyBtn({required this.label, required this.onTap});

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        width: 28, height: 28,
        decoration: BoxDecoration(color: AppColors.surface2, border: Border.all(color: AppColors.border, width: 1.5), borderRadius: BorderRadius.circular(8)),
        child: Center(child: Text(label, style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w700, color: AppColors.text2))),
      ),
    );
  }
}

// ── Printer Status Badge ─────────────────────────────────────────────────────

class _PrinterBadge extends StatelessWidget {
  final bool connected;
  final VoidCallback onTap;
  const _PrinterBadge({required this.connected, required this.onTap});

  @override
  Widget build(BuildContext context) {
    final color = connected ? AppColors.green : AppColors.text3;
    final bg = connected ? AppColors.green.withOpacity(0.10) : AppColors.surface2;
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(10),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
        decoration: BoxDecoration(
          color: bg,
          border: Border.all(color: color.withOpacity(0.5), width: 1.2),
          borderRadius: BorderRadius.circular(10),
        ),
        child: Row(children: [
          Icon(
            connected ? Icons.print_rounded : Icons.print_disabled_rounded,
            size: 16, color: color,
          ),
          const SizedBox(width: 6),
          Text(
            connected ? 'Printer Terhubung' : 'Printer Belum Terhubung',
            style: TextStyle(fontSize: 12, fontWeight: FontWeight.w700, color: color),
          ),
          const SizedBox(width: 6),
          Container(
            width: 6, height: 6,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: connected ? const Color(0xFF4ade80) : AppColors.red,
            ),
          ),
          const Spacer(),
          Text(
            connected ? 'Atur ›' : 'Hubungkan ›',
            style: TextStyle(fontSize: 11, fontWeight: FontWeight.w700, color: color),
          ),
        ]),
      ),
    );
  }
}

// ── Retur Barang Sheet ────────────────────────────────────────────────────────

class _ReturSheet extends StatefulWidget {
  final TransaksiModel tx;
  final AppState state;
  const _ReturSheet({required this.tx, required this.state});

  @override
  State<_ReturSheet> createState() => _ReturSheetState();
}

class _ReturSheetState extends State<_ReturSheet> {
  // Qty retur per item (key = itemId, value = qty dalam unit transaksi asli)
  late Map<String, int> _returQty;
  bool _saving = false;
  bool _done = false;

  @override
  void initState() {
    super.initState();
    _returQty = {};
    for (final item in widget.tx.items) {
      if (item.itemId.isEmpty || item.itemId == 'bayar_hutang') continue;
      _returQty[item.itemId] = 0;
    }
  }

  int get _totalRetur => widget.tx.items
      .where((i) => i.itemId.isNotEmpty && i.itemId != 'bayar_hutang')
      .fold(0, (s, i) => s + ((_returQty[i.itemId] ?? 0) * i.harga));

  bool get _adaRetur => _returQty.values.any((q) => q > 0);

  Future<void> _confirm() async {
    if (_saving || !_adaRetur) return;
    setState(() => _saving = true);
    final state = widget.state;

    try {
      final ok = await FirebaseService.checkConnection()
          .timeout(const Duration(seconds: 6), onTimeout: () => false);
      if (!ok) throw Exception('NoConnection');

      // Build retur items (hanya yang qty > 0)
      final returItems = widget.tx.items
          .where((i) => i.itemId.isNotEmpty && i.itemId != 'bayar_hutang' && (_returQty[i.itemId] ?? 0) > 0)
          .map((i) => TransaksiItemModel(
                itemId: i.itemId,
                nama: i.nama,
                emoji: i.emoji,
                unit: i.unit,
                qty: _returQty[i.itemId]!,
                harga: i.harga,
              ))
          .toList();

      // Stock restores: konversi ke Pcs
      final stockRestores = <Map<String, dynamic>>[];
      for (final i in returItems) {
        final stokItem = state.items.where((s) => s.id == i.itemId).firstOrNull;
        if (stokItem == null) continue;
        final txIsEceran = stokItem.hasBigUnit ? i.unit == stokItem.unit : true;
        final qtyInPcs = txIsEceran ? i.qty : i.qty * (stokItem.isiPerBesar > 0 ? stokItem.isiPerBesar : 1);
        stockRestores.add({'id': i.itemId, 'qty': qtyInPcs});
      }

      final returId = _uuidK.v4().replaceAll('-', '').substring(0, 12);
      final returTx = TransaksiModel(
        id: returId,
        namaUser: state.user ?? '-',
        ts: DateTime.now().millisecondsSinceEpoch,
        items: returItems,
        total: _totalRetur,
        dibayar: 0,
        metodeBayar: 'retur',
        memberId: widget.tx.memberId,
        namaMember: widget.tx.namaMember,
        status: 'done',
        isRetur: true,
        returFromTxId: widget.tx.id,
      );

      await FirebaseService.processRetur(
        returTx: returTx,
        stockRestores: stockRestores,
      );

      if (mounted) setState(() { _done = true; _saving = false; });
    } catch (e) {
      if (mounted) {
        setState(() => _saving = false);
        final s = e.toString();
        showAppToast(context,
            s.contains('NoConnection') ? '⚠️ Koneksi gagal. Coba lagi saat online.' : 'Error: $s');
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    if (_done) {
      return Padding(
        padding: EdgeInsets.fromLTRB(20, 28, 20, MediaQuery.of(context).viewInsets.bottom + 36),
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          const SheetHandle(),
          const Text('✅', style: TextStyle(fontSize: 48)),
          const SizedBox(height: 12),
          const Text('Retur Berhasil!', style: TextStyle(fontSize: 20, fontWeight: FontWeight.w800)),
          const SizedBox(height: 6),
          Text('Stok dikembalikan · Rp ${_rupiah.format(_totalRetur)} dikurangkan dari omset',
              style: const TextStyle(fontSize: 12, color: AppColors.text3), textAlign: TextAlign.center),
          const SizedBox(height: 20),
          PrimaryButton(label: 'Selesai', onTap: () => Navigator.pop(context)),
        ]),
      );
    }

    final items = widget.tx.items
        .where((i) => i.itemId.isNotEmpty && i.itemId != 'bayar_hutang')
        .toList();

    return Padding(
      padding: EdgeInsets.fromLTRB(20, 20, 20, MediaQuery.of(context).viewInsets.bottom + 36),
      child: SingleChildScrollView(
        child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
          const SheetHandle(),
          const Row(children: [
            Text('↩️ ', style: TextStyle(fontSize: 22)),
            Text('Retur Barang', style: TextStyle(fontSize: 18, fontWeight: FontWeight.w700)),
          ]),
          const SizedBox(height: 4),
          Text('Transaksi #${widget.tx.id.substring(0, 6)} · ${DateFormat('d MMM yyyy, HH:mm', 'id_ID').format(widget.tx.dateTime)}',
              style: const TextStyle(fontSize: 11, color: AppColors.text3)),
          const SizedBox(height: 4),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
            decoration: BoxDecoration(
              color: AppColors.orange.withOpacity(0.08),
              borderRadius: BorderRadius.circular(8),
              border: Border.all(color: AppColors.orange.withOpacity(0.4)),
            ),
            child: const Text(
              'Pilih barang yang rusak/dikembalikan. Stok otomatis dikembalikan dan omset dikurangi.',
              style: TextStyle(fontSize: 11, color: AppColors.orange),
            ),
          ),
          const SizedBox(height: 16),

          // Daftar item dari transaksi asli
          ...items.map((txItem) {
            final returQ = _returQty[txItem.itemId] ?? 0;
            return Container(
              margin: const EdgeInsets.only(bottom: 10),
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: returQ > 0 ? AppColors.red.withOpacity(0.04) : AppColors.surface,
                border: Border.all(
                  color: returQ > 0 ? AppColors.red.withOpacity(0.5) : AppColors.border,
                  width: 1.5,
                ),
                borderRadius: BorderRadius.circular(12),
              ),
              child: Row(children: [
                Text(txItem.emoji, style: const TextStyle(fontSize: 22)),
                const SizedBox(width: 10),
                Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text(txItem.nama, style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 13)),
                  Text('${txItem.qty} ${txItem.unit} dibeli · Rp ${_rupiah.format(txItem.harga)}/${txItem.unit}',
                      style: const TextStyle(fontSize: 11, color: AppColors.text3)),
                ])),
                const SizedBox(width: 8),
                // Qty retur controls
                Row(children: [
                  _KQtyBtn(label: '−', onTap: () {
                    if (returQ > 0) setState(() => _returQty[txItem.itemId] = returQ - 1);
                  }),
                  SizedBox(
                    width: 36,
                    child: Center(
                      child: Text('$returQ',
                          style: TextStyle(
                            fontSize: 16, fontWeight: FontWeight.w800,
                            color: returQ > 0 ? AppColors.red : AppColors.text3,
                          )),
                    ),
                  ),
                  _KQtyBtn(label: '＋', onTap: () {
                    if (returQ < txItem.qty) setState(() => _returQty[txItem.itemId] = returQ + 1);
                  }),
                ]),
              ]),
            );
          }),

          if (_adaRetur) ...[
            const Divider(height: 20),
            Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
              const Text('Total Nilai Retur', style: TextStyle(fontSize: 14, fontWeight: FontWeight.w700)),
              Text('Rp ${_rupiah.format(_totalRetur)}',
                  style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w800, color: AppColors.red)),
            ]),
            const SizedBox(height: 4),
            const Text('Jumlah ini akan dikurangkan dari omset hari ini.',
                style: TextStyle(fontSize: 11, color: AppColors.text3)),
          ],

          const SizedBox(height: 20),
          PrimaryButton(
            label: _saving
                ? 'Memproses...'
                : _adaRetur
                    ? '✅ Konfirmasi Retur (Rp ${_rupiah.format(_totalRetur)})'
                    : 'Pilih barang dulu',
            onTap: _saving || !_adaRetur ? () {} : _confirm,
            color: _adaRetur ? AppColors.red : AppColors.text3,
          ),
          const SizedBox(height: 8),
          PrimaryButton(label: 'Batal', onTap: () => Navigator.pop(context), color: AppColors.text2),
        ]),
      ),
    );
  }
}
