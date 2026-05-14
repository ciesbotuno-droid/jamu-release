import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:uuid/uuid.dart';
import '../env/app_env.dart';
import '../services/app_state.dart';
import '../services/firebase_service.dart';
import '../models/models.dart';
import '../utils/theme.dart';
import '../widgets/shared_widgets.dart';
import 'bluetooth_screen.dart';

const _uuid3 = Uuid();

// Permission labels
const _permLabels = {
  'kasir': '🛒 Kasir (POS)',
  'stok': '📦 Kelola Stok Toko',
  'gudang': '🏭 Akses Gudang',
};

class PengaturanScreen extends StatelessWidget {
  const PengaturanScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final state = context.watch<AppState>();
    return SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(14, 14, 14, 90),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text('Pengaturan', style: TextStyle(fontSize: 20, fontWeight: FontWeight.w700)),
          const Text('Keamanan & kelola karyawan', style: TextStyle(fontSize: 12, color: AppColors.text3)),
          const SizedBox(height: 14),
          // Karyawan section
          Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: AppColors.surface,
              border: Border.all(color: AppColors.border, width: 1.5),
              borderRadius: BorderRadius.circular(14),
            ),
            child: Column(
              children: [
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    const Text('👥 Karyawan', style: TextStyle(fontSize: 15, fontWeight: FontWeight.w700)),
                    TextButton(
                      onPressed: () => _openKaryModal(context),
                      child: const Text('+ Tambah', style: TextStyle(fontSize: 12, fontWeight: FontWeight.w700, color: AppColors.primary)),
                    ),
                  ],
                ),
                if (state.karys.isEmpty)
                  const Text('Belum ada karyawan.', style: TextStyle(fontSize: 12, color: AppColors.text3))
                else
                  ...state.karys.map((k) => _KaryRow(
                        kary: k,
                        onEdit: () => _openKaryModal(context, kary: k),
                      )),
              ],
            ),
          ),
          const SizedBox(height: 14),
          // Ganti PIN
          Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: AppColors.surface,
              border: Border.all(color: AppColors.border, width: 1.5),
              borderRadius: BorderRadius.circular(14),
            ),
            child: const _GantiPinSection(),
          ),
          const SizedBox(height: 14),
          // Fitur Gudang toggle
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
            decoration: BoxDecoration(
              color: AppColors.surface,
              border: Border.all(color: AppColors.border, width: 1.5),
              borderRadius: BorderRadius.circular(14),
            ),
            child: Row(
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text('🏭 Fitur Gudang',
                          style: TextStyle(fontSize: 15, fontWeight: FontWeight.w700)),
                      const SizedBox(height: 2),
                      const Text('Aktifkan tab stok gudang terpisah di Daftar Stok',
                          style: TextStyle(fontSize: 12, color: AppColors.text3)),
                    ],
                  ),
                ),
                Switch(
                  value: state.gudangEnabled,
                  activeColor: AppColors.primary,
                  onChanged: (v) => FirebaseService.setGudangEnabled(v),
                ),
              ],
            ),
          ),
          const SizedBox(height: 14),
          // Printer Bluetooth
          GestureDetector(
            onTap: () => Navigator.push(context, MaterialPageRoute(builder: (_) => const BluetoothScreen())),
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
              decoration: BoxDecoration(
                color: AppColors.surface,
                border: Border.all(color: AppColors.border, width: 1.5),
                borderRadius: BorderRadius.circular(14),
              ),
              child: Row(children: [
                Expanded(
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: const [
                    Text('🖨️ Pengaturan Printer',
                        style: TextStyle(fontSize: 15, fontWeight: FontWeight.w700)),
                    SizedBox(height: 2),
                    Text('Hubungkan printer thermal Bluetooth untuk cetak struk',
                        style: TextStyle(fontSize: 12, color: AppColors.text3)),
                  ]),
                ),
                const Icon(Icons.chevron_right, color: AppColors.text3),
              ]),
            ),
          ),
          // ── DEV ONLY: Sync dari Production ──────────────────────────────
          if (AppEnv.isDev) ...[
            const SizedBox(height: 14),
            const _DevSyncCard(),
          ],
          const SizedBox(height: 14),
          // Reset data
          Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: const Color(0xFFfff0f0),
              border: Border.all(color: const Color(0xFFf5c6c6), width: 1.5),
              borderRadius: BorderRadius.circular(14),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text('🗑️ Reset Semua Data',
                    style: TextStyle(fontSize: 15, fontWeight: FontWeight.w700, color: AppColors.red)),
                const SizedBox(height: 6),
                const Text(
                    'Menghapus semua produk, laporan/histori, karyawan, dan kategori. Tindakan ini tidak bisa dibatalkan.',
                    style: TextStyle(fontSize: 12, color: AppColors.text2, height: 1.6)),
                const SizedBox(height: 14),
                PrimaryButton(
                    label: '🗑️ Reset Semua Data',
                    onTap: () => _openResetConfirm(context),
                    color: AppColors.red),
              ],
            ),
          ),
        ],
      ),
    );
  }

  void _openKaryModal(BuildContext context, {KaryawanModel? kary}) {
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: AppColors.surface,
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(20))),
      builder: (ctx) => _KaryModal(kary: kary),
    );
  }

  void _openResetConfirm(BuildContext context) {
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: AppColors.surface,
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(20))),
      builder: (ctx) => const _ResetModal(),
    );
  }
}

class _KaryRow extends StatelessWidget {
  final KaryawanModel kary;
  final VoidCallback onEdit;

  const _KaryRow({required this.kary, required this.onEdit});

  @override
  Widget build(BuildContext context) {
    return Container(
      margin: const EdgeInsets.only(top: 8),
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
      decoration: BoxDecoration(
        color: AppColors.surface,
        border: Border.all(color: AppColors.border, width: 1.5),
        borderRadius: BorderRadius.circular(10),
      ),
      child: Row(children: [
        CircleAvatar(
          radius: 19,
          backgroundColor: AppColors.primaryLight,
          child: Text(kary.nama[0].toUpperCase(), style: const TextStyle(color: Colors.white, fontSize: 16, fontWeight: FontWeight.w700)),
        ),
        const SizedBox(width: 12),
        Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(kary.nama, style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w600)),
          Text('PIN: ${'•' * kary.pin.length}', style: const TextStyle(fontSize: 12, color: AppColors.text3)),
        ])),
        IconButton(onPressed: onEdit, icon: const Icon(Icons.edit_outlined, color: AppColors.text2, size: 20), padding: EdgeInsets.zero, constraints: const BoxConstraints()),
      ]),
    );
  }
}

class _GantiPinSection extends StatefulWidget {
  const _GantiPinSection();

  @override
  State<_GantiPinSection> createState() => _GantiPinSectionState();
}

class _GantiPinSectionState extends State<_GantiPinSection> {
  final _lamaCtrl = TextEditingController();
  final _baruCtrl = TextEditingController();
  final _konfirmCtrl = TextEditingController();

  @override
  void dispose() { _lamaCtrl.dispose(); _baruCtrl.dispose(); _konfirmCtrl.dispose(); super.dispose(); }

  Future<void> _save() async {
    final state = context.read<AppState>();
    final lama = _lamaCtrl.text.trim();
    final baru = _baruCtrl.text.trim();
    final konfirm = _konfirmCtrl.text.trim();
    if (lama.isEmpty || baru.isEmpty || konfirm.isEmpty) { showAppToast(context, 'Semua field wajib diisi!'); return; }
    if (lama != state.ownerPin) { showAppToast(context, 'PIN lama salah!'); return; }
    if (baru.length < 4) { showAppToast(context, 'PIN baru minimal 4 digit!'); return; }
    if (baru != konfirm) { showAppToast(context, 'Konfirmasi PIN tidak cocok!'); return; }
    state.setSyncing(true);
    await FirebaseService.setOwnerPin(baru);
    state.setSyncing(false);
    _lamaCtrl.clear(); _baruCtrl.clear(); _konfirmCtrl.clear();
    if (mounted) showAppToast(context, '✅ PIN Owner berhasil diubah!');
  }

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Text('🔐 Ganti PIN Owner', style: TextStyle(fontSize: 15, fontWeight: FontWeight.w700)),
        const SizedBox(height: 16),
        AppTextField(label: 'PIN Lama', controller: _lamaCtrl, obscureText: true, keyboardType: TextInputType.number, hint: '••••', maxLength: 4),
        const SizedBox(height: 12),
        AppTextField(label: 'PIN Baru', controller: _baruCtrl, obscureText: true, keyboardType: TextInputType.number, hint: '••••', maxLength: 4),
        const SizedBox(height: 12),
        AppTextField(label: 'Konfirmasi PIN Baru', controller: _konfirmCtrl, obscureText: true, keyboardType: TextInputType.number, hint: '••••', maxLength: 4),
        const SizedBox(height: 16),
        PrimaryButton(label: '🔑 Simpan PIN Baru', onTap: _save),
      ],
    );
  }
}

class _KaryModal extends StatefulWidget {
  final KaryawanModel? kary;
  const _KaryModal({this.kary});

  @override
  State<_KaryModal> createState() => _KaryModalState();
}

class _KaryModalState extends State<_KaryModal> {
  final _namaCtrl = TextEditingController();
  final _pinCtrl = TextEditingController();
  List<String> _perms = List.from(KaryawanModel.allPermissions);
  bool _saving = false;

  @override
  void initState() {
    super.initState();
    if (widget.kary != null) {
      _namaCtrl.text = widget.kary!.nama;
      _pinCtrl.text = widget.kary!.pin;
      _perms = List.from(widget.kary!.permissions);
    }
  }

  @override
  void dispose() { _namaCtrl.dispose(); _pinCtrl.dispose(); super.dispose(); }

  void _togglePerm(String p) {
    setState(() {
      if (_perms.contains(p)) _perms.remove(p); else _perms.add(p);
    });
  }

  Future<void> _save() async {
    if (_saving) return;
    final nama = _namaCtrl.text.trim();
    final pin = _pinCtrl.text.trim();
    if (nama.isEmpty) { showAppToast(context, 'Nama wajib diisi!'); return; }
    if (pin.length < 4) { showAppToast(context, 'PIN minimal 4 digit!'); return; }
    if (_perms.isEmpty) { showAppToast(context, 'Minimal 1 akses harus dipilih!'); return; }
    setState(() => _saving = true);
    final id = widget.kary?.id ?? _uuid3.v4().replaceAll('-', '').substring(0, 12);
    Navigator.pop(context);
    showAppToast(context, widget.kary != null ? 'Karyawan diperbarui!' : 'Karyawan ditambahkan!');
    try {
      await FirebaseService.saveKaryawan(KaryawanModel(id: id, nama: nama, pin: pin, permissions: _perms));
    } catch (_) {}
  }

  Future<void> _hapus() async {
    if (widget.kary == null || _saving) return;
    final ok = await showDialog<bool>(context: context, builder: (_) => AlertDialog(
      title: const Text('Hapus Karyawan?'),
      actions: [
        TextButton(onPressed: () => Navigator.pop(context, false), child: const Text('Batal')),
        TextButton(onPressed: () => Navigator.pop(context, true), child: const Text('Hapus', style: TextStyle(color: AppColors.red))),
      ],
    ));
    if (ok != true || !mounted) return;
    setState(() => _saving = true);
    Navigator.pop(context);
    showAppToast(context, 'Karyawan dihapus.');
    try {
      await FirebaseService.deleteKaryawan(widget.kary!.id);
    } catch (_) {}
  }

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: EdgeInsets.fromLTRB(20, 20, 20, MediaQuery.of(context).viewInsets.bottom + 36),
      child: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const SheetHandle(),
            Text(widget.kary != null ? 'Edit Karyawan' : 'Tambah Karyawan',
                style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w700)),
            const SizedBox(height: 18),
            AppTextField(label: 'Nama Karyawan', controller: _namaCtrl, hint: 'cth. Budi'),
            const SizedBox(height: 12),
            AppTextField(label: 'PIN (4 digit)', controller: _pinCtrl,
                obscureText: true, keyboardType: TextInputType.number, hint: '1234', maxLength: 4),
            const SizedBox(height: 16),
            // Permissions
            const Text('Hak Akses', style: TextStyle(fontSize: 13, fontWeight: FontWeight.w700)),
            const SizedBox(height: 6),
            ..._permLabels.entries.map((e) => GestureDetector(
              onTap: () => _togglePerm(e.key),
              child: Container(
                margin: const EdgeInsets.only(bottom: 6),
                padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                decoration: BoxDecoration(
                  color: _perms.contains(e.key) ? const Color(0xFFe8f5e9) : AppColors.surface2,
                  border: Border.all(
                    color: _perms.contains(e.key) ? AppColors.primary : AppColors.border,
                    width: 1.5,
                  ),
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Row(children: [
                  Icon(
                    _perms.contains(e.key) ? Icons.check_circle : Icons.radio_button_unchecked,
                    size: 20,
                    color: _perms.contains(e.key) ? AppColors.primary : AppColors.text3,
                  ),
                  const SizedBox(width: 10),
                  Text(e.value, style: TextStyle(
                    fontSize: 13, fontWeight: FontWeight.w600,
                    color: _perms.contains(e.key) ? AppColors.primary : AppColors.text2,
                  )),
                ]),
              ),
            )),
            const SizedBox(height: 16),
            PrimaryButton(label: _saving ? 'Menyimpan...' : 'Simpan', onTap: _saving ? () {} : _save),
            if (widget.kary != null) ...[
              const SizedBox(height: 8),
              PrimaryButton(label: 'Hapus Karyawan', onTap: _hapus, color: AppColors.red),
            ],
            const SizedBox(height: 8),
            PrimaryButton(label: 'Batal', onTap: () => Navigator.pop(context), color: AppColors.text2),
          ],
        ),
      ),
    );
  }
}

// ── DEV ONLY ──────────────────────────────────────────────────────────────────

class _DevSyncCard extends StatefulWidget {
  const _DevSyncCard();

  @override
  State<_DevSyncCard> createState() => _DevSyncCardState();
}

class _DevSyncCardState extends State<_DevSyncCard> {
  bool _busy = false;
  String _progress = '';
  bool _done = false;

  Future<void> _sync() async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (_) => AlertDialog(
        title: const Text('Sync dari Production?'),
        content: const Text(
          'Semua data di Firebase DEV akan ditimpa dengan data dari Production.\n\nLanjutkan?',
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context, false), child: const Text('Batal')),
          TextButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Ya, Sync', style: TextStyle(color: Colors.orange)),
          ),
        ],
      ),
    );
    if (ok != true || !mounted) return;

    setState(() { _busy = true; _done = false; _progress = 'Memulai...'; });
    try {
      await FirebaseService.syncFromProduction(
        onProgress: (msg) {
          if (mounted) setState(() => _progress = msg);
        },
      );
      if (mounted) setState(() { _done = true; _progress = 'Selesai! Semua data sudah sama dengan Production.'; });
    } catch (e) {
      if (mounted) setState(() => _progress = '❌ Gagal: ${e.toString().split('\n').first}');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: const Color(0xFFfffbe6),
        border: Border.all(color: const Color(0xFFf0c040), width: 1.5),
        borderRadius: BorderRadius.circular(14),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text('🛠️ DEV: Sync dari Production',
              style: TextStyle(fontSize: 15, fontWeight: FontWeight.w700, color: Color(0xFF8a6000))),
          const SizedBox(height: 4),
          const Text('Salin semua data Production ke Firebase DEV.\nHanya muncul di mode DEV.',
              style: TextStyle(fontSize: 12, color: Color(0xFF8a6000), height: 1.5)),
          const SizedBox(height: 14),
          if (_busy) ...[
            const LinearProgressIndicator(color: Colors.orange),
            const SizedBox(height: 8),
            Text(_progress, style: const TextStyle(fontSize: 12, color: Color(0xFF8a6000))),
          ] else ...[
            if (_done)
              Padding(
                padding: const EdgeInsets.only(bottom: 10),
                child: Text(_progress,
                    style: const TextStyle(fontSize: 12, color: Colors.green, fontWeight: FontWeight.w600)),
              ),
            PrimaryButton(
              label: '🔄 Sync Sekarang',
              onTap: _sync,
              color: const Color(0xFFe6a800),
            ),
          ],
        ],
      ),
    );
  }
}

class _ResetModal extends StatefulWidget {
  const _ResetModal();

  @override
  State<_ResetModal> createState() => _ResetModalState();
}

class _ResetModalState extends State<_ResetModal> {
  final _pinCtrl = TextEditingController();
  bool _busy = false;
  String _progress = '';

  @override
  void dispose() { _pinCtrl.dispose(); super.dispose(); }

  Future<void> _eksekusi() async {
    if (_busy) return;
    final state = context.read<AppState>();
    if (_pinCtrl.text.trim() != state.ownerPin) {
      showAppToast(context, 'PIN Owner salah!');
      return;
    }
    setState(() { _busy = true; _progress = 'Menghapus data…'; });
    state.setSyncing(true);
    try {
      final result = await FirebaseService.resetAllData()
          .timeout(const Duration(seconds: 60));
      final total = result.values.where((v) => v >= 0).fold<int>(0, (a, b) => a + b);
      final failed = result.entries.where((e) => e.value < 0).map((e) => e.key).toList();
      if (mounted) {
        Navigator.pop(context);
        if (failed.isEmpty) {
          showAppToast(context, '✅ Reset selesai. $total dokumen dihapus dari ${result.length} koleksi.');
        } else {
          showAppToast(context, '⚠️ Reset selesai sebagian. Gagal: ${failed.join(", ")}');
        }
      }
    } catch (e) {
      if (mounted) {
        showAppToast(context, '❌ Reset gagal: ${e.toString().split('\n').first}');
      }
    } finally {
      state.setSyncing(false);
      if (mounted) setState(() { _busy = false; _progress = ''; });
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
          const Text('⚠️ Reset SEMUA Data?', style: TextStyle(fontSize: 18, fontWeight: FontWeight.w700, color: AppColors.red)),
          const SizedBox(height: 10),
          const Text(
            'TINDAKAN INI TIDAK BISA DIBATALKAN.\n\n'
            'Yang akan dihapus permanen:\n'
            '• Semua transaksi & laporan\n'
            '• Semua hutang\n'
            '• Riwayat ambil stok & mutasi gudang\n'
            '• Semua produk (toko & gudang)\n'
            '• Semua member\n'
            '• Semua karyawan\n'
            '• Semua kategori',
            style: TextStyle(fontSize: 12, color: AppColors.text2, height: 1.55),
          ),
          const SizedBox(height: 8),
          const Text('Pengaturan (PIN, gudang) akan tetap.', style: TextStyle(fontSize: 11, color: AppColors.text3, fontStyle: FontStyle.italic)),
          const SizedBox(height: 16),
          AppTextField(label: 'PIN Owner', controller: _pinCtrl, obscureText: true, keyboardType: TextInputType.number, hint: '••••', maxLength: 4),
          const SizedBox(height: 18),
          if (_busy) ...[
            const Center(child: CircularProgressIndicator(color: AppColors.red)),
            const SizedBox(height: 8),
            Center(child: Text(_progress, style: const TextStyle(fontSize: 12, color: AppColors.text3))),
          ] else ...[
            PrimaryButton(label: '🗑️ Ya, Reset Semua', onTap: _eksekusi, color: AppColors.red),
            const SizedBox(height: 8),
            PrimaryButton(label: 'Batal', onTap: () => Navigator.pop(context), color: AppColors.text2),
          ],
        ],
      ),
    );
  }
}
