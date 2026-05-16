import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_core/firebase_core.dart';
import '../models/models.dart';

class FirebaseService {
  static final FirebaseFirestore _db = FirebaseFirestore.instance;

  // ── Streams ────────────────────────────────────────────────────────────────

  static Stream<List<ItemModel>> itemsStream() =>
      _db.collection('items').snapshots().map(
          (snap) => snap.docs.map((d) => ItemModel.fromMap(d.data(), d.id)).toList());

  static Stream<List<ItemModel>> itemsGudangStream() =>
      _db.collection('items_gudang').snapshots().map(
          (snap) => snap.docs.map((d) => ItemModel.fromMap(d.data(), d.id)).toList());

  static Stream<List<HistModel>> histStream() =>
      _db.collection('hist').orderBy('ts', descending: true).snapshots().map(
          (snap) => snap.docs.map((d) => HistModel.fromMap(d.data(), d.id)).toList());

  static Stream<List<HistModel>> histGudangStream() =>
      _db.collection('hist_gudang').orderBy('ts', descending: true).snapshots().map(
          (snap) => snap.docs.map((d) => HistModel.fromMap(d.data(), d.id)).toList());

  static Stream<List<KaryawanModel>> karyawanStream() =>
      _db.collection('karyawan').snapshots().map(
          (snap) => snap.docs.map((d) => KaryawanModel.fromMap(d.data(), d.id)).toList());

  static Stream<List<KategoriModel>> kategoriStream() =>
      _db.collection('kategori').snapshots().map(
          (snap) => snap.docs.map((d) => KategoriModel.fromMap(d.data(), d.id)).toList());

  static Stream<Map<String, dynamic>> configStream() =>
      _db.collection('config').doc('main').snapshots().map(
          (snap) => snap.data() ?? {'ownerPin': '1234'});

  static Stream<List<TransaksiModel>> transaksiStream() =>
      _db.collection('transaksi').orderBy('ts', descending: true).snapshots().map(
          (snap) => snap.docs.map((d) => TransaksiModel.fromMap(d.data(), d.id)).toList());

  static Stream<List<MemberModel>> memberStream() =>
      _db.collection('members').orderBy('nama').snapshots().map(
          (snap) => snap.docs.map((d) => MemberModel.fromMap(d.data(), d.id)).toList());

  static Stream<List<HutangModel>> hutangStream() =>
      _db.collection('hutang').orderBy('ts', descending: true).snapshots().map(
          (snap) => snap.docs.map((d) => HutangModel.fromMap(d.data(), d.id)).toList());

  static Stream<List<PengeluaranModel>> pengeluaranStream() =>
      _db.collection('pengeluaran').orderBy('ts', descending: true).snapshots().map(
          (snap) => snap.docs.map((d) => PengeluaranModel.fromMap(d.data(), d.id)).toList());

  // ── Items CRUD ─────────────────────────────────────────────────────────────

  static Future<void> saveItem(ItemModel item) async {
    try {
      await _db.collection('items').doc(item.id).set(item.toMap());
    } catch (e) {
      print('Firebase Error: $e');
      rethrow;
    }
  }

  static Future<void> deleteItem(String id) async {
    try {
      await _db.collection('items').doc(id).delete();
    } catch (e) {
      print('Firebase Error: $e');
      rethrow;
    }
  }

  static Future<void> updateItemQty(String id, int qty) async {
    try {
      await _db.collection('items').doc(id).update({'qty': qty});
    } catch (e) {
      print('Firebase Error: $e');
      rethrow;
    }
  }

  // ── Gudang CRUD ────────────────────────────────────────────────────────────

  static Future<void> saveItemGudang(ItemModel item) =>
      _db.collection('items_gudang').doc(item.id).set(item.toMap());

  static Future<void> deleteItemGudang(String id) =>
      _db.collection('items_gudang').doc(id).delete();

  static Future<void> updateItemGudangQty(String id, int qty) =>
      _db.collection('items_gudang').doc(id).update({'qty': qty});

  // ── Hist ───────────────────────────────────────────────────────────────────

  static Future<void> addHist(HistModel h) =>
      _db.collection('hist').doc(h.id).set(h.toMap());

  static Future<void> addHistGudang(HistModel h) =>
      _db.collection('hist_gudang').doc(h.id).set(h.toMap());

  static Future<void> cancelGudangTx(String txId, String reason) async {
    final snap = await _db.collection('hist_gudang').where('txId', isEqualTo: txId).get();
    final batch = _db.batch();
    for (final doc in snap.docs) {
      batch.update(doc.reference, {'cancelled': true, 'cancelReason': reason});
    }
    await batch.commit();
  }

  // ── Kasir / Transaksi ──────────────────────────────────────────────────────

  static Future<void> saveTransaksi(TransaksiModel tx) async {
    try {
      await _db.collection('transaksi').doc(tx.id).set(tx.toMap());
    } catch (e) {
      print('Firebase Error: $e');
      rethrow;
    }
  }

  static Future<void> processCheckout({
    required TransaksiModel tx,
    required List<Map<String, dynamic>> tokoUpdates,
    HutangModel? hutangBaru,
    List<Map<String, dynamic>> hutangBayarList = const [],
  }) async {
    try {
      final batch = _db.batch();
      
      // Save Transaksi
      batch.set(_db.collection('transaksi').doc(tx.id), tx.toMap());
      
      // Update Toko Items
      for (final up in tokoUpdates) {
        batch.update(_db.collection('items').doc(up['id']), {'qty': up['qty']});
      }
      
      // Tambah Hutang Baru
      if (hutangBaru != null) {
        batch.set(_db.collection('hutang').doc(hutangBaru.id), hutangBaru.toMap());
      }
      
      // Bayar Hutang
      for (final h in hutangBayarList) {
        batch.update(_db.collection('hutang').doc(h['id']), {
          'lunasBayar': FieldValue.increment(h['bayar']),
          'lunas': h['lunas'],
        });
      }
      
      await batch.commit();
    } catch (e) {
      print('Firebase Error in processCheckout: $e');
      rethrow;
    }
  }

  /// Batalkan transaksi: restore stok + mark cancelled + optional hapus hutang
  static Future<void> cancelTransaksi({
    required String txId,
    required String reason,
    required List<Map<String, dynamic>> stockRestores, // [{id: itemId, qty: qtyToRestore}]
    String? hutangBaruId,
  }) async {
    try {
      final batch = _db.batch();
      batch.update(_db.collection('transaksi').doc(txId), {
        'status': 'cancelled',
        'cancelReason': reason,
      });
      for (final r in stockRestores) {
        batch.update(_db.collection('items').doc(r['id'] as String),
            {'qty': FieldValue.increment(r['qty'] as int)});
      }
      if (hutangBaruId != null && hutangBaruId.isNotEmpty) {
        batch.delete(_db.collection('hutang').doc(hutangBaruId));
      }
      await batch.commit();
    } catch (e) {
      print('Firebase Error in cancelTransaksi: $e');
      rethrow;
    }
  }

  /// Finalisasi pending transaction: restore stok lama, apply stok baru, mark done
  static Future<void> finalizePending({
    required TransaksiModel newTx,
    required List<Map<String, dynamic>> oldStockRestores, // qty to RESTORE (increment)
    required List<Map<String, dynamic>> newStockDecrements, // qty to DEDUCT (decrement)
    HutangModel? hutangBaru,
    List<Map<String, dynamic>> hutangBayarList = const [],
  }) async {
    try {
      final batch = _db.batch();
      batch.set(_db.collection('transaksi').doc(newTx.id), newTx.toMap());
      for (final r in oldStockRestores) {
        batch.update(_db.collection('items').doc(r['id'] as String),
            {'qty': FieldValue.increment(r['qty'] as int)});
      }
      for (final d in newStockDecrements) {
        batch.update(_db.collection('items').doc(d['id'] as String),
            {'qty': FieldValue.increment(-(d['qty'] as int))});
      }
      if (hutangBaru != null) {
        batch.set(_db.collection('hutang').doc(hutangBaru.id), hutangBaru.toMap());
      }
      for (final h in hutangBayarList) {
        batch.update(_db.collection('hutang').doc(h['id'] as String), {
          'lunasBayar': FieldValue.increment(h['bayar'] as int),
          'lunas': h['lunas'],
        });
      }
      await batch.commit();
    } catch (e) {
      print('Firebase Error in finalizePending: $e');
      rethrow;
    }
  }

  /// Proses retur barang: simpan transaksi retur + kembalikan stok
  static Future<void> processRetur({
    required TransaksiModel returTx,
    required List<Map<String, dynamic>> stockRestores, // [{id: itemId, qty: qtyInPcs}]
  }) async {
    try {
      final batch = _db.batch();
      batch.set(_db.collection('transaksi').doc(returTx.id), returTx.toMap());
      for (final r in stockRestores) {
        batch.update(_db.collection('items').doc(r['id'] as String),
            {'qty': FieldValue.increment(r['qty'] as int)});
      }
      await batch.commit();
    } catch (e) {
      print('Firebase Error in processRetur: $e');
      rethrow;
    }
  }

  // ── Member ─────────────────────────────────────────────────────────────────

  static Future<void> saveMember(MemberModel m) =>
      _db.collection('members').doc(m.id).set(m.toMap());

  static Future<void> deleteMember(String id) =>
      _db.collection('members').doc(id).delete();

  // Removed updateMemberHutang because total is dynamically computed

  // ── Hutang ─────────────────────────────────────────────────────────────────

  static Future<void> saveHutang(HutangModel h) async {
    try {
      await _db.collection('hutang').doc(h.id).set(h.toMap());
    } catch (e) {
      print('Firebase Error: $e');
      rethrow;
    }
  }

  static Future<void> bayarHutangBaru(String hutangId, int bayar, bool lunas) async {
    try {
      await _db.collection('hutang').doc(hutangId).update({
        'lunasBayar': FieldValue.increment(bayar),
        'lunas': lunas,
      });
    } catch (e) {
      print('Firebase Error: $e');
      rethrow;
    }
  }

  // ── Pengeluaran ────────────────────────────────────────────────────────────

  static Future<void> savePengeluaran(PengeluaranModel p) async {
    try {
      await _db.collection('pengeluaran').doc(p.id).set(p.toMap());
    } catch (e) {
      print('Firebase Error: $e');
      rethrow;
    }
  }

  // ── Karyawan ───────────────────────────────────────────────────────────────

  static Future<void> saveKaryawan(KaryawanModel k) =>
      _db.collection('karyawan').doc(k.id).set(k.toMap());

  static Future<void> deleteKaryawan(String id) =>
      _db.collection('karyawan').doc(id).delete();

  // ── Kategori ───────────────────────────────────────────────────────────────

  static Future<void> saveKategori(KategoriModel k) =>
      _db.collection('kategori').doc(k.id).set(k.toMap());

  static Future<void> deleteKategori(String id) =>
      _db.collection('kategori').doc(id).delete();

  static Future<void> clearKatItems(String katId, List<ItemModel> items) async {
    final batch = _db.batch();
    for (final item in items.where((i) => i.katId == katId)) {
      batch.update(_db.collection('items').doc(item.id), {'katId': ''});
    }
    await batch.commit();
  }

  // ── Config ─────────────────────────────────────────────────────────────────

  static Future<void> setGudangEnabled(bool enabled) =>
      _db.collection('config').doc('main').set({'gudangEnabled': enabled}, SetOptions(merge: true));

  static Future<void> setOwnerPin(String pin) =>
      _db.collection('config').doc('main').set({'ownerPin': pin}, SetOptions(merge: true));

  static Future<void> addCustomUnit(String unit) =>
      _db.collection('config').doc('main').set({
        'customUnits': FieldValue.arrayUnion([unit])
      }, SetOptions(merge: true));

  // ── Reset ──────────────────────────────────────────────────────────────────

  /// Hapus SEMUA dokumen di koleksi tertentu (server-side fetch + batch delete).
  /// Aman untuk koleksi besar — split per 400 doc untuk hindari batch limit (500).
  static Future<int> _wipeCollection(String name) async {
    int totalDeleted = 0;
    while (true) {
      final snap = await _db.collection(name).limit(400).get()
          .timeout(const Duration(seconds: 30));
      if (snap.docs.isEmpty) break;
      final batch = _db.batch();
      for (final doc in snap.docs) {
        batch.delete(doc.reference);
      }
      await batch.commit().timeout(const Duration(seconds: 30));
      totalDeleted += snap.docs.length;
      if (snap.docs.length < 400) break;
    }
    return totalDeleted;
  }

  /// FULL NUKE: hapus semua data transaksional + master data.
  /// Config ('config/main') TIDAK di-hapus — settings tetap ada (ownerPin, gudangEnabled).
  /// Returns map jumlah doc yang terhapus per koleksi.
  static Future<Map<String, int>> resetAllData() async {
    final result = <String, int>{};
    // Urutan: yang paling sering ditulis dulu
    const collections = [
      'transaksi',
      'hutang',
      'hist',
      'hist_gudang',
      'items',
      'items_gudang',
      'members',
      'karyawan',
      'kategori',
      'pengeluaran',
    ];
    for (final col in collections) {
      try {
        result[col] = await _wipeCollection(col);
      } catch (e) {
        result[col] = -1; // tandai error
        print('Reset error on $col: $e');
      }
    }
    return result;
  }

  /// Legacy signature — dipertahankan untuk panggilan lama.
  /// Sekarang delegasi ke [resetAllData] yang lebih lengkap.
  static Future<void> resetAll(List<ItemModel> items, List<HistModel> hist,
      List<KaryawanModel> karys, List<KategoriModel> kats) async {
    await resetAllData();
  }

  // ── Dev: Sync dari Production ──────────────────────────────────────────────

  /// Salin SEMUA data dari Firebase production ke Firebase dev (current app).
  /// Hanya boleh dipanggil dari mode DEV.
  static Future<void> syncFromProduction({
    void Function(String msg)? onProgress,
  }) async {
    const _prodOptions = FirebaseOptions(
      apiKey: 'AIzaSyDkYG0EF5IYQpKuYDtesBYInC9k2dB3w_Y',
      appId: '1:504765225582:android:7492c0f8f386f4e2e9e47f',
      messagingSenderId: '504765225582',
      projectId: 'jamu-moris',
      storageBucket: 'jamu-moris.firebasestorage.app',
    );

    // Buka koneksi kedua ke production (reuse kalau sudah ada)
    FirebaseApp prodApp;
    try {
      prodApp = await Firebase.initializeApp(
        name: 'prod_sync',
        options: _prodOptions,
      );
    } on FirebaseException catch (e) {
      if (e.code == 'duplicate-app') {
        prodApp = Firebase.app('prod_sync');
      } else {
        rethrow;
      }
    }
    final prodDb = FirebaseFirestore.instanceFor(app: prodApp);

    const regularCollections = [
      'items', 'items_gudang',
      'hist', 'hist_gudang',
      'karyawan', 'kategori',
      'transaksi', 'members',
      'hutang', 'pengeluaran',
    ];

    for (final col in regularCollections) {
      onProgress?.call('📥 $col...');
      await _wipeCollection(col);
      final snap = await prodDb.collection(col).get();
      if (snap.docs.isNotEmpty) {
        // tulis per-batch 400 dok
        for (var i = 0; i < snap.docs.length; i += 400) {
          final chunk = snap.docs.sublist(
              i, (i + 400) < snap.docs.length ? i + 400 : snap.docs.length);
          final batch = _db.batch();
          for (final doc in chunk) {
            batch.set(_db.collection(col).doc(doc.id), doc.data());
          }
          await batch.commit();
        }
      }
    }

    // config/main
    onProgress?.call('📥 config...');
    final cfgDoc = await prodDb.collection('config').doc('main').get();
    if (cfgDoc.exists) {
      await _db.collection('config').doc('main').set(cfgDoc.data()!);
    }
  }

  // ── Connection ─────────────────────────────────────────────────────────────

  /// Cek koneksi REAL ke server.
  /// PENTING: pakai `Source.server` agar tidak terkecoh oleh cache offline persistence.
  /// Tanpa `Source.server`, get() bakal balikin data cache → return true walau offline.
  static Future<bool> checkConnection() async {
    try {
      await _db
          .collection('config')
          .doc('main')
          .get(const GetOptions(source: Source.server))
          .timeout(const Duration(seconds: 6));
      return true;
    } catch (_) {
      return false;
    }
  }
}
