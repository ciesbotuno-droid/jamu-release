import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:uuid/uuid.dart';
import 'package:intl/intl.dart';
import '../services/app_state.dart';
import '../services/firebase_service.dart';
import '../models/models.dart';
import '../utils/theme.dart';
import '../widgets/shared_widgets.dart';

const _uuidG = Uuid();

/// Bottom sheet pilih satuan saat add ke cart gudang.
/// Returns: true = eceran (Pcs), false = besar (Kotak), null = batal.
Future<bool?> _pickGudangUnit(BuildContext context, ItemModel item) {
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
              Text('Stok gudang: ${item.qtyDisplay}', style: const TextStyle(fontSize: 11, color: AppColors.text3)),
            ]),
          ),
        ]),
        const SizedBox(height: 16),
        const Text('Input dalam satuan:', style: TextStyle(fontSize: 13, fontWeight: FontWeight.w600)),
        const SizedBox(height: 10),
        // Per Kotak (besar) — paling umum dipakai untuk pindah gudang
        InkWell(
          onTap: item.qty >= item.isiPerBesar ? () => Navigator.pop(ctx, false) : null,
          borderRadius: BorderRadius.circular(12),
          child: Container(
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              color: item.qty >= item.isiPerBesar ? Colors.white : AppColors.surface2,
              border: Border.all(color: item.qty >= item.isiPerBesar ? AppColors.primary : AppColors.border, width: 1.5),
              borderRadius: BorderRadius.circular(12),
            ),
            child: Row(children: [
              const Icon(Icons.inventory_2_outlined, color: AppColors.primary),
              const SizedBox(width: 10),
              Expanded(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text('Per ${item.unitBesar}', style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w800)),
                  Text('Auto-konversi: 1 ${item.unitBesar} = ${item.isiPerBesar} ${item.unit}',
                      style: const TextStyle(fontSize: 11, color: AppColors.text3)),
                ]),
              ),
              const Icon(Icons.arrow_forward_ios, size: 14, color: AppColors.text3),
            ]),
          ),
        ),
        if (item.qty < item.isiPerBesar) ...[
          const SizedBox(height: 4),
          Text('⚠️ Stok gudang < 1 ${item.unitBesar}', style: const TextStyle(fontSize: 10, color: AppColors.orange, fontStyle: FontStyle.italic)),
        ],
        const SizedBox(height: 8),
        // Per Pcs
        InkWell(
          onTap: () => Navigator.pop(ctx, true),
          borderRadius: BorderRadius.circular(12),
          child: Container(
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              color: Colors.white,
              border: Border.all(color: AppColors.border, width: 1.5),
              borderRadius: BorderRadius.circular(12),
            ),
            child: Row(children: [
              const Icon(Icons.grain, color: AppColors.text2),
              const SizedBox(width: 10),
              Expanded(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text('Per ${item.unit} (Eceran)', style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w800)),
                  Text('Pindah satuan terkecil', style: const TextStyle(fontSize: 11, color: AppColors.text3)),
                ]),
              ),
              const Icon(Icons.arrow_forward_ios, size: 14, color: AppColors.text3),
            ]),
          ),
        ),
        const SizedBox(height: 14),
        PrimaryButton(label: 'Batal', onTap: () => Navigator.pop(ctx, null), color: AppColors.text2),
      ]),
    ),
  );
}

class GudangScreen extends StatefulWidget {
  /// Tab awal: 0 = Pindah Stok, 1 = Riwayat
  final int initialTab;
  const GudangScreen({super.key, this.initialTab = 0});

  @override
  State<GudangScreen> createState() => _GudangScreenState();
}

class _GudangScreenState extends State<GudangScreen> {
  late int _tabIndex = widget.initialTab.clamp(0, 1);

  @override
  Widget build(BuildContext context) {
    final state = context.watch<AppState>();
    return Scaffold(
      backgroundColor: AppColors.bg,
      bottomNavigationBar: BottomNavigationBar(
        currentIndex: _tabIndex,
        selectedItemColor: AppColors.primary,
        unselectedItemColor: AppColors.text3,
        backgroundColor: AppColors.surface,
        type: BottomNavigationBarType.fixed,
        onTap: (i) {
          setState(() => _tabIndex = i);
          if (i == 0) state.clearCart();
        },
        items: const [
          BottomNavigationBarItem(
              icon: Icon(Icons.warehouse_outlined), label: 'Ambil Stok'),
          BottomNavigationBarItem(
              icon: Icon(Icons.history_outlined), label: 'Riwayat'),
        ],
      ),
      body: _tabIndex == 0
          ? _AmbilGudangTab(onGoRiwayat: () => setState(() => _tabIndex = 1))
          : _RiwayatGudangTab(),
    );
  }
}

// ─── TAB 0: Ambil Stok dari Gudang ────────────────────────────────────────────

class _AmbilGudangTab extends StatefulWidget {
  final VoidCallback onGoRiwayat;
  const _AmbilGudangTab({required this.onGoRiwayat});

  @override
  State<_AmbilGudangTab> createState() => _AmbilGudangTabState();
}

class _AmbilGudangTabState extends State<_AmbilGudangTab> {
  String _catFilter = 'all';
  String _search = '';
  final _searchCtrl = TextEditingController();

  @override
  void dispose() {
    _searchCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final state = context.watch<AppState>();
    final kats = state.kats;
    var items = state.itemsGudang;
    if (_catFilter != 'all') items = items.where((i) => i.katId == _catFilter).toList();
    if (_search.isNotEmpty)
      items = items.where((i) => i.nama.toLowerCase().contains(_search.toLowerCase())).toList();
    items.sort((a, b) => a.nama.toLowerCase().compareTo(b.nama.toLowerCase()));

    return Scaffold(
      backgroundColor: AppColors.bg,
      body: Column(
        children: [
          Expanded(
            child: SingleChildScrollView(
              padding: const EdgeInsets.fromLTRB(14, 14, 14, 100),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text('Ambil dari Gudang',
                      style: TextStyle(fontSize: 20, fontWeight: FontWeight.w700)),
                  const Text('Pilih item gudang → stok toko bertambah',
                      style: TextStyle(fontSize: 12, color: AppColors.text3)),
                  const SizedBox(height: 12),
                  // Search
                  TextField(
                    controller: _searchCtrl,
                    onChanged: (v) => setState(() => _search = v),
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
                  ),
                  const SizedBox(height: 12),
                  // Category tabs
                  SingleChildScrollView(
                    scrollDirection: Axis.horizontal,
                    child: Row(
                      children: [
                        _GCatTab(label: '📦 Semua', active: _catFilter == 'all',
                            onTap: () => setState(() => _catFilter = 'all')),
                        ...kats.map((k) => _GCatTab(
                            label: '${k.emoji} ${k.nama}',
                            active: _catFilter == k.id,
                            onTap: () => setState(() => _catFilter = k.id))),
                      ],
                    ),
                  ),
                  const SizedBox(height: 12),
                  if (items.isEmpty)
                    const Center(
                      child: Padding(
                        padding: EdgeInsets.all(40),
                        child: Column(
                          children: [
                            Text('🏭', style: TextStyle(fontSize: 44)),
                            SizedBox(height: 10),
                            Text('Gudang kosong',
                                style: TextStyle(fontSize: 16, fontWeight: FontWeight.w700)),
                            Text('Tambah stok di Daftar Stok → Gudang',
                                style: TextStyle(fontSize: 13, color: AppColors.text3)),
                          ],
                        ),
                      ),
                    )
                  else
                    GridView.builder(
                      shrinkWrap: true,
                      physics: const NeverScrollableScrollPhysics(),
                      gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                        crossAxisCount: 3,
                        mainAxisSpacing: 10,
                        crossAxisSpacing: 10,
                        childAspectRatio: 0.85,
                      ),
                      itemCount: items.length,
                      itemBuilder: (_, i) {
                        final item = items[i];
                        final inCart = state.isInCart(item.id);
                        final cartItem = state.getCartItem(item.id);
                        return _GProdCard(
                          item: item,
                          inCart: inCart,
                          cartQty: cartItem?.qty,
                          onTap: () async {
                            if (item.qty <= 0) return;
                            final st = context.read<AppState>();
                            // Kalau item sudah di cart → toggle off
                            if (st.isInCart(item.id)) {
                              st.toggleCart(item);
                              return;
                            }
                            // Multi-unit: tanya satuan input
                            if (item.hasBigUnit) {
                              final pickEceran = await _pickGudangUnit(context, item);
                              if (pickEceran == null) return;
                              st.toggleCart(item, isEceran: pickEceran);
                            } else {
                              st.toggleCart(item);
                            }
                          },
                        );
                      },
                    ),
                ],
              ),
            ),
          ),
        ],
      ),
      floatingActionButton: state.cart.isNotEmpty
          ? FloatingActionButton.extended(
              onPressed: () => _openCart(context),
              backgroundColor: AppColors.primary,
              icon: const Text('🛒', style: TextStyle(fontSize: 18)),
              label: Row(
                children: [
                  const Text('Pindahkan ke Toko',
                      style: TextStyle(color: Colors.white, fontWeight: FontWeight.w700)),
                  const SizedBox(width: 8),
                  Container(
                    width: 24,
                    height: 24,
                    decoration: const BoxDecoration(color: AppColors.accent, shape: BoxShape.circle),
                    child: Center(
                      child: Text('${state.cart.length}',
                          style: const TextStyle(
                              fontSize: 12, fontWeight: FontWeight.w800, color: Colors.black)),
                    ),
                  ),
                ],
              ),
            )
          : null,
    );
  }

  void _openCart(BuildContext context) {
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: AppColors.surface,
      shape: const RoundedRectangleBorder(
          borderRadius: BorderRadius.vertical(top: Radius.circular(20))),
      builder: (ctx) => _GCartSheet(onDone: widget.onGoRiwayat),
    );
  }
}

// ─── Cart Sheet (input qty) ────────────────────────────────────────────────────

class _GCartSheet extends StatefulWidget {
  final VoidCallback onDone;
  const _GCartSheet({required this.onDone});

  @override
  State<_GCartSheet> createState() => _GCartSheetState();
}

class _GCartSheetState extends State<_GCartSheet> {
  bool _showPreview = false;
  // Explicit Closing Rule: loading WAJIB punya finally, jangan pop dulu baru loading
  bool _loading = false;

  Future<void> _doConfirm() async {
    if (_loading) return;
    final state = context.read<AppState>();
    final cart = List<CartItem>.from(state.cart);
    if (cart.isEmpty) { showAppToast(context, 'Keranjang kosong!'); return; }

    // Set loading TANPA menutup sheet dulu — ini kunci bug sebelumnya:
    // Navigator.pop dulu → context.mounted = false → LoadingOverlay.hide tidak pernah jalan
    setState(() => _loading = true);

    final warns = <String>[];
    final txId = _uuidG.v4().replaceAll('-', '').substring(0, 12);
    final now = DateTime.now().millisecondsSinceEpoch;
    int totalMoved = 0;
    String lastUnit = '';

    try {
      // ── PRE-CHECK KONEKSI ─────────────────────────────────────────────
      final ok = await FirebaseService.checkConnection()
          .timeout(const Duration(seconds: 6), onTimeout: () => false);
      if (!ok) throw Exception('NoConnection');

      for (final c in cart) {
        final gudangMatches = state.itemsGudang.where((i) => i.id == c.id);
        if (gudangMatches.isEmpty) continue;
        final gudangItem = gudangMatches.first;

        // qtyInPcs = qty cart × konversi (jika user input dalam Kotak, convert ke Pcs)
        final pindahPcs = c.qtyInPcs;

        if (pindahPcs > gudangItem.qty) {
          throw Exception('Stok ${c.nama} di gudang tidak cukup (tersedia: ${gudangItem.qtyDisplay})');
        }

        await FirebaseService.updateItemGudangQty(gudangItem.id, gudangItem.qty - pindahPcs)
            .timeout(const Duration(seconds: 15));

        final tokoMatches = state.items.where(
            (i) => i.nama.toLowerCase().trim() == c.nama.toLowerCase().trim());
        if (tokoMatches.isNotEmpty) {
          final tokoItem = tokoMatches.first;
          // Item lama: update qty + tag dariGudang (kalau belum)
          await FirebaseService.saveItem(ItemModel(
            id: tokoItem.id,
            nama: tokoItem.nama,
            qty: tokoItem.qty + pindahPcs,
            unit: tokoItem.unit,
            min: tokoItem.min,
            emoji: tokoItem.emoji,
            katId: tokoItem.katId,
            harga: tokoItem.harga,
            isiPerBesar: tokoItem.isiPerBesar,
            unitBesar: tokoItem.unitBesar,
            hargaBesar: tokoItem.hargaBesar,
            hargaBesarMember: tokoItem.hargaBesarMember,
            hargaEceran: tokoItem.hargaEceran,
            hargaEceranMember: tokoItem.hargaEceranMember,
            dariGudang: true, // 🏭 Selalu tag — pernah dipindah dari gudang
          )).timeout(const Duration(seconds: 15));
        } else {
          // Item baru di toko — copy semua field gudang termasuk unit system
          final newId = _uuidG.v4().replaceAll('-', '').substring(0, 12);
          await FirebaseService.saveItem(ItemModel(
            id: newId,
            nama: gudangItem.nama,
            qty: pindahPcs, // SELALU dalam satuan terkecil
            unit: gudangItem.unit,
            min: gudangItem.min,
            emoji: gudangItem.emoji,
            katId: gudangItem.katId,
            harga: gudangItem.harga,
            isiPerBesar: gudangItem.isiPerBesar,
            unitBesar: gudangItem.unitBesar,
            hargaBesar: gudangItem.hargaBesar,
            hargaBesarMember: gudangItem.hargaBesarMember,
            hargaEceran: gudangItem.hargaEceran,
            hargaEceranMember: gudangItem.hargaEceranMember,
            dariGudang: true, // 🏭 Tag asal gudang
          )).timeout(const Duration(seconds: 15));
        }

        // Riwayat: simpan dalam unit yang user pilih (lebih informatif)
        await FirebaseService.addHistGudang(HistModel(
          id: _uuidG.v4().replaceAll('-', '').substring(0, 12),
          txId: txId,
          itemId: gudangItem.id,
          namaItem: c.nama,
          emoji: c.emoji,
          unit: c.unit, // 'Kotak' atau 'Pcs' sesuai input user
          qty: c.qty,    // qty dalam unit pilihan user
          namaUser: state.user ?? '-',
          ts: now,
        )).timeout(const Duration(seconds: 15));

        totalMoved += pindahPcs;
        lastUnit = gudangItem.unit;

        if ((gudangItem.qty - pindahPcs) <= gudangItem.min) {
          warns.add('⚠️ ${c.nama} menipis di gudang!');
        }
      }

      state.clearCart();

      // Tutup sheet SETELAH sukses — context masih valid di sini
      if (mounted) {
        Navigator.pop(context);
        final detail = cart.length == 1
            ? 'Berhasil! $totalMoved $lastUnit dipindahkan ke Toko.'
            : 'Berhasil! ${cart.length} jenis ($totalMoved item) dipindahkan ke Toko.';
        showAppToast(context, '✅ $detail');
        widget.onDone();
      }
    } catch (e) {
      // Gagal: sheet TETAP TERBUKA, tampilkan error sebagai toast
      if (mounted) {
        final s = e.toString();
        final msg = s.contains('NoConnection')
            ? '⚠️ Koneksi Server Gagal — pemindahan DIBATALKAN. Coba lagi saat online.'
            : (s.contains('TimeoutException') || s.contains('Timeout'))
                ? '⚠️ Koneksi timeout. Periksa jaringan dan coba lagi.'
                : '⚠️ ${s.replaceAll('Exception: ', '')}';
        showAppToast(context, msg);
      }
    } finally {
      // WAJIB — loading berhenti meski error, sheet masih terbuka
      if (mounted) setState(() => _loading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final state = context.watch<AppState>();
    final cart = state.cart;

    return Container(
      padding: EdgeInsets.fromLTRB(20, 20, 20, MediaQuery.of(context).viewInsets.bottom + 36),
      constraints: BoxConstraints(maxHeight: MediaQuery.of(context).size.height * 0.88),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          const SheetHandle(),
          Row(children: [
            if (_showPreview)
              GestureDetector(
                onTap: () => setState(() => _showPreview = false),
                child: const Padding(
                  padding: EdgeInsets.only(right: 10),
                  child: Icon(Icons.arrow_back_ios_new, size: 18, color: AppColors.text2),
                ),
              ),
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(_showPreview ? '📋 Preview Transfer' : '🛒 Keranjang Gudang',
                    style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w700)),
                Text(_showPreview
                    ? 'Cek kembali sebelum konfirmasi'
                    : 'Atur jumlah yang akan dipindahkan',
                    style: const TextStyle(fontSize: 11, color: AppColors.text3)),
              ]),
            ),
          ]),
          const SizedBox(height: 12),
          Flexible(
            child: cart.isEmpty
                ? const Center(
                    child: Column(mainAxisSize: MainAxisSize.min, children: [
                      Text('🛒', style: TextStyle(fontSize: 44)),
                      SizedBox(height: 10),
                      Text('Keranjang kosong',
                          style: TextStyle(fontSize: 16, fontWeight: FontWeight.w700)),
                    ]),
                  )
                : _showPreview
                    ? _buildPreview(cart)
                    : _buildCartEdit(cart, state),
          ),
          const SizedBox(height: 12),
          if (!_showPreview) ...[
            PrimaryButton(
              label: 'Preview & Konfirmasi →',
              onTap: cart.isEmpty ? () {} : () => setState(() => _showPreview = true),
            ),
            const SizedBox(height: 8),
            PrimaryButton(label: 'Lanjut Pilih', onTap: () => Navigator.pop(context), color: AppColors.text2),
          ] else ...[
            PrimaryButton(
              label: _loading ? '⏳ Memindahkan...' : '✅ Konfirmasi Pindahkan ke Toko',
              onTap: _loading ? () {} : _doConfirm,
            ),
            const SizedBox(height: 8),
            PrimaryButton(
              label: 'Kembali Edit',
              onTap: _loading ? () {} : () => setState(() => _showPreview = false),
              color: AppColors.text2,
            ),
          ],
        ],
      ),
    );
  }

  Widget _buildCartEdit(List<CartItem> cart, AppState state) {
    return ListView.separated(
      shrinkWrap: true,
      itemCount: cart.length,
      separatorBuilder: (_, __) => Divider(color: AppColors.border, height: 1),
      itemBuilder: (_, i) {
        final c = cart[i];
        return _CartEditRow(cartItem: c, state: state);
      },
    );
  }

  Widget _buildPreview(List<CartItem> cart) {
    final total = cart.fold<int>(0, (a, c) => a + c.qty);
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Flexible(
          child: ListView.builder(
            shrinkWrap: true,
            itemCount: cart.length,
            itemBuilder: (_, i) {
              final c = cart[i];
              final remaining = c.maxQty - c.qty;
              return Padding(
                padding: const EdgeInsets.symmetric(vertical: 8),
                child: Row(children: [
                  Text(c.emoji, style: const TextStyle(fontSize: 20)),
                  const SizedBox(width: 10),
                  Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Text(c.nama, style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 13)),
                    Row(children: [
                      _PreviewBadge('Gudang: ${c.maxQty}→$remaining ${c.unit}', AppColors.orange),
                      const SizedBox(width: 6),
                      _PreviewBadge('Toko +${c.qty} ${c.unit}', AppColors.primary),
                    ]),
                  ])),
                ]),
              );
            },
          ),
        ),
        const SizedBox(height: 8),
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
          decoration: BoxDecoration(color: AppColors.surface2, borderRadius: BorderRadius.circular(10)),
          child: Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
            Text('${cart.length} jenis · $total item', style: const TextStyle(fontSize: 13, color: AppColors.text2)),
            const Text('Gudang → Toko', style: TextStyle(fontSize: 14, fontWeight: FontWeight.w800, color: AppColors.primary)),
          ]),
        ),
      ],
    );
  }
}

class _CartEditRow extends StatefulWidget {
  final CartItem cartItem;
  final AppState state;
  const _CartEditRow({required this.cartItem, required this.state});

  @override
  State<_CartEditRow> createState() => _CartEditRowState();
}

class _CartEditRowState extends State<_CartEditRow> {
  late final TextEditingController _ctrl;

  @override
  void initState() {
    super.initState();
    _ctrl = TextEditingController(text: '${widget.cartItem.qty}');
  }

  @override
  void dispose() { _ctrl.dispose(); super.dispose(); }

  void _setQty(int v) {
    final clamped = v.clamp(1, widget.cartItem.maxQty);
    widget.state.updateCartQty(widget.cartItem.id, clamped);
    if (_ctrl.text != '$clamped') {
      _ctrl.value = TextEditingValue(
        text: '$clamped',
        selection: TextSelection.collapsed(offset: '$clamped'.length),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final c = widget.cartItem;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 10),
      child: Row(children: [
        Text(c.emoji, style: const TextStyle(fontSize: 20)),
        const SizedBox(width: 8),
        Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(c.nama, style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 13)),
          Text('Tersedia: ${c.maxQty} ${c.unit}', style: const TextStyle(fontSize: 11, color: AppColors.text3)),
        ])),
        // Qty input — Bug 3: tap field to select all, easy to retype
        Row(children: [
          _GQtyBtn(label: '−', onTap: () => _setQty(c.qty - 1)),
          GestureDetector(
            onTap: () => _ctrl.selection = TextSelection(baseOffset: 0, extentOffset: _ctrl.text.length),
            child: SizedBox(
              width: 50,
              child: TextField(
                controller: _ctrl,
                keyboardType: TextInputType.number,
                textAlign: TextAlign.center,
                style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w700),
                decoration: InputDecoration(
                  filled: true,
                  fillColor: AppColors.surface2,
                  border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(8),
                      borderSide: const BorderSide(color: AppColors.border, width: 1.5)),
                  enabledBorder: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(8),
                      borderSide: const BorderSide(color: AppColors.border, width: 1.5)),
                  focusedBorder: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(8),
                      borderSide: const BorderSide(color: AppColors.primary, width: 1.5)),
                  contentPadding: const EdgeInsets.symmetric(vertical: 5),
                ),
                onTap: () => _ctrl.selection = TextSelection(baseOffset: 0, extentOffset: _ctrl.text.length),
                onChanged: (v) {
                  final parsed = int.tryParse(v);
                  if (parsed != null) _setQty(parsed);
                },
                onSubmitted: (v) {
                  final parsed = int.tryParse(v);
                  if (parsed != null) _setQty(parsed);
                  else _setQty(1);
                },
              ),
            ),
          ),
          _GQtyBtn(label: '＋', onTap: () => _setQty(c.qty + 1)),
        ]),
        const SizedBox(width: 6),
        GestureDetector(
          onTap: () => widget.state.removeFromCart(c.id),
          child: const Icon(Icons.delete_outline, color: AppColors.red, size: 20),
        ),
      ]),
    );
  }
}

class _PreviewBadge extends StatelessWidget {
  final String text;
  final Color color;
  const _PreviewBadge(this.text, this.color);

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
      decoration: BoxDecoration(
        color: color.withOpacity(0.1),
        borderRadius: BorderRadius.circular(6),
        border: Border.all(color: color.withOpacity(0.5), width: 1),
      ),
      child: Text(text, style: TextStyle(fontSize: 10, color: color, fontWeight: FontWeight.w600)),
    );
  }
}

// ─── TAB 1: Riwayat Gudang ────────────────────────────────────────────────────

class _RiwayatGudangTab extends StatefulWidget {
  const _RiwayatGudangTab();

  @override
  State<_RiwayatGudangTab> createState() => _RiwayatGudangTabState();
}

class _RiwayatGudangTabState extends State<_RiwayatGudangTab> {
  String _calType = 'today';
  int _calYear = DateTime.now().year;
  int _calMonth = DateTime.now().month;
  final Set<String> _expanded = {};

  String _toDs(int ts) {
    final d = DateTime.fromMillisecondsSinceEpoch(ts);
    return '${d.year}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';
  }

  List<HistModel> _getFiltered(List<HistModel> all, String? user, String role) {
    final now = DateTime.now();
    final todayStr = _toDs(now.millisecondsSinceEpoch);
    var filtered = all;
    if (role == 'karyawan' && user != null) {
      filtered = filtered.where((h) => h.namaUser == user).toList();
    }
    if (_calType == 'today') return filtered.where((h) => _toDs(h.ts) == todayStr).toList();
    if (_calType == 'month') {
      final prefix = '$_calYear-${_calMonth.toString().padLeft(2, '0')}';
      return filtered.where((h) => _toDs(h.ts).startsWith(prefix)).toList();
    }
    if (_calType == 'year') return filtered.where((h) => _toDs(h.ts).startsWith('$_calYear')).toList();
    return filtered.where((h) => _toDs(h.ts) == todayStr).toList();
  }

  // Group by txId → list of sessions (each session = list of HistModel sharing txId)
  List<List<HistModel>> _groupByTx(List<HistModel> items) {
    final map = <String, List<HistModel>>{};
    for (final h in items) {
      map.putIfAbsent(h.txId, () => []).add(h);
    }
    final sessions = map.values.toList();
    sessions.sort((a, b) {
      final maxA = a.fold<int>(0, (m, h) => h.ts > m ? h.ts : m);
      final maxB = b.fold<int>(0, (m, h) => h.ts > m ? h.ts : m);
      return maxB.compareTo(maxA);
    });
    return sessions;
  }

  Future<void> _showCancelSheet(BuildContext context, List<HistModel> items) async {
    await showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: AppColors.surface,
      shape: const RoundedRectangleBorder(
          borderRadius: BorderRadius.vertical(top: Radius.circular(20))),
      builder: (ctx) => _CancelReasonSheet(
        items: items,
        onConfirm: (reason) async {
          Navigator.pop(ctx);
          await _doBatalkan(context, items, reason);
        },
      ),
    );
  }

  Future<void> _doBatalkan(BuildContext context, List<HistModel> items, String reason) async {
    if (!context.mounted) return;
    final state = context.read<AppState>();
    state.setSyncing(true);
    try {
      for (final h in items) {
        if (h.itemId.isEmpty) continue; // old records without itemId

        // Kembalikan ke gudang
        final gudangList = state.itemsGudang.where((i) => i.id == h.itemId);
        if (gudangList.isNotEmpty) {
          await FirebaseService.updateItemGudangQty(h.itemId, gudangList.first.qty + h.qty);
        }

        // Kurangi dari toko — match by name (toko & gudang have different doc IDs)
        final tokoList = state.items.where(
          (i) => i.nama.toLowerCase().trim() == h.namaItem.toLowerCase().trim());
        if (tokoList.isNotEmpty) {
          final tokoItem = tokoList.first;
          final newQty = (tokoItem.qty - h.qty).clamp(0, 999999);
          await FirebaseService.updateItemQty(tokoItem.id, newQty);
          // Kalau qty jadi 0 dan item ini dibuat saat transfer (tidak ada sebelumnya), biarkan saja di 0
        }
      }

      // Tandai semua record dalam txId ini sebagai dibatalkan
      await FirebaseService.cancelGudangTx(items.first.txId, reason);

      if (context.mounted) showAppToast(context, '✅ Transaksi berhasil dibatalkan!');
    } catch (e) {
      if (context.mounted) showAppToast(context, 'Error: $e');
    }
    state.setSyncing(false);
  }

  @override
  Widget build(BuildContext context) {
    final state = context.watch<AppState>();
    final role = state.role ?? 'karyawan';
    final filtered = _getFiltered(state.histGudang, state.user, role);
    final sessions = _groupByTx(filtered);
    final totalQ = filtered.where((h) => !h.cancelled).fold<int>(0, (a, h) => a + h.qty);
    final activeSessions = sessions.where((s) => !s.first.cancelled).length;

    return SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(14, 14, 14, 90),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text('Riwayat Pengambilan',
              style: TextStyle(fontSize: 20, fontWeight: FontWeight.w700)),
          Text(
            role == 'karyawan' ? 'Riwayat pengambilan anda' : 'Stok dipindahkan dari gudang ke toko',
            style: const TextStyle(fontSize: 12, color: AppColors.text3),
          ),
          const SizedBox(height: 12),

          // Date filter — owner only
          if (role == 'owner') ...[
            Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: AppColors.surface,
                border: Border.all(color: AppColors.border, width: 1.5),
                borderRadius: BorderRadius.circular(14),
              ),
              child: Column(
                children: [
                  SingleChildScrollView(
                    scrollDirection: Axis.horizontal,
                    child: Row(children: [
                      for (final t in [['today', 'Hari Ini'], ['month', 'Bulanan'], ['year', 'Tahunan']])
                        Padding(
                          padding: const EdgeInsets.only(right: 6),
                          child: GestureDetector(
                            onTap: () => setState(() => _calType = t[0]),
                            child: Container(
                              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 7),
                              decoration: BoxDecoration(
                                color: _calType == t[0] ? AppColors.primary : AppColors.surface,
                                border: Border.all(
                                    color: _calType == t[0] ? AppColors.primary : AppColors.border,
                                    width: 1.5),
                                borderRadius: BorderRadius.circular(20),
                              ),
                              child: Text(t[1],
                                  style: TextStyle(
                                      fontSize: 12,
                                      fontWeight: FontWeight.w600,
                                      color: _calType == t[0] ? Colors.white : AppColors.text2)),
                            ),
                          ),
                        ),
                    ]),
                  ),
                  if (_calType == 'month') ...[
                    const SizedBox(height: 10),
                    Row(children: [
                      IconButton(
                          onPressed: () => setState(() => _calYear--),
                          icon: const Icon(Icons.arrow_left)),
                      Expanded(child: Center(child: Text('$_calYear',
                          style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 15)))),
                      IconButton(
                          onPressed: () => setState(() => _calYear++),
                          icon: const Icon(Icons.arrow_right)),
                    ]),
                    GridView.count(
                      crossAxisCount: 4,
                      shrinkWrap: true,
                      physics: const NeverScrollableScrollPhysics(),
                      mainAxisSpacing: 6,
                      crossAxisSpacing: 6,
                      childAspectRatio: 1.5,
                      children: List.generate(12, (i) {
                        const bulan = ['Jan','Feb','Mar','Apr','Mei','Jun','Jul','Agu','Sep','Okt','Nov','Des'];
                        final active = i + 1 == _calMonth;
                        return GestureDetector(
                          onTap: () => setState(() => _calMonth = i + 1),
                          child: Container(
                            decoration: BoxDecoration(
                              color: active ? AppColors.primary : AppColors.surface2,
                              border: Border.all(
                                  color: active ? AppColors.primary : AppColors.border, width: 1.5),
                              borderRadius: BorderRadius.circular(10),
                            ),
                            child: Center(
                                child: Text(bulan[i],
                                    style: TextStyle(
                                        fontSize: 12,
                                        fontWeight: FontWeight.w600,
                                        color: active ? Colors.white : AppColors.text2))),
                          ),
                        );
                      }),
                    ),
                  ],
                  if (_calType == 'year') ...[
                    const SizedBox(height: 10),
                    Row(children: [
                      IconButton(
                          onPressed: () => setState(() => _calYear -= 8),
                          icon: const Icon(Icons.arrow_left)),
                      Expanded(child: Center(child: Text('$_calYear',
                          style: const TextStyle(fontWeight: FontWeight.w800)))),
                      IconButton(
                          onPressed: () => setState(() => _calYear += 8),
                          icon: const Icon(Icons.arrow_right)),
                    ]),
                    GridView.count(
                      crossAxisCount: 4,
                      shrinkWrap: true,
                      physics: const NeverScrollableScrollPhysics(),
                      mainAxisSpacing: 6,
                      crossAxisSpacing: 6,
                      childAspectRatio: 1.5,
                      children: List.generate(8, (i) {
                        final y = (_calYear ~/ 8) * 8 + i;
                        final active = y == _calYear;
                        return GestureDetector(
                          onTap: () => setState(() => _calYear = y),
                          child: Container(
                            decoration: BoxDecoration(
                              color: active ? AppColors.primary : AppColors.surface2,
                              border: Border.all(
                                  color: active ? AppColors.primary : AppColors.border, width: 1.5),
                              borderRadius: BorderRadius.circular(10),
                            ),
                            child: Center(
                                child: Text('$y',
                                    style: TextStyle(
                                        fontSize: 12,
                                        fontWeight: FontWeight.w600,
                                        color: active ? Colors.white : AppColors.text2))),
                          ),
                        );
                      }),
                    ),
                  ],
                ],
              ),
            ),
            const SizedBox(height: 12),
          ] else ...[
            // Karyawan: fixed "Hari Ini" chip
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 7),
              decoration: BoxDecoration(
                  color: AppColors.primary, borderRadius: BorderRadius.circular(20)),
              child: const Text('Hari Ini',
                  style: TextStyle(fontSize: 12, fontWeight: FontWeight.w700, color: Colors.white)),
            ),
            const SizedBox(height: 12),
          ],

          // Stats
          Row(children: [
            Expanded(child: _StatCard(value: '$activeSessions', label: 'Transaksi')),
            const SizedBox(width: 8),
            Expanded(child: _StatCard(value: '$totalQ', label: 'Total Diambil')),
          ]),
          const SizedBox(height: 12),

          // Sessions list
          if (sessions.isEmpty)
            const Center(
              child: Padding(
                padding: EdgeInsets.all(40),
                child: Column(children: [
                  Icon(Icons.history, size: 52, color: AppColors.text3),
                  SizedBox(height: 10),
                  Text('Belum ada riwayat',
                      style: TextStyle(fontSize: 16, color: AppColors.text3)),
                ]),
              ),
            )
          else
            ...sessions.map((session) {
              final isCancelled = session.first.cancelled;
              final sessionTs = session.fold<int>(session.first.ts, (m, h) => h.ts < m ? h.ts : m);
              final d = DateTime.fromMillisecondsSinceEpoch(sessionTs);
              final tgl = DateFormat('EEEE, d MMM yyyy', 'id_ID').format(d);
              final jam = DateFormat('HH:mm').format(d);
              final txId = session.first.txId;
              final isOpen = _expanded.contains(txId);
              final totalItems = session.fold<int>(0, (a, h) => a + h.qty);
              final namaUser = session.first.namaUser;

              return Container(
                margin: const EdgeInsets.only(bottom: 8),
                decoration: BoxDecoration(
                  color: isCancelled ? const Color(0xFFfafafa) : AppColors.surface,
                  border: Border.all(
                      color: isCancelled ? const Color(0xFFe0e0e0) : AppColors.border,
                      width: 1.5),
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Column(children: [
                  InkWell(
                    onTap: () => setState(() {
                      if (isOpen) _expanded.remove(txId);
                      else _expanded.add(txId);
                    }),
                    borderRadius: BorderRadius.circular(10),
                    child: Padding(
                      padding: const EdgeInsets.all(14),
                      child: Row(children: [
                        CircleAvatar(
                          radius: 19,
                          backgroundColor: isCancelled ? AppColors.text3 : AppColors.primaryLight,
                          child: Text(namaUser[0].toUpperCase(),
                              style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w700)),
                        ),
                        const SizedBox(width: 10),
                        Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                          Text(namaUser,
                              style: TextStyle(
                                  fontSize: 13,
                                  fontWeight: FontWeight.w700,
                                  color: isCancelled ? AppColors.text3 : AppColors.text)),
                          Text('$tgl, $jam',
                              style: const TextStyle(fontSize: 11, color: AppColors.text3)),
                          if (isCancelled)
                            Text('Alasan: ${session.first.cancelReason}',
                                style: const TextStyle(
                                    fontSize: 11,
                                    color: AppColors.red,
                                    fontStyle: FontStyle.italic)),
                        ])),
                        Column(crossAxisAlignment: CrossAxisAlignment.end, children: [
                          if (isCancelled)
                            Container(
                              padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                              decoration: BoxDecoration(
                                color: const Color(0xFFffebee),
                                border: Border.all(color: AppColors.red, width: 1),
                                borderRadius: BorderRadius.circular(6),
                              ),
                              child: const Text('DIBATALKAN',
                                  style: TextStyle(fontSize: 9, fontWeight: FontWeight.w800, color: AppColors.red)),
                            )
                          else
                            Text('$totalItems item',
                                style: const TextStyle(
                                    fontSize: 12, fontWeight: FontWeight.w700, color: AppColors.red)),
                          Text(isOpen ? 'Tutup ▲' : 'Detail ▼',
                              style: const TextStyle(
                                  fontSize: 11, color: AppColors.primary, fontWeight: FontWeight.w600)),
                        ]),
                      ]),
                    ),
                  ),
                  if (isOpen)
                    Padding(
                      padding: const EdgeInsets.fromLTRB(14, 0, 14, 12),
                      child: Column(children: [
                        Divider(color: AppColors.border, height: 1),
                        const SizedBox(height: 8),
                        ...session.map((h) => Padding(
                          padding: const EdgeInsets.symmetric(vertical: 5),
                          child: Row(children: [
                            Text(h.emoji, style: const TextStyle(fontSize: 18)),
                            const SizedBox(width: 8),
                            Expanded(child: Text(h.namaItem,
                                style: TextStyle(
                                    fontSize: 13,
                                    fontWeight: FontWeight.w600,
                                    color: isCancelled ? AppColors.text3 : AppColors.text,
                                    decoration: isCancelled ? TextDecoration.lineThrough : null))),
                            Text('−${h.qty} ${h.unit}',
                                style: TextStyle(
                                    fontWeight: FontWeight.w700,
                                    color: isCancelled ? AppColors.text3 : AppColors.red,
                                    fontSize: 13,
                                    decoration: isCancelled ? TextDecoration.lineThrough : null)),
                          ]),
                        )),
                        if (!isCancelled) ...[
                          const SizedBox(height: 10),
                          GestureDetector(
                            onTap: () => _showCancelSheet(context, session),
                            child: Container(
                              width: double.infinity,
                              padding: const EdgeInsets.symmetric(vertical: 9),
                              decoration: BoxDecoration(
                                color: const Color(0xFFffebee),
                                border: Border.all(color: AppColors.red, width: 1.5),
                                borderRadius: BorderRadius.circular(8),
                              ),
                              child: const Text('🔄 Batalkan & Kembalikan Stok',
                                  textAlign: TextAlign.center,
                                  style: TextStyle(
                                      fontSize: 12,
                                      fontWeight: FontWeight.w700,
                                      color: AppColors.red)),
                            ),
                          ),
                        ],
                      ]),
                    ),
                ]),
              );
            }),
        ],
      ),
    );
  }
}

// ─── Cancel Reason Sheet ───────────────────────────────────────────────────────

class _CancelReasonSheet extends StatefulWidget {
  final List<HistModel> items;
  final Future<void> Function(String reason) onConfirm;

  const _CancelReasonSheet({required this.items, required this.onConfirm});

  @override
  State<_CancelReasonSheet> createState() => _CancelReasonSheetState();
}

class _CancelReasonSheetState extends State<_CancelReasonSheet> {
  String _selected = 'Salah input';
  final _otherCtrl = TextEditingController();
  bool _loading = false;

  static const _reasons = ['Salah input', 'Stok sudah kembali', 'Lainnya'];

  @override
  void dispose() { _otherCtrl.dispose(); super.dispose(); }

  Future<void> _confirm() async {
    final reason = _selected == 'Lainnya'
        ? _otherCtrl.text.trim().isNotEmpty ? _otherCtrl.text.trim() : 'Lainnya'
        : _selected;
    setState(() => _loading = true);
    await widget.onConfirm(reason);
    if (mounted) setState(() => _loading = false);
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
          const Text('🔄 Batalkan Transaksi',
              style: TextStyle(fontSize: 18, fontWeight: FontWeight.w700, color: AppColors.red)),
          const SizedBox(height: 4),
          Text('${widget.items.length} item akan dikembalikan ke gudang.',
              style: const TextStyle(fontSize: 13, color: AppColors.text2)),
          const SizedBox(height: 16),
          const Text('Alasan pembatalan:',
              style: TextStyle(fontSize: 13, fontWeight: FontWeight.w600)),
          const SizedBox(height: 8),
          ..._reasons.map((r) => RadioListTile<String>(
            value: r,
            groupValue: _selected,
            activeColor: AppColors.primary,
            contentPadding: EdgeInsets.zero,
            dense: true,
            title: Text(r, style: const TextStyle(fontSize: 14)),
            onChanged: (v) => setState(() => _selected = v!),
          )),
          if (_selected == 'Lainnya') ...[
            const SizedBox(height: 6),
            AppTextField(
              label: 'Tuliskan alasan',
              controller: _otherCtrl,
              hint: 'cth. input tertukar',
            ),
          ],
          const SizedBox(height: 16),
          PrimaryButton(
            label: _loading ? 'Memproses...' : '🔄 Konfirmasi Pembatalan',
            onTap: _loading ? () {} : _confirm,
            color: AppColors.red,
          ),
          const SizedBox(height: 8),
          PrimaryButton(label: 'Batal', onTap: () => Navigator.pop(context), color: AppColors.text2),
        ],
      ),
    );
  }
}

// ─── Stat Card ────────────────────────────────────────────────────────────────

class _StatCard extends StatelessWidget {
  final String value, label;
  const _StatCard({required this.value, required this.label});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
      decoration: BoxDecoration(
        color: AppColors.surface,
        border: Border.all(color: AppColors.border, width: 1.5),
        borderRadius: BorderRadius.circular(10),
      ),
      child: Column(children: [
        Text(value, style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w800)),
        const SizedBox(height: 2),
        Text(label, style: const TextStyle(fontSize: 10, color: AppColors.text3)),
      ]),
    );
  }
}

// ─── Shared Widgets ───────────────────────────────────────────────────────────

class _GCatTab extends StatelessWidget {
  final String label;
  final bool active;
  final VoidCallback onTap;

  const _GCatTab({required this.label, required this.active, required this.onTap});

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
              color: active ? AppColors.primary : AppColors.border, width: 1.5),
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

class _GProdCard extends StatelessWidget {
  final ItemModel item;
  final bool inCart;
  final int? cartQty;
  final VoidCallback onTap;

  const _GProdCard(
      {required this.item,
      required this.inCart,
      this.cartQty,
      required this.onTap});

  @override
  Widget build(BuildContext context) {
    final out = item.qty <= 0;
    final low = item.qty <= item.min;
    Color borderColor = AppColors.border;
    Color bgColor = AppColors.surface;
    if (inCart) {
      borderColor = AppColors.primary;
      bgColor = const Color(0xFFe8f5e9);
    } else if (out) {
      borderColor = AppColors.red;
    } else if (low) {
      borderColor = AppColors.orange;
    }

    return GestureDetector(
      onTap: onTap,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 150),
        padding: const EdgeInsets.all(8),
        decoration: BoxDecoration(
          color: out ? AppColors.surface.withOpacity(0.4) : bgColor,
          border: Border.all(color: borderColor, width: 1.5),
          borderRadius: BorderRadius.circular(14),
        ),
        child: Stack(
          children: [
            Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Text(item.emoji, style: const TextStyle(fontSize: 32)),
                const SizedBox(height: 4),
                Text(item.nama,
                    textAlign: TextAlign.center,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w600)),
                const SizedBox(height: 2),
                Text(
                  out ? 'Habis' : item.qtyDisplay,
                  textAlign: TextAlign.center,
                  style: TextStyle(
                      fontSize: 11,
                      color: out
                          ? AppColors.red
                          : low
                              ? AppColors.orange
                              : AppColors.text3,
                      fontWeight: (out || low) ? FontWeight.w600 : FontWeight.normal),
                ),
              ],
            ),
            if (inCart && cartQty != null)
              Positioned(
                  top: 0,
                  left: 0,
                  child: Container(
                      padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 2),
                      decoration: BoxDecoration(
                          color: AppColors.primary,
                          borderRadius: BorderRadius.circular(20)),
                      child: Text('✓ $cartQty',
                          style: const TextStyle(
                              color: Colors.white, fontSize: 9, fontWeight: FontWeight.w700)))),
            if (out)
              Positioned(
                  top: 0,
                  right: 0,
                  child: Container(
                      padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 2),
                      decoration: BoxDecoration(
                          color: AppColors.red, borderRadius: BorderRadius.circular(20)),
                      child: const Text('Habis',
                          style: TextStyle(
                              color: Colors.white, fontSize: 8, fontWeight: FontWeight.w700)))),
            if (low && !out && !inCart)
              Positioned(
                  top: 0,
                  right: 0,
                  child: Container(
                      padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 2),
                      decoration: BoxDecoration(
                          color: AppColors.orange, borderRadius: BorderRadius.circular(20)),
                      child: const Text('Menipis',
                          style: TextStyle(
                              color: Colors.white, fontSize: 8, fontWeight: FontWeight.w700)))),
          ],
        ),
      ),
    );
  }
}

class _GQtyBtn extends StatelessWidget {
  final String label;
  final VoidCallback onTap;
  const _GQtyBtn({required this.label, required this.onTap});

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        width: 30,
        height: 30,
        decoration: BoxDecoration(
            color: AppColors.surface2,
            border: Border.all(color: AppColors.border, width: 1.5),
            borderRadius: BorderRadius.circular(8)),
        child: Center(
            child: Text(label,
                style: const TextStyle(
                    fontSize: 18, fontWeight: FontWeight.w700, color: AppColors.text2))),
      ),
    );
  }
}
