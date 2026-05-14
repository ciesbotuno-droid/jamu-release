import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:uuid/uuid.dart';
import '../services/app_state.dart';
import '../services/firebase_service.dart';
import '../models/models.dart';
import '../utils/theme.dart';
import '../widgets/shared_widgets.dart';

const _uuid2 = Uuid();

class AmbilStokScreen extends StatefulWidget {
  const AmbilStokScreen({super.key});

  @override
  State<AmbilStokScreen> createState() => _AmbilStokScreenState();
}

class _AmbilStokScreenState extends State<AmbilStokScreen> {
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
    var items = state.items;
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
                  const Text('Ambil Stok', style: TextStyle(fontSize: 20, fontWeight: FontWeight.w700)),
                  const Text('Pilih item → masuk keranjang', style: TextStyle(fontSize: 12, color: AppColors.text3)),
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
                      border: OutlineInputBorder(borderRadius: BorderRadius.circular(10), borderSide: const BorderSide(color: AppColors.border, width: 1.5)),
                      enabledBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(10), borderSide: const BorderSide(color: AppColors.border, width: 1.5)),
                      focusedBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(10), borderSide: const BorderSide(color: AppColors.primary, width: 1.5)),
                      contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
                    ),
                  ),
                  const SizedBox(height: 12),
                  // Category tabs
                  SingleChildScrollView(
                    scrollDirection: Axis.horizontal,
                    child: Row(
                      children: [
                        _CatTab2(label: '📦 Semua', active: _catFilter == 'all', onTap: () => setState(() => _catFilter = 'all')),
                        ...kats.map((k) => _CatTab2(label: '${k.emoji} ${k.nama}', active: _catFilter == k.id, onTap: () => setState(() => _catFilter = k.id))),
                      ],
                    ),
                  ),
                  const SizedBox(height: 12),
                  // Grid
                  if (items.isEmpty)
                    const Center(
                      child: Padding(
                        padding: EdgeInsets.all(40),
                        child: Column(
                          children: [
                            Text('📦', style: TextStyle(fontSize: 44)),
                            SizedBox(height: 10),
                            Text('Tidak ada item', style: TextStyle(fontSize: 16, fontWeight: FontWeight.w700)),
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
                        final c = item.statusClass;
                        return _ProdCard(
                          item: item,
                          inCart: inCart,
                          cartQty: cartItem?.qty,
                          statusClass: c,
                          onTap: () {
                            if (item.qty <= 0) return;
                            context.read<AppState>().toggleCart(item);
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
                  const Text('Keranjang', style: TextStyle(color: Colors.white, fontWeight: FontWeight.w700)),
                  const SizedBox(width: 8),
                  Container(
                    width: 24,
                    height: 24,
                    decoration: const BoxDecoration(
                      color: AppColors.accent,
                      shape: BoxShape.circle,
                    ),
                    child: Center(
                      child: Text('${state.cart.length}',
                          style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w800, color: Colors.black)),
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
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(20))),
      builder: (ctx) => const _CartSheet(),
    );
  }
}

class _CatTab2 extends StatelessWidget {
  final String label;
  final bool active;
  final VoidCallback onTap;

  const _CatTab2({required this.label, required this.active, required this.onTap});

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

class _ProdCard extends StatelessWidget {
  final ItemModel item;
  final bool inCart;
  final int? cartQty;
  final String statusClass;
  final VoidCallback onTap;

  const _ProdCard({required this.item, required this.inCart, this.cartQty, required this.statusClass, required this.onTap});

  @override
  Widget build(BuildContext context) {
    final out = item.qty <= 0;
    Color borderColor = AppColors.border;
    Color bgColor = AppColors.surface;
    if (inCart) { borderColor = AppColors.primary; bgColor = const Color(0xFFe8f5e9); }
    else if (statusClass == 'low') borderColor = AppColors.orange;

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
                Text(item.nama, textAlign: TextAlign.center, maxLines: 2, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w600)),
                const SizedBox(height: 2),
                Text(
                  out ? 'Habis' : item.qtyDisplay,
                  textAlign: TextAlign.center,
                  style: TextStyle(fontSize: 11, color: out ? AppColors.red : statusClass == 'low' ? AppColors.orange : AppColors.text3, fontWeight: statusClass != 'ok' ? FontWeight.w600 : FontWeight.normal),
                ),
              ],
            ),
            if (inCart && cartQty != null)
              Positioned(top: 0, left: 0, child: Container(padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 2), decoration: BoxDecoration(color: AppColors.primary, borderRadius: BorderRadius.circular(20)), child: Text('✓ $cartQty', style: const TextStyle(color: Colors.white, fontSize: 9, fontWeight: FontWeight.w700)))),
            if (statusClass == 'low' && !out && !inCart)
              Positioned(top: 0, right: 0, child: Container(padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 2), decoration: BoxDecoration(color: AppColors.orange, borderRadius: BorderRadius.circular(20)), child: const Text('Menipis', style: TextStyle(color: Colors.white, fontSize: 8, fontWeight: FontWeight.w700)))),
            if (out)
              Positioned(top: 0, right: 0, child: Container(padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 2), decoration: BoxDecoration(color: AppColors.red, borderRadius: BorderRadius.circular(20)), child: const Text('Habis', style: TextStyle(color: Colors.white, fontSize: 8, fontWeight: FontWeight.w700)))),
          ],
        ),
      ),
    );
  }
}

class _CartSheet extends StatefulWidget {
  const _CartSheet();

  @override
  State<_CartSheet> createState() => _CartSheetState();
}

class _CartSheetState extends State<_CartSheet> {
  // Explicit Closing Rule: loading WAJIB punya kondisi stop (finally block)
  bool _loading = false;

  Future<void> _confirm() async {
    if (_loading) return; // Cegah double-tap
    final state = context.read<AppState>();
    final cart = List<CartItem>.from(state.cart);
    if (cart.isEmpty) { showAppToast(context, 'Keranjang kosong!'); return; }
    final items = state.items;
    final warns = <String>[];

    // Set loading — WAJIB dimatikan di finally agar tidak gantung selamanya
    setState(() => _loading = true);
    state.setSyncing(true);

    try {
      for (final c in cart) {
        // Cari item dengan aman — tidak throw jika tidak ditemukan
        ItemModel? item;
        try {
          item = items.firstWhere((i) => i.id == c.id);
        } catch (_) {
          continue; // item tidak ditemukan di data lokal, lewati
        }
        if (c.qty > item.qty) { warns.add('${c.nama}: stok hanya ${item.qty}'); continue; }
        final newQty = item.qty - c.qty;

        // Timeout 15 detik — jika lebih, lempar TimeoutException
        await FirebaseService.updateItemQty(item.id, newQty)
            .timeout(const Duration(seconds: 15));
        final id = _uuid2.v4().replaceAll('-', '').substring(0, 12);
        await FirebaseService.addHist(HistModel(
          id: id, namaItem: c.nama, emoji: c.emoji, unit: c.unit,
          qty: c.qty, namaUser: state.user ?? '-', ts: DateTime.now().millisecondsSinceEpoch,
        )).timeout(const Duration(seconds: 15));

        if (newQty <= item.min) warns.add('⚠️ ${c.nama} menipis!');
      }
      // Hanya clear cart setelah semua operasi sukses
      state.clearCart();
      if (mounted) {
        Navigator.pop(context);
        showAppToast(context, warns.isNotEmpty ? warns.first : '✅ Semua item berhasil diambil!');
      }
    } catch (e) {
      // Error handling eksplisit — tidak dibiarkan gantung
      if (mounted) {
        final msg = e.toString().contains('TimeoutException')
            ? '⚠️ Koneksi timeout. Periksa jaringan dan coba lagi.'
            : '⚠️ Gagal menyimpan: ${e.toString().split(':').first}. Coba lagi.';
        showAppToast(context, msg);
      }
    } finally {
      // WAJIB dieksekusi — loading PASTI berhenti meski error
      state.setSyncing(false);
      if (mounted) setState(() => _loading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final state = context.watch<AppState>();
    final cart = state.cart;
    final total = cart.fold<int>(0, (a, c) => a + c.qty);

    return Container(
      padding: EdgeInsets.fromLTRB(20, 20, 20, MediaQuery.of(context).viewInsets.bottom + 36),
      constraints: BoxConstraints(maxHeight: MediaQuery.of(context).size.height * 0.86),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          const SheetHandle(),
          const Align(alignment: Alignment.centerLeft, child: Text('🛒 Keranjang', style: TextStyle(fontSize: 18, fontWeight: FontWeight.w700))),
          Text('${cart.length} item dipilih', style: const TextStyle(fontSize: 13, color: AppColors.text3)),
          const SizedBox(height: 12),
          Flexible(
            child: cart.isEmpty
                ? const Center(child: Column(mainAxisSize: MainAxisSize.min, children: [Text('🛒', style: TextStyle(fontSize: 44)), SizedBox(height: 10), Text('Keranjang kosong', style: TextStyle(fontSize: 16, fontWeight: FontWeight.w700))]))
                : ListView.builder(
                    shrinkWrap: true,
                    itemCount: cart.length,
                    itemBuilder: (_, i) {
                      final c = cart[i];
                      return Padding(
                        padding: const EdgeInsets.symmetric(vertical: 8),
                        child: Row(children: [
                          Text(c.emoji, style: const TextStyle(fontSize: 24)),
                          const SizedBox(width: 10),
                          Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                            Text(c.nama, style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 14)),
                            Text('Tersedia: ${c.maxQty} ${c.unit}', style: const TextStyle(fontSize: 11, color: AppColors.text3)),
                          ])),
                          // Qty controls
                          Row(children: [
                            _QtyBtn(label: '−', onTap: () => state.updateCartQty(c.id, c.qty - 1)),
                            SizedBox(
                              width: 50,
                              child: TextField(
                                keyboardType: TextInputType.number,
                                textAlign: TextAlign.center,
                                controller: TextEditingController(text: '${c.qty}')..selection = TextSelection.collapsed(offset: '${c.qty}'.length),
                                style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w700),
                                decoration: InputDecoration(
                                  filled: true, fillColor: AppColors.surface2,
                                  border: OutlineInputBorder(borderRadius: BorderRadius.circular(8), borderSide: const BorderSide(color: AppColors.border, width: 1.5)),
                                  enabledBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(8), borderSide: const BorderSide(color: AppColors.border, width: 1.5)),
                                  contentPadding: const EdgeInsets.symmetric(vertical: 5),
                                ),
                                onChanged: (v) => state.updateCartQty(c.id, int.tryParse(v) ?? c.qty),
                              ),
                            ),
                            _QtyBtn(label: '＋', onTap: () => state.updateCartQty(c.id, c.qty + 1)),
                          ]),
                          const SizedBox(width: 4),
                          GestureDetector(
                            onTap: () => state.removeFromCart(c.id),
                            child: const Text('🗑️', style: TextStyle(fontSize: 16)),
                          ),
                        ]),
                      );
                    },
                  ),
          ),
          const SizedBox(height: 12),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
            decoration: BoxDecoration(color: AppColors.surface2, borderRadius: BorderRadius.circular(10)),
            child: Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
              const Text('Total diambil', style: TextStyle(fontSize: 13, fontWeight: FontWeight.w600, color: AppColors.text2)),
              Text('$total item', style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w800, color: AppColors.primary)),
            ]),
          ),
          const SizedBox(height: 12),
          PrimaryButton(
            label: _loading ? '⏳ Menyimpan...' : '✅ Konfirmasi Ambil Semua',
            onTap: _loading ? () {} : _confirm,
          ),
          const SizedBox(height: 8),
          PrimaryButton(label: 'Lanjut Pilih', onTap: () => Navigator.pop(context), color: AppColors.text2),
        ],
      ),
    );
  }
}

class _QtyBtn extends StatelessWidget {
  final String label;
  final VoidCallback onTap;

  const _QtyBtn({required this.label, required this.onTap});

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        width: 30, height: 30,
        decoration: BoxDecoration(color: AppColors.surface2, border: Border.all(color: AppColors.border, width: 1.5), borderRadius: BorderRadius.circular(8)),
        child: Center(child: Text(label, style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w700, color: AppColors.text2))),
      ),
    );
  }
}
