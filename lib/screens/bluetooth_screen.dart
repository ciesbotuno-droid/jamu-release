import 'dart:async';
import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:print_bluetooth_thermal/print_bluetooth_thermal.dart';
import 'package:permission_handler/permission_handler.dart';
import 'package:intl/intl.dart';
import '../models/models.dart';
import '../utils/theme.dart';
import '../widgets/shared_widgets.dart';

final _rp = NumberFormat('#,###', 'id_ID');

// ── ESC/POS helpers ────────────────────────────────────────────────────────────

class _Esc {
  static const init = [0x1B, 0x40]; // Initialize
  static const centerAlign = [0x1B, 0x61, 0x01]; // Center
  static const leftAlign = [0x1B, 0x61, 0x00]; // Left
  static const boldOn = [0x1B, 0x45, 0x01]; // Bold on
  static const boldOff = [0x1B, 0x45, 0x00]; // Bold off
  static const feed = [0x0A]; // Line feed
  static const feedN = [0x1B, 0x64, 0x03]; // Feed 3 lines
  static const cut = [0x1D, 0x56, 0x41, 0x00]; // Full cut

  static List<int> text(String s) => latin1.encode('$s\n');
}

List<int> _buildReceipt(TransaksiModel tx, String tokoNama, {int? sisaHutangMember}) {
  final d = DateTime.fromMillisecondsSinceEpoch(tx.ts);
  final tgl = DateFormat('dd/MM/yyyy HH:mm', 'id_ID').format(d);
  final sep = '-' * 32;

  // Pisahkan item belanja dari item bayar hutang
  TransaksiItemModel? hutangItem;
  final belanjaItems = <TransaksiItemModel>[];
  for (final item in tx.items) {
    if (item.itemId == 'bayar_hutang') {
      hutangItem = item;
    } else {
      belanjaItems.add(item);
    }
  }
  final hutangDibayar = hutangItem?.harga ?? 0;
  final subtotalBelanja = belanjaItems.fold(0, (s, i) => s + i.subtotal);
  final kembalian = tx.dibayar > tx.total ? tx.dibayar - tx.total : 0;

  final buf = <int>[];
  buf.addAll(_Esc.init);
  buf.addAll(_Esc.boldOn);
  buf.addAll(_Esc.centerAlign);
  buf.addAll(_Esc.text(tokoNama));
  buf.addAll(_Esc.boldOff);
  buf.addAll(_Esc.text('Struk Pembelian'));
  buf.addAll(_Esc.leftAlign);
  buf.addAll(_Esc.text(sep));
  buf.addAll(_Esc.text('Tgl   : $tgl'));
  buf.addAll(_Esc.text('Kasir : ${tx.namaUser}'));
  if (tx.namaMember.isNotEmpty) {
    buf.addAll(_Esc.text('Member: ${tx.namaMember}'));
  }
  buf.addAll(_Esc.text(sep));

  // ── Daftar Belanja ────────────────────────────────────────────────────────
  for (final item in belanjaItems) {
    buf.addAll(_Esc.text(item.nama));
    final unitLabel = (item.unit.isNotEmpty && item.unit != '-') ? ' ${item.unit}' : '';
    buf.addAll(_Esc.text(
        '${item.qty}$unitLabel x Rp ${_rp.format(item.harga)} = Rp ${_rp.format(item.subtotal)}'));
  }
  buf.addAll(_Esc.text(sep));
  buf.addAll(_Esc.text('Subtotal Belanja : Rp ${_rp.format(subtotalBelanja)}'));
  if (tx.diskon > 0) {
    buf.addAll(_Esc.text('Diskon          : -Rp ${_rp.format(tx.diskon)}'));
    buf.addAll(_Esc.boldOn);
    buf.addAll(_Esc.text('Setelah Diskon  : Rp ${_rp.format(subtotalBelanja - tx.diskon)}'));
    buf.addAll(_Esc.boldOff);
  }

  // ── Bayar Hutang Lama (jika ada) ─────────────────────────────────────────
  if (hutangDibayar > 0) {
    buf.addAll(_Esc.text(sep));
    buf.addAll(_Esc.boldOn);
    buf.addAll(_Esc.text('BAYAR HUTANG LAMA'));
    buf.addAll(_Esc.boldOff);
    buf.addAll(_Esc.text('Dibayarkan: Rp ${_rp.format(hutangDibayar)}'));
  }

  // ── Ringkasan Pembayaran ──────────────────────────────────────────────────
  buf.addAll(_Esc.text(sep));
  buf.addAll(_Esc.boldOn);
  buf.addAll(_Esc.text('TOTAL     : Rp ${_rp.format(tx.total)}'));
  buf.addAll(_Esc.boldOff);

  if (tx.dibayar > 0) {
    buf.addAll(_Esc.text('Diterima  : Rp ${_rp.format(tx.dibayar)}'));
  }

  if (kembalian > 0) {
    buf.addAll(_Esc.boldOn);
    buf.addAll(_Esc.text('Kembalian : Rp ${_rp.format(kembalian)}'));
    buf.addAll(_Esc.boldOff);
  }

  // ── Hutang Baru ───────────────────────────────────────────────────────────
  if (tx.isBayarSebagian) {
    buf.addAll(_Esc.text(sep));
    buf.addAll(_Esc.boldOn);
    buf.addAll(_Esc.text('!! HUTANG BARU !!'));
    if (tx.namaMember.isNotEmpty) {
      buf.addAll(_Esc.text('Member    : ${tx.namaMember}'));
    }
    buf.addAll(_Esc.text('Jumlah    : Rp ${_rp.format(tx.sisaTagihan)}'));
    buf.addAll(_Esc.boldOff);
  }

  buf.addAll(_Esc.text(sep));
  buf.addAll(_Esc.text('Metode    : ${_metodeLabel(tx.metodeBayar)}'));
  buf.addAll(_Esc.text('Status    : ${tx.statusBayar}'));
  // ── Sisa Hutang Member (jika ada) ──────────────────────────────────────────
  if (sisaHutangMember != null && sisaHutangMember > 0) {
    buf.addAll(_Esc.text(sep));
    buf.addAll(_Esc.boldOn);
    buf.addAll(_Esc.text('SISA HUTANG MEMBER'));
    buf.addAll(_Esc.text('Total: Rp ${_rp.format(sisaHutangMember)}'));
    buf.addAll(_Esc.boldOff);
  }

  buf.addAll(_Esc.text(sep));
  buf.addAll(_Esc.centerAlign);
  buf.addAll(_Esc.text('Terima kasih!'));
  buf.addAll(_Esc.feedN);
  return buf;
}

String _metodeLabel(String m) {
  switch (m) {
    case 'tunai':
      return 'Tunai';
    case 'transfer':
      return 'Transfer';
    case 'hutang':
      return 'Hutang';
    default:
      return m;
  }
}

List<int> _buildBayarHutangReceipt({
  required String memberName,
  required String keterangan,
  required int jumlahHutang,
  required int dibayar,
  required int sisaHutang,
  String tokoNama = 'TOKO JAMU MORIS',
}) {
  final tgl = DateFormat('dd/MM/yyyy HH:mm', 'id_ID').format(DateTime.now());
  final sep = '-' * 32;
  final buf = <int>[];
  buf.addAll(_Esc.init);
  buf.addAll(_Esc.boldOn);
  buf.addAll(_Esc.centerAlign);
  buf.addAll(_Esc.text(tokoNama));
  buf.addAll(_Esc.boldOff);
  buf.addAll(_Esc.text('Bukti Bayar Hutang'));
  buf.addAll(_Esc.leftAlign);
  buf.addAll(_Esc.text(sep));
  buf.addAll(_Esc.text('Tgl   : $tgl'));
  buf.addAll(_Esc.text('Member: $memberName'));
  buf.addAll(_Esc.text(sep));
  buf.addAll(_Esc.text('Hutang: $keterangan'));
  buf.addAll(_Esc.text('Total : Rp ${_rp.format(jumlahHutang)}'));
  buf.addAll(_Esc.text(sep));
  buf.addAll(_Esc.boldOn);
  buf.addAll(_Esc.text('Dibayar: Rp ${_rp.format(dibayar)}'));
  buf.addAll(_Esc.boldOff);
  if (sisaHutang > 0) {
    buf.addAll(_Esc.text('Sisa   : Rp ${_rp.format(sisaHutang)}'));
  } else {
    buf.addAll(_Esc.boldOn);
    buf.addAll(_Esc.centerAlign);
    buf.addAll(_Esc.text('*** LUNAS ***'));
    buf.addAll(_Esc.boldOff);
    buf.addAll(_Esc.leftAlign);
  }
  buf.addAll(_Esc.text(sep));
  buf.addAll(_Esc.centerAlign);
  buf.addAll(_Esc.text('Terima kasih!'));
  buf.addAll(_Esc.feedN);
  return buf;
}

// ── Print Service ──────────────────────────────────────────────────────────────

class PrintService {
  /// Returns true jika berhasil cetak, false jika tidak ada printer terhubung
  static Future<bool> printStruk({
    required TransaksiModel tx,
    int? sisaHutangMember,
    String tokoNama = 'TOKO JAMU MORIS',
  }) async {
    try {
      final connected = await PrintBluetoothThermal.connectionStatus;
      if (!connected) return false;
      final bytes = _buildReceipt(tx, tokoNama, sisaHutangMember: sisaHutangMember);
      return await PrintBluetoothThermal.writeBytes(bytes);
    } catch (_) {
      return false;
    }
  }

  static Future<bool> get isConnected async {
    try {
      return await PrintBluetoothThermal.connectionStatus;
    } catch (_) {
      return false;
    }
  }

  static Future<bool> printBayarHutang({
    required String memberName,
    required String keterangan,
    required int jumlahHutang,
    required int dibayar,
    required int sisaHutang,
    String tokoNama = 'TOKO JAMU MORIS',
  }) async {
    try {
      final connected = await PrintBluetoothThermal.connectionStatus;
      if (!connected) return false;
      final bytes = _buildBayarHutangReceipt(
        memberName: memberName,
        keterangan: keterangan,
        jumlahHutang: jumlahHutang,
        dibayar: dibayar,
        sisaHutang: sisaHutang,
        tokoNama: tokoNama,
      );
      return await PrintBluetoothThermal.writeBytes(bytes);
    } catch (_) {
      return false;
    }
  }
}

// ── Bluetooth Screen ───────────────────────────────────────────────────────────

class BluetoothScreen extends StatefulWidget {
  const BluetoothScreen({super.key});

  @override
  State<BluetoothScreen> createState() => _BluetoothScreenState();
}

class _BluetoothScreenState extends State<BluetoothScreen> {
  List<BluetoothInfo> _devices = [];
  bool _loading = true;
  bool _connecting = false;
  bool _connected = false;
  String? _connectedMac;
  String? _connectedName;

  @override
  void initState() {
    super.initState();
    _init();
  }

  Future<void> _init() async {
    await _requestPermissions();
    await _checkStatus();
    await _loadDevices();
  }

  Future<void> _requestPermissions() async {
    await [
      Permission.bluetooth,
      Permission.bluetoothConnect,
      Permission.bluetoothScan,
      Permission.location,
    ].request();
  }

  Future<void> _checkStatus() async {
    try {
      final conn = await PrintBluetoothThermal.connectionStatus;
      if (mounted) setState(() => _connected = conn);
    } catch (_) {}
  }

  Future<void> _loadDevices() async {
    setState(() => _loading = true);
    try {
      final enabled = await PrintBluetoothThermal.bluetoothEnabled;
      if (!enabled) {
        if (mounted)
          showAppToast(context,
              'Bluetooth tidak aktif. Aktifkan Bluetooth terlebih dahulu.');
        if (mounted) setState(() => _loading = false);
        return;
      }
      final devices = await PrintBluetoothThermal.pairedBluetooths;
      if (mounted)
        setState(() {
          _devices = devices;
          _loading = false;
        });
    } catch (e) {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _connect(BluetoothInfo device) async {
    if (_connecting) return;
    setState(() => _connecting = true);
    try {
      final ok = await PrintBluetoothThermal.connect(
          macPrinterAddress: device.macAdress);
      if (mounted) {
        setState(() {
          _connected = ok;
          _connectedMac = ok ? device.macAdress : null;
          _connectedName = ok ? device.name : null;
        });
        showAppToast(
            context,
            ok
                ? '✅ Terhubung ke ${device.name}!'
                : 'Gagal terhubung ke ${device.name}');
      }
    } catch (e) {
      if (mounted)
        showAppToast(context, 'Error: ${e.toString().split('\n').first}');
    } finally {
      if (mounted) setState(() => _connecting = false);
    }
  }

  Future<void> _disconnect() async {
    try {
      await PrintBluetoothThermal.disconnect;
      if (mounted) {
        setState(() {
          _connected = false;
          _connectedMac = null;
          _connectedName = null;
        });
        showAppToast(context, 'Printer diputus.');
      }
    } catch (_) {}
  }

  Future<void> _testPrint() async {
    try {
      final bytes = <int>[];
      bytes.addAll(_Esc.init);
      bytes.addAll(_Esc.boldOn);
      bytes.addAll(_Esc.centerAlign);
      bytes.addAll(_Esc.text('TEST PRINT'));
      bytes.addAll(_Esc.boldOff);
      bytes.addAll(_Esc.text('TOKO JAMU MORIS'));
      bytes.addAll(_Esc.leftAlign);
      bytes.addAll(_Esc.text('-' * 32));
      bytes.addAll(_Esc.centerAlign);
      bytes.addAll(_Esc.text('Printer berfungsi!'));
      bytes.addAll(_Esc.feedN);

      final ok = await PrintBluetoothThermal.writeBytes(bytes);
      if (mounted)
        showAppToast(context,
            ok ? '✅ Test print berhasil!' : '❌ Gagal kirim data ke printer');
    } catch (e) {
      if (mounted)
        showAppToast(context, 'Error: ${e.toString().split('\n').first}');
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.bg,
      appBar: AppBar(
        backgroundColor: AppColors.primary,
        title: const Text('🖨️ Pengaturan Printer',
            style: TextStyle(
                color: Colors.white,
                fontSize: 17,
                fontWeight: FontWeight.w700)),
        iconTheme: const IconThemeData(color: Colors.white),
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(14, 14, 14, 40),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          // Status card
          Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: _connected ? const Color(0xFFe8f5e9) : AppColors.surface,
              border: Border.all(
                  color: _connected ? AppColors.primary : AppColors.border,
                  width: 1.5),
              borderRadius: BorderRadius.circular(14),
            ),
            child: Row(children: [
              Container(
                width: 44,
                height: 44,
                decoration: BoxDecoration(
                  color:
                      _connected ? AppColors.primaryLight : AppColors.surface2,
                  shape: BoxShape.circle,
                ),
                child: Center(
                    child: Icon(
                  _connected ? Icons.print : Icons.print_disabled_outlined,
                  color: _connected ? Colors.white : AppColors.text3,
                  size: 22,
                )),
              ),
              const SizedBox(width: 12),
              Expanded(
                  child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                    Text(
                      _connected ? 'Terhubung' : 'Tidak terhubung',
                      style: TextStyle(
                          fontSize: 15,
                          fontWeight: FontWeight.w700,
                          color:
                              _connected ? AppColors.primary : AppColors.text2),
                    ),
                    if (_connectedName != null)
                      Text(_connectedName!,
                          style: const TextStyle(
                              fontSize: 12, color: AppColors.text3)),
                    if (_connectedMac != null)
                      Text(_connectedMac!,
                          style: const TextStyle(
                              fontSize: 10, color: AppColors.text3)),
                  ])),
              if (_connected) ...[
                TextButton(
                  onPressed: _testPrint,
                  child: const Text('Test',
                      style: TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w700,
                          color: AppColors.primary)),
                ),
                IconButton(
                  onPressed: _disconnect,
                  icon: const Icon(Icons.link_off,
                      color: AppColors.red, size: 20),
                  tooltip: 'Putus koneksi',
                ),
              ],
            ]),
          ),
          const SizedBox(height: 16),

          // Paired devices list
          Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
            const Text('Perangkat Dipasangkan',
                style: TextStyle(fontSize: 15, fontWeight: FontWeight.w700)),
            TextButton.icon(
              onPressed: _loading ? null : _loadDevices,
              icon: _loading
                  ? const SizedBox(
                      width: 14,
                      height: 14,
                      child: CircularProgressIndicator(
                          strokeWidth: 2, color: AppColors.primary))
                  : const Icon(Icons.refresh,
                      size: 18, color: AppColors.primary),
              label: Text(_loading ? 'Memuat...' : 'Refresh',
                  style: const TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w700,
                      color: AppColors.primary)),
            ),
          ]),
          const SizedBox(height: 4),
          const Text('Hanya menampilkan perangkat yang sudah dipasangkan di HP',
              style: TextStyle(fontSize: 11, color: AppColors.text3)),
          const SizedBox(height: 10),

          if (_loading)
            const Center(
                child: Padding(
              padding: EdgeInsets.all(32),
              child: CircularProgressIndicator(color: AppColors.primary),
            ))
          else if (_devices.isEmpty)
            Container(
              padding: const EdgeInsets.all(24),
              decoration: BoxDecoration(
                color: AppColors.surface,
                border: Border.all(color: AppColors.border, width: 1.5),
                borderRadius: BorderRadius.circular(12),
              ),
              child: const Center(
                child: Column(children: [
                  Icon(Icons.bluetooth_disabled,
                      size: 40, color: AppColors.text3),
                  SizedBox(height: 8),
                  Text('Tidak ada perangkat dipasangkan',
                      style: TextStyle(
                          fontSize: 13,
                          color: AppColors.text3,
                          fontWeight: FontWeight.w600)),
                  SizedBox(height: 4),
                  Text(
                      'Pasangkan printer di Pengaturan Bluetooth HP\nterlebih dahulu, lalu tap Refresh',
                      textAlign: TextAlign.center,
                      style: TextStyle(
                          fontSize: 11, color: AppColors.text3, height: 1.6)),
                ]),
              ),
            )
          else
            ..._devices.map((device) {
              final isConn = _connectedMac == device.macAdress;
              return Container(
                margin: const EdgeInsets.only(bottom: 8),
                decoration: BoxDecoration(
                  color: isConn ? const Color(0xFFe8f5e9) : AppColors.surface,
                  border: Border.all(
                      color: isConn ? AppColors.primary : AppColors.border,
                      width: 1.5),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: ListTile(
                  leading: CircleAvatar(
                    backgroundColor:
                        isConn ? AppColors.primaryLight : AppColors.surface2,
                    child: Icon(Icons.print_outlined,
                        color: isConn ? Colors.white : AppColors.text2,
                        size: 20),
                  ),
                  title: Text(
                    device.name.isNotEmpty
                        ? device.name
                        : 'Perangkat Tidak Dikenal',
                    style: const TextStyle(
                        fontSize: 14, fontWeight: FontWeight.w600),
                  ),
                  subtitle: Text(device.macAdress,
                      style: const TextStyle(
                          fontSize: 11, color: AppColors.text3)),
                  trailing: isConn
                      ? Container(
                          padding: const EdgeInsets.symmetric(
                              horizontal: 10, vertical: 4),
                          decoration: BoxDecoration(
                            color: AppColors.primaryLight,
                            borderRadius: BorderRadius.circular(20),
                          ),
                          child: const Text('Terhubung',
                              style: TextStyle(
                                  fontSize: 10,
                                  fontWeight: FontWeight.w700,
                                  color: Colors.white)),
                        )
                      : _connecting
                          ? const SizedBox(
                              width: 20,
                              height: 20,
                              child: CircularProgressIndicator(
                                  strokeWidth: 2, color: AppColors.primary))
                          : TextButton(
                              onPressed: () => _connect(device),
                              child: const Text('Hubungkan',
                                  style: TextStyle(
                                      fontSize: 12,
                                      fontWeight: FontWeight.w700,
                                      color: AppColors.primary)),
                            ),
                ),
              );
            }),

          const SizedBox(height: 16),
          // Tips
          Container(
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              color: const Color(0xFFFFF8E1),
              border: Border.all(color: AppColors.orange, width: 1.5),
              borderRadius: BorderRadius.circular(12),
            ),
            child: const Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('💡 Tips Koneksi Printer',
                    style:
                        TextStyle(fontSize: 13, fontWeight: FontWeight.w700)),
                SizedBox(height: 8),
                Text(
                    '• Pastikan printer thermal Bluetooth dalam kondisi menyala',
                    style: TextStyle(
                        fontSize: 12, color: AppColors.text2, height: 1.6)),
                Text('• Buka Pengaturan HP → Bluetooth → scan & pair printer',
                    style: TextStyle(
                        fontSize: 12, color: AppColors.text2, height: 1.6)),
                Text('• Setelah dipasangkan, kembali ke sini & tap "Refresh"',
                    style: TextStyle(
                        fontSize: 12, color: AppColors.text2, height: 1.6)),
                Text('• Tap "Hubungkan" lalu gunakan "Test" untuk verifikasi',
                    style: TextStyle(
                        fontSize: 12, color: AppColors.text2, height: 1.6)),
              ],
            ),
          ),
        ]),
      ),
    );
  }
}
