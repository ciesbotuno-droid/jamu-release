import 'package:flutter/foundation.dart';
import '../models/models.dart';
import '../services/firebase_service.dart';
import 'dart:async';

class AppState extends ChangeNotifier {
  // Auth
  String? role;
  String? user;
  String? userId; // karyawan doc ID (null jika owner)

  // Data cache
  List<ItemModel> items = [];
  List<ItemModel> itemsGudang = [];
  List<HistModel> hist = [];
  List<HistModel> histGudang = [];
  List<KaryawanModel> karys = [];
  List<KategoriModel> kats = [];
  List<TransaksiModel> transaksi = [];
  List<MemberModel> members = [];
  List<HutangModel> hutangList = [];
  List<PengeluaranModel> pengeluaranList = [];
  String ownerPin = '1234';
  bool gudangEnabled = true;

  // Custom units — default + user-added
  static const defaultUnits = ['Kotak', 'Pcs', 'Botol', 'Renteng'];
  List<String> _customUnits = [];
  List<String> get allUnits {
    final set = <String>{};
    set.addAll(defaultUnits);
    set.addAll(_customUnits);
    return set.toList();
  }

  // Cart (kasir)
  List<CartItem> cart = [];

  // Sync state
  bool isSyncing = false;
  bool isOnline = true;
  String? streamError;

  // Subscriptions
  StreamSubscription? _itemsSub;
  StreamSubscription? _gudangSub;
  StreamSubscription? _histSub;
  StreamSubscription? _histGudangSub;
  StreamSubscription? _karysSub;
  StreamSubscription? _katsSub;
  StreamSubscription? _cfgSub;
  StreamSubscription? _transaksiSub;
  StreamSubscription? _memberSub;
  StreamSubscription? _hutangSub;
  StreamSubscription? _pengeluaranSub;

  bool get isLoggedIn => role != null;

  // Bug 4 fix: warning dari gudang jika gudangEnabled, dari toko jika tidak
  List<ItemModel> get lowItems {
    if (gudangEnabled) return itemsGudang.where((i) => i.qty <= i.min).toList();
    return items.where((i) => i.qty <= i.min).toList();
  }

  void _onStreamError(Object e) {
    isOnline = false;
    streamError = e.toString();
    notifyListeners();
  }

  /// Lightweight — login screen only
  void startPreLoginListeners() {
    _karysSub?.cancel();
    _cfgSub?.cancel();
    _karysSub = FirebaseService.karyawanStream().listen(
      (data) { karys = data; notifyListeners(); },
      onError: _onStreamError,
    );
    _cfgSub = FirebaseService.configStream().listen(
      (data) {
        ownerPin = data['ownerPin'] ?? '1234';
        gudangEnabled = data['gudangEnabled'] ?? true;
        _customUnits = (data['customUnits'] as List<dynamic>?)?.map((e) => e.toString()).toList() ?? [];
        isOnline = true;
        streamError = null;
        notifyListeners();
      },
      onError: _onStreamError,
    );
  }

  /// Full listeners after login
  void startListeners() {
    stopListeners();
    _itemsSub = FirebaseService.itemsStream().listen(
      (data) { items = data; isOnline = true; streamError = null; notifyListeners(); },
      onError: _onStreamError,
    );
    _gudangSub = FirebaseService.itemsGudangStream().listen(
      (data) { itemsGudang = data; notifyListeners(); },
      onError: _onStreamError,
    );
    _histSub = FirebaseService.histStream().listen(
      (data) { hist = data; notifyListeners(); },
      onError: _onStreamError,
    );
    _histGudangSub = FirebaseService.histGudangStream().listen(
      (data) { histGudang = data; notifyListeners(); },
      onError: _onStreamError,
    );
    _karysSub = FirebaseService.karyawanStream().listen(
      (data) { karys = data; notifyListeners(); },
      onError: _onStreamError,
    );
    _katsSub = FirebaseService.kategoriStream().listen(
      (data) { kats = data; notifyListeners(); },
      onError: _onStreamError,
    );
    _cfgSub = FirebaseService.configStream().listen(
      (data) {
        ownerPin = data['ownerPin'] ?? '1234';
        gudangEnabled = data['gudangEnabled'] ?? true;
        _customUnits = (data['customUnits'] as List<dynamic>?)?.map((e) => e.toString()).toList() ?? [];
        isOnline = true;
        streamError = null;
        notifyListeners();
      },
      onError: _onStreamError,
    );
    _transaksiSub = FirebaseService.transaksiStream().listen(
      (data) { transaksi = data; notifyListeners(); },
      onError: _onStreamError,
    );
    _memberSub = FirebaseService.memberStream().listen(
      (data) { members = data; _recalcMembersTotalHutang(); notifyListeners(); },
      onError: _onStreamError,
    );
    _hutangSub = FirebaseService.hutangStream().listen(
      (data) { hutangList = data; _recalcMembersTotalHutang(); notifyListeners(); },
      onError: _onStreamError,
    );
    _pengeluaranSub = FirebaseService.pengeluaranStream().listen(
      (data) { pengeluaranList = data; notifyListeners(); },
      onError: _onStreamError,
    );
  }

  void _recalcMembersTotalHutang() {
    for (var m in members) {
      m.totalHutang = hutangList.where((h) => h.memberId == m.id && !h.lunas).fold(0, (s, h) => s + h.sisaHutang);
    }
  }

  void stopListeners() {
    _itemsSub?.cancel();
    _gudangSub?.cancel();
    _histSub?.cancel();
    _histGudangSub?.cancel();
    _karysSub?.cancel();
    _katsSub?.cancel();
    _cfgSub?.cancel();
    _transaksiSub?.cancel();
    _memberSub?.cancel();
    _hutangSub?.cancel();
    _pengeluaranSub?.cancel();
    _itemsSub = _gudangSub = _histSub = _histGudangSub =
        _karysSub = _katsSub = _cfgSub = _transaksiSub =
        _memberSub = _hutangSub = _pengeluaranSub = null;
  }

  void login(String r, String name, {String? karyawanId}) {
    role = r;
    user = name;
    userId = karyawanId;
    cart = [];
    notifyListeners();
  }

  void logout() {
    role = null;
    user = null;
    userId = null;
    cart = [];
    notifyListeners();
  }

  // Permissions untuk karyawan yang sedang login
  List<String> get currentPermissions {
    if (role == 'owner') return KaryawanModel.allPermissions;
    if (userId == null) return KaryawanModel.allPermissions;
    try {
      return karys.firstWhere((k) => k.id == userId!).permissions;
    } catch (_) {
      return KaryawanModel.allPermissions;
    }
  }

  bool hasPermission(String perm) =>
      role == 'owner' || currentPermissions.contains(perm);

  // ── Cart ───────────────────────────────────────────────────────────────────

  /// Toggle item ke cart.
  /// - [isEceran] = true → input qty dalam satuan terkecil (Pcs)
  /// - [isEceran] = false → input qty dalam satuan besar (Kotak), auto-konversi.
  void toggleCart(ItemModel item, {bool isEceran = true}) {
    if (item.qty <= 0) return;
    final idx = cart.indexWhere((c) => c.id == item.id);
    if (idx > -1) {
      cart.removeAt(idx);
    } else {
      final useBig = !isEceran && item.hasBigUnit;
      cart.add(CartItem(
        id: item.id,
        nama: item.nama,
        emoji: item.emoji,
        unit: useBig ? item.unitBesar : item.unit,
        qty: 1,
        // maxQty SELALU dalam satuan terkecil — qtyInPcs akan dibandingkan dengan ini
        maxQty: item.qty,
        harga: useBig ? item.hargaBesar : item.harga,
        isEceran: !useBig,
        isiPerBesar: item.isiPerBesar,
      ));
    }
    notifyListeners();
  }

  bool isInCart(String id) => cart.any((c) => c.id == id);

  CartItem? getCartItem(String id) {
    try { return cart.firstWhere((c) => c.id == id); } catch (_) { return null; }
  }

  void updateCartQty(String id, int qty) {
    final idx = cart.indexWhere((c) => c.id == id);
    if (idx > -1) {
      final max = cart[idx].maxQty;
      cart[idx].qty = qty.clamp(1, max);
      notifyListeners();
    }
  }

  void removeFromCart(String id) {
    cart.removeWhere((c) => c.id == id);
    notifyListeners();
  }

  void clearCart() {
    cart = [];
    notifyListeners();
  }

  int get cartTotal => cart.fold(0, (sum, c) => sum + c.subtotal);

  // ── Helpers ────────────────────────────────────────────────────────────────

  void setSyncing(bool v) {
    isSyncing = v;
    notifyListeners();
  }

  String getKatName(String id) {
    try { return kats.firstWhere((k) => k.id == id).nama; } catch (_) { return ''; }
  }

  MemberModel? getMember(String id) {
    try { return members.firstWhere((m) => m.id == id); } catch (_) { return null; }
  }

  void addMemberOptimistic(MemberModel m) {
    if (members.any((e) => e.id == m.id)) return;
    members = [...members, m]..sort((a, b) => a.nama.compareTo(b.nama));
    notifyListeners();
  }

  // Total hutang aktif seluruh member
  int get totalHutangAktif =>
      hutangList.where((h) => !h.lunas).fold(0, (s, h) => s + h.sisaHutang);

  // Transaksi hari ini
  List<TransaksiModel> get transaksiHariIni {
    final now = DateTime.now();
    final todayStart = DateTime(now.year, now.month, now.day).millisecondsSinceEpoch;
    final tomorrowStart = todayStart + 86400000;
    return transaksi.where((t) => t.ts >= todayStart && t.ts < tomorrowStart).toList();
  }

  int get pendapatanHariIni {
    final done = transaksiHariIni.where((t) => t.isDone && !t.isRetur);
    final retur = transaksiHariIni.where((t) => t.isDone && t.isRetur);
    return done.fold(0, (s, t) => s + t.dibayar) - retur.fold(0, (s, t) => s + t.total);
  }

  // Pengeluaran hari ini
  List<PengeluaranModel> get pengeluaranHariIni {
    final now = DateTime.now();
    final todayStart = DateTime(now.year, now.month, now.day).millisecondsSinceEpoch;
    final tomorrowStart = todayStart + 86400000;
    return pengeluaranList.where((p) => p.ts >= todayStart && p.ts < tomorrowStart).toList();
  }

  int get totalPengeluaranHariIni =>
      pengeluaranHariIni.fold(0, (s, p) => s + p.jumlah);

  @override
  void dispose() {
    stopListeners();
    super.dispose();
  }
}
