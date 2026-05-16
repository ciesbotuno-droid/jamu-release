/// ── ItemModel ────────────────────────────────────────────────────────────────
/// **Unit System (v2):**
/// - `qty` SELALU disimpan dalam **satuan terkecil** (mis. Pcs)
/// - `isiPerBesar` = jumlah satuan kecil per 1 satuan besar (mis. 1 Kotak = 10 Pcs → 10)
///   - Jika `isiPerBesar <= 1`, item tidak punya satuan besar (single-unit item)
/// - `unitBesar` = label satuan besar (Kotak/Dus/Botol) — kosong jika single-unit
/// - `unit` = label satuan kecil (Pcs/Sachet) — fallback ke field lama untuk backward compat
///
/// **Pricing (4-tier):**
/// - `hargaBesar`        : harga 1 satuan besar untuk pembeli normal
/// - `hargaBesarMember`  : harga 1 satuan besar untuk member
/// - `hargaEceran`       : harga 1 satuan kecil (per Pcs) untuk pembeli normal
/// - `hargaEceranMember` : harga 1 satuan kecil untuk member
/// - `harga` (legacy)    : DIPERTAHANKAN untuk backward compat. Default = `hargaBesar`.
class ItemModel {
  final String id;
  final String nama;
  int qty;                    // SELALU dalam satuan kecil
  final String unit;          // satuan kecil (legacy: 'pcs', etc.)
  final int min;
  final String emoji;
  final String katId;
  final int harga;            // legacy — disinkron dengan hargaBesar

  // ── Unit System v2 ──
  final int isiPerBesar;      // 1 = single-unit (no big unit)
  final String unitBesar;     // 'Kotak', 'Dus', '' untuk single-unit

  // ── 4-tier pricing ──
  final int hargaBesar;
  final int hargaBesarMember;
  final int hargaEceran;
  final int hargaEceranMember;

  // ── Tracking ──
  /// True jika item ini muncul di toko karena di-pindah dari gudang.
  /// Auto-set saat warehouse-to-store transfer membuat item baru di toko.
  final bool dariGudang;

  ItemModel({
    required this.id,
    required this.nama,
    required this.qty,
    required this.unit,
    required this.min,
    required this.emoji,
    required this.katId,
    this.harga = 0,
    this.isiPerBesar = 1,
    this.unitBesar = '',
    int? hargaBesar,
    int? hargaBesarMember,
    int? hargaEceran,
    int? hargaEceranMember,
    this.dariGudang = false,
  })  : hargaBesar = hargaBesar ?? harga,
        hargaBesarMember = hargaBesarMember ?? hargaBesar ?? harga,
        hargaEceran = hargaEceran ?? 0,
        hargaEceranMember = hargaEceranMember ?? hargaEceran ?? 0;

  static int _toInt(dynamic v) =>
      v == null ? 0 : (v is int ? v : (v as num).toInt());

  factory ItemModel.fromMap(Map<String, dynamic> map, String id) {
    final hargaLegacy = _toInt(map['harga']);
    final hargaBesar = map.containsKey('hargaBesar')
        ? _toInt(map['hargaBesar'])
        : hargaLegacy;
    final hargaEceran = _toInt(map['hargaEceran']);
    return ItemModel(
      id: id,
      nama: map['nama'] ?? '',
      qty: _toInt(map['qty']),
      unit: map['unit'] ?? 'pcs',
      min: map['min'] == null ? 5 : _toInt(map['min']),
      emoji: map['emoji'] ?? '🌿',
      katId: map['katId'] ?? '',
      harga: hargaLegacy != 0 ? hargaLegacy : hargaBesar,
      isiPerBesar: map.containsKey('isiPerBesar')
          ? _toInt(map['isiPerBesar']).clamp(1, 999999)
          : 1,
      unitBesar: map['unitBesar'] ?? '',
      hargaBesar: hargaBesar,
      hargaBesarMember: map.containsKey('hargaBesarMember')
          ? _toInt(map['hargaBesarMember'])
          : hargaBesar,
      hargaEceran: hargaEceran,
      hargaEceranMember: map.containsKey('hargaEceranMember')
          ? _toInt(map['hargaEceranMember'])
          : hargaEceran,
      dariGudang: map['dariGudang'] as bool? ?? false,
    );
  }

  Map<String, dynamic> toMap() => {
        'id': id,
        'nama': nama,
        'qty': qty,
        'unit': unit,
        'min': min,
        'emoji': emoji,
        'katId': katId,
        'harga': harga, // legacy
        'isiPerBesar': isiPerBesar,
        'unitBesar': unitBesar,
        'hargaBesar': hargaBesar,
        'hargaBesarMember': hargaBesarMember,
        'hargaEceran': hargaEceran,
        'hargaEceranMember': hargaEceranMember,
        'dariGudang': dariGudang,
      };

  String get statusClass {
    if (qty <= 0) return 'empty';
    if (qty <= min) return 'low';
    return 'ok';
  }

  // ── Helpers ─────────────────────────────────────────────────────────────────
  bool get hasBigUnit => isiPerBesar > 1 && unitBesar.isNotEmpty;

  /// Format qty → "5 Kotak, 2 Pcs" / "12 Pcs" / "3 Kotak"
  String get qtyDisplay => formatQtyMix(qty, isiPerBesar, unitBesar, unit);

  /// Pilih harga otomatis berdasarkan flag isMember & isEceran.
  /// Untuk item single-unit (no big unit) → selalu pakai hargaBesar (harga utama).
  int hargaUntuk({required bool isMember, required bool isEceran}) {
    // Single-unit: hargaEceran biasanya 0 (tidak relevan), pakai hargaBesar saja.
    if (!hasBigUnit) {
      return isMember && hargaBesarMember > 0 ? hargaBesarMember : hargaBesar;
    }
    if (isEceran) {
      // Multi-unit + eceran: pakai hargaEceran, fallback ke hargaBesar/isiPerBesar jika 0
      final eceran = isMember
          ? (hargaEceranMember > 0 ? hargaEceranMember : hargaEceran)
          : hargaEceran;
      if (eceran > 0) return eceran;
      // Fallback: hitung per pcs dari hargaBesar (jangan biarkan Rp 0)
      final besar = isMember && hargaBesarMember > 0 ? hargaBesarMember : hargaBesar;
      return isiPerBesar > 0 ? (besar ~/ isiPerBesar) : besar;
    }
    return isMember && hargaBesarMember > 0 ? hargaBesarMember : hargaBesar;
  }
}

/// Helper top-level untuk format qty mix.
String formatQtyMix(int qty, int isiPerBesar, String unitBesar, String unitKecil) {
  if (isiPerBesar <= 1 || unitBesar.isEmpty) {
    return '$qty $unitKecil';
  }
  final besar = qty ~/ isiPerBesar;
  final kecil = qty % isiPerBesar;
  if (besar == 0) return '$kecil $unitKecil';
  if (kecil == 0) return '$besar $unitBesar';
  return '$besar $unitBesar, $kecil $unitKecil';
}

class HistModel {
  final String id;
  final String txId;
  final String itemId;
  final String namaItem;
  final String emoji;
  final String unit;
  final int qty;
  final String namaUser;
  final int ts;
  bool cancelled;
  String cancelReason;

  HistModel({
    required this.id,
    String? txId,
    String? itemId,
    required this.namaItem,
    required this.emoji,
    required this.unit,
    required this.qty,
    required this.namaUser,
    required this.ts,
    this.cancelled = false,
    this.cancelReason = '',
  })  : txId = txId ?? id,
        itemId = itemId ?? '';

  factory HistModel.fromMap(Map<String, dynamic> map, String id) {
    return HistModel(
      id: id,
      txId: map['txId'] as String? ?? id,
      itemId: map['itemId'] as String? ?? '',
      namaItem: map['namaItem'] ?? '',
      emoji: map['emoji'] ?? '🌿',
      unit: map['unit'] ?? 'pcs',
      qty: (map['qty'] ?? 0) is int ? map['qty'] ?? 0 : (map['qty'] ?? 0).toInt(),
      namaUser: map['namaUser'] ?? '',
      ts: (map['ts'] ?? 0) is int ? map['ts'] ?? 0 : (map['ts'] ?? 0).toInt(),
      cancelled: map['cancelled'] as bool? ?? false,
      cancelReason: map['cancelReason'] as String? ?? '',
    );
  }

  Map<String, dynamic> toMap() => {
        'id': id,
        'txId': txId,
        'itemId': itemId,
        'namaItem': namaItem,
        'emoji': emoji,
        'unit': unit,
        'qty': qty,
        'namaUser': namaUser,
        'ts': ts,
        'cancelled': cancelled,
        'cancelReason': cancelReason,
      };

  DateTime get dateTime => DateTime.fromMillisecondsSinceEpoch(ts);
}

// ── Kasir / POS ──────────────────────────────────────────────────────────────

class TransaksiItemModel {
  final String itemId;
  final String nama;
  final String emoji;
  final String unit;
  final int qty;
  final int harga;
  int get subtotal => qty * harga;

  TransaksiItemModel({
    required this.itemId,
    required this.nama,
    required this.emoji,
    required this.unit,
    required this.qty,
    required this.harga,
  });

  factory TransaksiItemModel.fromMap(Map<String, dynamic> m) => TransaksiItemModel(
        itemId: m['itemId'] ?? '',
        nama: m['nama'] ?? '',
        emoji: m['emoji'] ?? '🌿',
        unit: m['unit'] ?? 'pcs',
        qty: (m['qty'] ?? 0) is int ? m['qty'] : (m['qty'] ?? 0).toInt(),
        harga: (m['harga'] ?? 0) is int ? m['harga'] : (m['harga'] ?? 0).toInt(),
      );

  Map<String, dynamic> toMap() => {
        'itemId': itemId,
        'nama': nama,
        'emoji': emoji,
        'unit': unit,
        'qty': qty,
        'harga': harga,
        'subtotal': subtotal,
      };
}

class TransaksiModel {
  final String id;
  final String namaUser;
  final int ts;
  final List<TransaksiItemModel> items;
  final int total;
  final int dibayar;
  final String metodeBayar; // 'tunai' | 'transfer' | 'hutang' | 'pending'
  final String memberId;
  final String namaMember;
  final int? sisaHutangMember;
  final int diskon;
  final String status;       // 'done' | 'pending' | 'cancelled'
  final String cancelReason;
  final String hutangBaruId; // hutang ID yang dibuat saat checkout (untuk reversal)
  final bool isRetur;
  final String returFromTxId; // ID transaksi asli yang diretur

  TransaksiModel({
    required this.id,
    required this.namaUser,
    required this.ts,
    required this.items,
    required this.total,
    required this.dibayar,
    required this.metodeBayar,
    this.memberId = '',
    this.namaMember = '',
    this.sisaHutangMember,
    this.diskon = 0,
    this.status = 'done',
    this.cancelReason = '',
    this.hutangBaruId = '',
    this.isRetur = false,
    this.returFromTxId = '',
  });

  factory TransaksiModel.fromMap(Map<String, dynamic> map, String id) {
    final rawItems = (map['items'] as List<dynamic>? ?? []);
    return TransaksiModel(
      id: id,
      namaUser: map['namaUser'] ?? '',
      ts: (map['ts'] ?? 0) is int ? map['ts'] ?? 0 : (map['ts'] ?? 0).toInt(),
      items: rawItems.map((e) => TransaksiItemModel.fromMap(Map<String, dynamic>.from(e))).toList(),
      total: (map['total'] ?? 0) is int ? map['total'] ?? 0 : (map['total'] ?? 0).toInt(),
      dibayar: (map['dibayar'] ?? map['total'] ?? 0) is int ? map['dibayar'] ?? map['total'] ?? 0 : (map['dibayar'] ?? map['total'] ?? 0).toInt(),
      metodeBayar: map['metodeBayar'] ?? 'tunai',
      memberId: map['memberId'] ?? '',
      namaMember: map['namaMember'] ?? '',
      sisaHutangMember: (map['sisaHutangMember'] as num?)?.toInt(),
      diskon: (map['diskon'] as num?)?.toInt() ?? 0,
      status: map['status'] as String? ?? 'done',
      cancelReason: map['cancelReason'] as String? ?? '',
      hutangBaruId: map['hutangBaruId'] as String? ?? '',
      isRetur: map['isRetur'] as bool? ?? false,
      returFromTxId: map['returFromTxId'] as String? ?? '',
    );
  }

  Map<String, dynamic> toMap() => {
        'id': id,
        'namaUser': namaUser,
        'ts': ts,
        'items': items.map((e) => e.toMap()).toList(),
        'total': total,
        'dibayar': dibayar,
        'metodeBayar': metodeBayar,
        'memberId': memberId,
        'namaMember': namaMember,
        if (sisaHutangMember != null) 'sisaHutangMember': sisaHutangMember,
        if (diskon > 0) 'diskon': diskon,
        'status': status,
        if (cancelReason.isNotEmpty) 'cancelReason': cancelReason,
        if (hutangBaruId.isNotEmpty) 'hutangBaruId': hutangBaruId,
        if (isRetur) 'isRetur': true,
        if (returFromTxId.isNotEmpty) 'returFromTxId': returFromTxId,
      };

  DateTime get dateTime => DateTime.fromMillisecondsSinceEpoch(ts);

  // ── Status Transaksi ───────────────────────────────────────────────────────
  bool get isPending => status == 'pending';
  bool get isCancelled => status == 'cancelled';
  bool get isDone => status == 'done';

  // ── Status Pembayaran ──────────────────────────────────────────────────────
  // Zero-Error Data Rule: TIDAK pernah dianggap Lunas jika dibayar < total
  String get statusBayar => dibayar >= total ? 'Lunas' : 'Bayar Sebagian';
  bool get isBayarSebagian => dibayar < total;
  int get sisaTagihan => (total - dibayar).clamp(0, total);
}

// ── Member & Hutang ───────────────────────────────────────────────────────────

class MemberModel {
  final String id;
  final String nama;
  final String noHp;
  int totalHutang;

  MemberModel({
    required this.id,
    required this.nama,
    required this.noHp,
    this.totalHutang = 0,
  });

  factory MemberModel.fromMap(Map<String, dynamic> map, String id) => MemberModel(
        id: id,
        nama: map['nama'] ?? '',
        noHp: map['noHp'] ?? '',
        totalHutang: (map['totalHutang'] ?? 0) is int
            ? map['totalHutang'] ?? 0
            : (map['totalHutang'] ?? 0).toInt(),
      );

  Map<String, dynamic> toMap() => {
        'id': id,
        'nama': nama,
        'noHp': noHp,
        'totalHutang': totalHutang,
      };
}

class HutangModel {
  final String id;
  final String memberId;
  final String namaMember;
  final String keterangan;
  final int jumlah;
  final int ts;
  bool lunas;
  int lunasBayar; // jumlah yang sudah dibayar

  HutangModel({
    required this.id,
    required this.memberId,
    required this.namaMember,
    required this.keterangan,
    required this.jumlah,
    required this.ts,
    this.lunas = false,
    this.lunasBayar = 0,
  });

  factory HutangModel.fromMap(Map<String, dynamic> map, String id) => HutangModel(
        id: id,
        memberId: map['memberId'] ?? '',
        namaMember: map['namaMember'] ?? '',
        keterangan: map['keterangan'] ?? '',
        jumlah: (map['jumlah'] ?? 0) is int ? map['jumlah'] ?? 0 : (map['jumlah'] ?? 0).toInt(),
        ts: (map['ts'] ?? 0) is int ? map['ts'] ?? 0 : (map['ts'] ?? 0).toInt(),
        lunas: map['lunas'] as bool? ?? false,
        lunasBayar: (map['lunasBayar'] ?? 0) is int
            ? map['lunasBayar'] ?? 0
            : (map['lunasBayar'] ?? 0).toInt(),
      );

  Map<String, dynamic> toMap() => {
        'id': id,
        'memberId': memberId,
        'namaMember': namaMember,
        'keterangan': keterangan,
        'jumlah': jumlah,
        'ts': ts,
        'lunas': lunas,
        'lunasBayar': lunasBayar,
      };

  int get sisaHutang => jumlah - lunasBayar;
  DateTime get dateTime => DateTime.fromMillisecondsSinceEpoch(ts);
}

// ── Legacy ────────────────────────────────────────────────────────────────────

class KaryawanModel {
  final String id;
  final String nama;
  final String pin;
  final List<String> permissions; // ['kasir', 'stok', 'gudang']

  static const allPermissions = ['kasir', 'stok', 'gudang'];

  KaryawanModel({
    required this.id,
    required this.nama,
    required this.pin,
    List<String>? permissions,
  }) : permissions = permissions ?? List.from(allPermissions);

  bool hasPermission(String perm) => permissions.contains(perm);

  factory KaryawanModel.fromMap(Map<String, dynamic> map, String id) => KaryawanModel(
        id: id,
        nama: map['nama'] ?? '',
        pin: map['pin'] ?? '',
        permissions: (map['permissions'] as List<dynamic>?)
                ?.map((e) => e.toString())
                .toList() ??
            List.from(allPermissions),
      );

  Map<String, dynamic> toMap() => {
        'id': id,
        'nama': nama,
        'pin': pin,
        'permissions': permissions,
      };
}

class KategoriModel {
  final String id;
  final String nama;
  final String emoji;

  KategoriModel({required this.id, required this.nama, required this.emoji});

  factory KategoriModel.fromMap(Map<String, dynamic> map, String id) => KategoriModel(
        id: id,
        nama: map['nama'] ?? '',
        emoji: map['emoji'] ?? '📦',
      );

  Map<String, dynamic> toMap() => {'id': id, 'nama': nama, 'emoji': emoji};
}

class CartItem {
  final String id;
  final String nama;
  final String emoji;
  final String unit;       // unit display (Kotak / Pcs sesuai pilihan)
  int qty;                 // qty dalam unit yang dipilih (kalau Kotak, ini jumlah Kotak)
  final int maxQty;        // max dalam satuan terkecil (qty stock toko)
  final int harga;         // harga per unit yang dipilih
  final bool isEceran;     // true = beli per Pcs, false = beli per Kotak
  final int isiPerBesar;   // konversi: 1 unit pilihan = berapa Pcs

  CartItem({
    required this.id,
    required this.nama,
    required this.emoji,
    required this.unit,
    required this.qty,
    required this.maxQty,
    this.harga = 0,
    this.isEceran = true,
    this.isiPerBesar = 1,
  });

  int get subtotal => qty * harga;

  /// Konversi qty cart → satuan terkecil (untuk decrement stok)
  int get qtyInPcs => isEceran ? qty : qty * isiPerBesar;
}

// ── Pengeluaran ─────────────────────────────────────────────────────────────

class PengeluaranModel {
  final String id;
  final String keterangan;
  final int jumlah;
  final String namaUser;
  final int ts;
  final String metode;

  PengeluaranModel({
    required this.id,
    required this.keterangan,
    required this.jumlah,
    required this.namaUser,
    required this.ts,
    this.metode = 'cash',
  });

  factory PengeluaranModel.fromMap(Map<String, dynamic> map, String id) =>
      PengeluaranModel(
        id: id,
        keterangan: map['keterangan'] ?? '',
        jumlah: (map['jumlah'] ?? 0) is int
            ? map['jumlah'] ?? 0
            : (map['jumlah'] ?? 0).toInt(),
        namaUser: map['namaUser'] ?? '',
        ts: (map['ts'] ?? 0) is int
            ? map['ts'] ?? 0
            : (map['ts'] ?? 0).toInt(),
        metode: map['metode'] ?? 'cash',
      );

  Map<String, dynamic> toMap() => {
        'id': id,
        'keterangan': keterangan,
        'jumlah': jumlah,
        'namaUser': namaUser,
        'ts': ts,
        'metode': metode,
      };

  DateTime get dateTime => DateTime.fromMillisecondsSinceEpoch(ts);
}
