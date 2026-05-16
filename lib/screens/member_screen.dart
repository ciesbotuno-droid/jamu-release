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

const _uuidM = Uuid();
final _rupiahM = NumberFormat('#,###', 'id_ID');

String _txMetodeLabel(String m) {
  switch (m) {
    case 'tunai': return 'Tunai';
    case 'transfer': return 'Transfer';
    case 'hutang': return 'Hutang';
    default: return m;
  }
}

class MemberScreen extends StatefulWidget {
  const MemberScreen({super.key});
  @override
  State<MemberScreen> createState() => _MemberScreenState();
}

class _MemberScreenState extends State<MemberScreen> {
  String _search = '';
  bool _filterHutang = false;

  @override
  Widget build(BuildContext context) {
    final state = context.watch<AppState>();
    var members = state.members;
    if (_filterHutang) members = members.where((m) => m.totalHutang > 0).toList();
    if (_search.isNotEmpty)
      members = members.where((m) => m.nama.toLowerCase().contains(_search.toLowerCase())).toList();

    final totalHutangAll = state.members.fold(0, (s, m) => s + m.totalHutang);

    return Scaffold(
      backgroundColor: AppColors.bg,
      floatingActionButton: FloatingActionButton(
        onPressed: () => _openMemberModal(context),
        backgroundColor: AppColors.primary,
        child: const Icon(Icons.person_add, color: Colors.white),
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(14, 14, 14, 90),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          const Text('Member', style: TextStyle(fontSize: 20, fontWeight: FontWeight.w700)),
          const Text('Kelola member dan hutang', style: TextStyle(fontSize: 12, color: AppColors.text3)),
          const SizedBox(height: 12),
          Row(children: [
            Expanded(child: _MStatCard('${state.members.length}', 'Total Member', AppColors.primary)),
            const SizedBox(width: 8),
            Expanded(child: _MStatCard(
              'Rp ${_rupiahM.format(totalHutangAll)}',
              'Total Hutang Aktif',
              totalHutangAll > 0 ? AppColors.orange : AppColors.green,
            )),
          ]),
          const SizedBox(height: 12),
          TextField(
            onChanged: (v) => setState(() => _search = v),
            decoration: InputDecoration(
              hintText: '🔍 Cari member...',
              hintStyle: const TextStyle(color: AppColors.text3, fontSize: 14),
              filled: true, fillColor: AppColors.surface,
              border: OutlineInputBorder(borderRadius: BorderRadius.circular(10), borderSide: const BorderSide(color: AppColors.border, width: 1.5)),
              enabledBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(10), borderSide: const BorderSide(color: AppColors.border, width: 1.5)),
              focusedBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(10), borderSide: const BorderSide(color: AppColors.primary, width: 1.5)),
              contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
            ),
          ),
          const SizedBox(height: 8),
          GestureDetector(
            onTap: () => setState(() => _filterHutang = !_filterHutang),
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 7),
              decoration: BoxDecoration(
                color: _filterHutang ? AppColors.orange : AppColors.surface,
                border: Border.all(color: _filterHutang ? AppColors.orange : AppColors.border, width: 1.5),
                borderRadius: BorderRadius.circular(20),
              ),
              child: Text('💰 Ada Hutang',
                  style: TextStyle(fontSize: 12, fontWeight: FontWeight.w600,
                      color: _filterHutang ? Colors.white : AppColors.text2)),
            ),
          ),
          const SizedBox(height: 12),
          if (members.isEmpty)
            const Center(child: Padding(
              padding: EdgeInsets.all(40),
              child: Column(children: [
                Text('👥', style: TextStyle(fontSize: 44)),
                SizedBox(height: 10),
                Text('Belum ada member', style: TextStyle(fontSize: 16, fontWeight: FontWeight.w700)),
                Text('Tap + untuk tambah member baru', style: TextStyle(fontSize: 13, color: AppColors.text3)),
              ]),
            ))
          else
            ...members.map((m) {
              final hasHutang = m.totalHutang > 0;
              return GestureDetector(
                onTap: () => _openDetailSheet(context, m, state),
                child: Container(
                  margin: const EdgeInsets.only(bottom: 8),
                  padding: const EdgeInsets.all(14),
                  decoration: BoxDecoration(
                    color: hasHutang ? const Color(0xFFfff8f0) : AppColors.surface,
                    border: Border.all(color: hasHutang ? AppColors.orange : AppColors.border, width: 1.5),
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: Row(children: [
                    CircleAvatar(
                      radius: 20,
                      backgroundColor: hasHutang ? AppColors.orange : AppColors.primaryLight,
                      child: Text(m.nama[0].toUpperCase(),
                          style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w700, fontSize: 16)),
                    ),
                    const SizedBox(width: 12),
                    Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      Text(m.nama, style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 14)),
                      if (m.noHp.isNotEmpty)
                        Text(m.noHp, style: const TextStyle(fontSize: 12, color: AppColors.text3)),
                    ])),
                    Column(crossAxisAlignment: CrossAxisAlignment.end, children: [
                      if (hasHutang) ...[
                        Text('Rp ${_rupiahM.format(m.totalHutang)}',
                            style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w800, color: AppColors.orange)),
                        const Text('hutang', style: TextStyle(fontSize: 10, color: AppColors.text3)),
                      ] else
                        const Text('✅ Lunas', style: TextStyle(fontSize: 12, color: AppColors.green, fontWeight: FontWeight.w600)),
                    ]),
                  ]),
                ),
              );
            }),
        ]),
      ),
    );
  }

  void _openMemberModal(BuildContext context, {MemberModel? m}) {
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: AppColors.surface,
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(20))),
      builder: (ctx) => _MemberModal(member: m),
    );
  }

  void _openDetailSheet(BuildContext context, MemberModel m, AppState state) {
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: AppColors.surface,
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(20))),
      builder: (ctx) => _MemberDetailSheet(member: m),
    );
  }
}

// ── Member Modal (add/edit) ───────────────────────────────────────────────────

class _MemberModal extends StatefulWidget {
  final MemberModel? member;
  const _MemberModal({this.member});

  @override
  State<_MemberModal> createState() => _MemberModalState();
}

class _MemberModalState extends State<_MemberModal> {
  final _namaCtrl = TextEditingController();
  final _hpCtrl = TextEditingController();
  final _hutangAwalCtrl = TextEditingController();
  bool _saving = false;

  @override
  void initState() {
    super.initState();
    if (widget.member != null) {
      _namaCtrl.text = widget.member!.nama;
      _hpCtrl.text = widget.member!.noHp;
    }
  }

  @override
  void dispose() { _namaCtrl.dispose(); _hpCtrl.dispose(); _hutangAwalCtrl.dispose(); super.dispose(); }

  Future<void> _save() async {
    if (_saving) return;
    final nama = _namaCtrl.text.trim();
    if (nama.isEmpty) { showAppToast(context, 'Nama member wajib diisi!'); return; }
    setState(() => _saving = true);

    final hutangAwalStr = _hutangAwalCtrl.text.replaceAll(RegExp(r'[^0-9]'), '');
    final hutangAwal = int.tryParse(hutangAwalStr) ?? 0;

    final id = widget.member?.id ?? _uuidM.v4().replaceAll('-', '').substring(0, 12);
    final newMember = MemberModel(
      id: id,
      nama: nama,
      noHp: _hpCtrl.text.trim(),
      totalHutang: widget.member?.totalHutang ?? hutangAwal,
    );

    // Optimistic: langsung tampilkan di list sebelum Firebase konfirmasi
    if (widget.member == null && mounted) {
      context.read<AppState>().addMemberOptimistic(newMember);
    }

    if (mounted) {
      Navigator.pop(context);
      showAppToast(context, widget.member != null ? 'Member diperbarui!' : 'Member ditambahkan!');
    }
    
    // Simpan member
    await FirebaseService.saveMember(newMember);

    // Jika member baru dan ada hutang awal, buat riwayat HutangModel
    if (widget.member == null && hutangAwal > 0) {
      final hutangId = _uuidM.v4().replaceAll('-', '').substring(0, 12);
      final hutangModel = HutangModel(
        id: hutangId,
        memberId: id,
        namaMember: nama,
        keterangan: 'Hutang Awal',
        jumlah: hutangAwal,
        ts: DateTime.now().millisecondsSinceEpoch,
      );
      await FirebaseService.saveHutang(hutangModel);
    }
  }

  Future<void> _hapus() async {
    if (widget.member == null || _saving) return;
    final ok = await showDialog<bool>(context: context, builder: (_) => AlertDialog(
      title: const Text('Hapus Member?'),
      content: const Text('Data hutang member ini juga akan hilang.'),
      actions: [
        TextButton(onPressed: () => Navigator.pop(context, false), child: const Text('Batal')),
        TextButton(onPressed: () => Navigator.pop(context, true), child: const Text('Hapus', style: TextStyle(color: AppColors.red))),
      ],
    ));
    if (ok != true || !mounted) return;
    if (mounted) { Navigator.pop(context); showAppToast(context, 'Member dihapus.'); }
    await FirebaseService.deleteMember(widget.member!.id);
  }

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: EdgeInsets.fromLTRB(20, 20, 20, MediaQuery.of(context).viewInsets.bottom + 36),
      child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
        const SheetHandle(),
        Text(widget.member != null ? 'Edit Member' : 'Tambah Member',
            style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w700)),
        const SizedBox(height: 18),
        AppTextField(label: 'Nama Member', controller: _namaCtrl, hint: 'cth. Budi Santoso'),
        const SizedBox(height: 12),
        AppTextField(label: 'No HP (opsional)', controller: _hpCtrl, hint: '08xxxxxxxxx', keyboardType: TextInputType.phone),
        if (widget.member == null) ...[
          const SizedBox(height: 12),
          AppTextField(label: 'Hutang Awal (Opsional)', controller: _hutangAwalCtrl, hint: '0', keyboardType: TextInputType.number),
        ],
        const SizedBox(height: 18),
        PrimaryButton(label: _saving ? 'Menyimpan...' : 'Simpan', onTap: _saving ? () {} : _save),
        if (widget.member != null) ...[
          const SizedBox(height: 8),
          PrimaryButton(label: 'Hapus Member', onTap: _hapus, color: AppColors.red),
        ],
        const SizedBox(height: 8),
        PrimaryButton(label: 'Batal', onTap: () => Navigator.pop(context), color: AppColors.text2),
      ]),
    );
  }
}

// ── Member Detail Sheet ───────────────────────────────────────────────────────

class _MemberDetailSheet extends StatefulWidget {
  final MemberModel member;
  const _MemberDetailSheet({required this.member});

  @override
  State<_MemberDetailSheet> createState() => _MemberDetailSheetState();
}

class _MemberDetailSheetState extends State<_MemberDetailSheet> {
  int _tab = 0; // 0 = Hutang, 1 = Riwayat Transaksi

  @override
  Widget build(BuildContext context) {
    final state = context.watch<AppState>();
    final member = state.getMember(widget.member.id) ?? widget.member;
    final hutangs = state.hutangList.where((h) => h.memberId == member.id && !h.lunas).toList();
    final lunas = state.hutangList.where((h) => h.memberId == member.id && h.lunas).toList();
    final txHistory = state.transaksi
        .where((t) => t.memberId == member.id)
        .toList()
      ..sort((a, b) => b.ts.compareTo(a.ts));

    return Container(
      constraints: BoxConstraints(maxHeight: MediaQuery.of(context).size.height * 0.88),
      padding: const EdgeInsets.fromLTRB(20, 20, 20, 36),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        const SheetHandle(),
        // Header
        Row(children: [
          CircleAvatar(
            radius: 22,
            backgroundColor: member.totalHutang > 0 ? AppColors.orange : AppColors.primaryLight,
            child: Text(member.nama[0].toUpperCase(),
                style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w800, fontSize: 18)),
          ),
          const SizedBox(width: 12),
          Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(member.nama, style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w800)),
            if (member.noHp.isNotEmpty) Text(member.noHp, style: const TextStyle(fontSize: 12, color: AppColors.text3)),
          ])),
          TextButton(
            onPressed: () {
              Navigator.pop(context);
              showModalBottomSheet(
                context: context,
                isScrollControlled: true,
                backgroundColor: AppColors.surface,
                shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(20))),
                builder: (_) => _MemberModal(member: member),
              );
            },
            child: const Text('Edit', style: TextStyle(color: AppColors.primary, fontWeight: FontWeight.w700)),
          ),
        ]),
        const SizedBox(height: 10),
        // Total hutang banner
        Container(
          width: double.infinity,
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
          decoration: BoxDecoration(
            color: member.totalHutang > 0 ? const Color(0xFFfff3e0) : const Color(0xFFe8f5e9),
            borderRadius: BorderRadius.circular(12),
            border: Border.all(color: member.totalHutang > 0 ? AppColors.orange : AppColors.green, width: 1.5),
          ),
          child: Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
            Text(member.totalHutang > 0 ? 'Total Hutang' : '✅ Tidak Ada Hutang',
                style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w600)),
            if (member.totalHutang > 0)
              Text('Rp ${_rupiahM.format(member.totalHutang)}',
                  style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w800, color: AppColors.orange)),
          ]),
        ),
        const SizedBox(height: 12),
        // Tab bar
        Container(
          padding: const EdgeInsets.all(4),
          decoration: BoxDecoration(color: AppColors.surface2, borderRadius: BorderRadius.circular(12)),
          child: Row(children: [
            _tabBtn(0, '💰 Hutang (${hutangs.length})', hutangs.isNotEmpty ? AppColors.orange : AppColors.primary),
            _tabBtn(1, '🧾 Transaksi (${txHistory.length})', AppColors.primary),
          ]),
        ),
        const SizedBox(height: 12),
        // Content
        Expanded(child: SingleChildScrollView(
          child: _tab == 0
              ? _buildHutangTab(context, member, hutangs, lunas, state)
              : _buildTxTab(txHistory),
        )),
      ]),
    );
  }

  Widget _tabBtn(int idx, String label, Color color) {
    final active = _tab == idx;
    return Expanded(
      child: GestureDetector(
        onTap: () => setState(() => _tab = idx),
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 180),
          padding: const EdgeInsets.symmetric(vertical: 9),
          decoration: BoxDecoration(
            color: active ? AppColors.surface : Colors.transparent,
            borderRadius: BorderRadius.circular(9),
            boxShadow: active ? [const BoxShadow(color: Colors.black12, blurRadius: 4, offset: Offset(0, 1))] : [],
          ),
          child: Center(child: Text(label, style: TextStyle(
            fontSize: 12, fontWeight: FontWeight.w700,
            color: active ? color : AppColors.text3,
          ))),
        ),
      ),
    );
  }

  Widget _buildHutangTab(BuildContext context, MemberModel member, List<HutangModel> hutangs, List<HutangModel> lunas, AppState state) {
    return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      if (hutangs.isEmpty && lunas.isEmpty)
        const Padding(
          padding: EdgeInsets.symmetric(vertical: 32),
          child: Center(child: Text('Belum ada catatan hutang.', style: TextStyle(color: AppColors.text3))),
        ),
      if (hutangs.isNotEmpty) ...[
        const Text('HUTANG AKTIF', style: TextStyle(fontSize: 10, fontWeight: FontWeight.w700, color: AppColors.text3, letterSpacing: 0.5)),
        const SizedBox(height: 6),
        ...hutangs.map((h) => _HutangRow(
          hutang: h,
          member: member,
          onBayar: () => _openBayarSheet(context, h, member),
        )),
      ],
      if (lunas.isNotEmpty) ...[
        const SizedBox(height: 12),
        const Text('SUDAH LUNAS', style: TextStyle(fontSize: 10, fontWeight: FontWeight.w700, color: AppColors.text3, letterSpacing: 0.5)),
        const SizedBox(height: 6),
        ...lunas.map((h) => Container(
          margin: const EdgeInsets.only(bottom: 6),
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
          decoration: BoxDecoration(color: AppColors.surface2, borderRadius: BorderRadius.circular(8)),
          child: Row(children: [
            const Icon(Icons.check_circle, color: AppColors.green, size: 16),
            const SizedBox(width: 8),
            Expanded(child: Text(h.keterangan, style: const TextStyle(fontSize: 12, color: AppColors.text3))),
            Text('Rp ${_rupiahM.format(h.jumlah)}',
                style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w700, color: AppColors.text3, decoration: TextDecoration.lineThrough)),
          ]),
        )),
      ],
    ]);
  }

  Widget _buildTxTab(List<TransaksiModel> txList) {
    if (txList.isEmpty) {
      return const Padding(
        padding: EdgeInsets.symmetric(vertical: 40),
        child: Center(child: Column(children: [
          Text('🧾', style: TextStyle(fontSize: 40)),
          SizedBox(height: 10),
          Text('Belum ada riwayat transaksi', style: TextStyle(color: AppColors.text3)),
        ])),
      );
    }

    return Column(
      children: txList.map((tx) {
        final jam = DateFormat('d MMM yyyy, HH:mm', 'id_ID').format(tx.dateTime);
        final isHutang = tx.isBayarSebagian;
        return GestureDetector(
          onTap: () => _openTxDetailSheet(tx),
          child: Container(
            margin: const EdgeInsets.only(bottom: 8),
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: AppColors.surface,
              borderRadius: BorderRadius.circular(12),
              border: Border(
                left: BorderSide(color: isHutang ? AppColors.orange : AppColors.green, width: 3),
                top: BorderSide(color: AppColors.border.withOpacity(0.4)),
                right: BorderSide(color: AppColors.border.withOpacity(0.4)),
                bottom: BorderSide(color: AppColors.border.withOpacity(0.4)),
              ),
            ),
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Row(children: [
                Expanded(child: Text(jam, style: const TextStyle(fontSize: 11, color: AppColors.text3))),
                Text('Rp ${_rupiahM.format(tx.total)}',
                    style: TextStyle(fontSize: 14, fontWeight: FontWeight.w800,
                        color: isHutang ? AppColors.orange : AppColors.primaryDark)),
                const SizedBox(width: 4),
                const Icon(Icons.chevron_right, size: 16, color: AppColors.text3),
              ]),
              const SizedBox(height: 4),
              Text('${tx.items.length} item · Kasir: ${tx.namaUser}',
                  style: const TextStyle(fontSize: 11, color: AppColors.text3)),
              if (isHutang) ...[
                const SizedBox(height: 4),
                Row(children: [
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
                    decoration: BoxDecoration(
                      color: AppColors.orange.withOpacity(0.1),
                      borderRadius: BorderRadius.circular(6),
                    ),
                    child: Text('Bayar Rp ${_rupiahM.format(tx.dibayar)} / Hutang Rp ${_rupiahM.format(tx.sisaTagihan)}',
                        style: const TextStyle(fontSize: 10, fontWeight: FontWeight.w700, color: AppColors.orange)),
                  ),
                ]),
              ],
            ]),
          ),
        );
      }).toList(),
    );
  }

  void _openBayarSheet(BuildContext context, HutangModel h, MemberModel m) {
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: AppColors.surface,
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(20))),
      builder: (_) => _BayarHutangSheet(hutang: h, member: m),
    );
  }

  void _openTxDetailSheet(TransaksiModel tx) {
    final state = context.read<AppState>();
    final member = state.getMember(widget.member.id);
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: AppColors.surface,
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(20))),
      builder: (_) => _TxDetailSheet(tx: tx, memberSisaHutang: member?.totalHutang ?? 0),
    );
  }
}

class _HutangRow extends StatelessWidget {
  final HutangModel hutang;
  final MemberModel member;
  final VoidCallback onBayar;
  const _HutangRow({required this.hutang, required this.member, required this.onBayar});

  @override
  Widget build(BuildContext context) {
    final d = DateFormat('d MMM yyyy, HH:mm', 'id_ID').format(hutang.dateTime);
    final sisa = hutang.sisaHutang;
    return Container(
      margin: const EdgeInsets.only(bottom: 8),
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: const Color(0xFFfff8f0),
        border: Border.all(color: AppColors.orange, width: 1.5),
        borderRadius: BorderRadius.circular(10),
      ),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(children: [
          Expanded(child: Text(hutang.keterangan, style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 13))),
          Text('Rp ${_rupiahM.format(sisa)}',
              style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 14, color: AppColors.orange)),
        ]),
        const SizedBox(height: 2),
        Text(d, style: const TextStyle(fontSize: 11, color: AppColors.text3)),
        if (hutang.lunasBayar > 0)
          Text('Terbayar: Rp ${_rupiahM.format(hutang.lunasBayar)}',
              style: const TextStyle(fontSize: 11, color: AppColors.green)),
        const SizedBox(height: 8),
        GestureDetector(
          onTap: onBayar,
          child: Container(
            width: double.infinity,
            padding: const EdgeInsets.symmetric(vertical: 8),
            decoration: BoxDecoration(color: AppColors.green, borderRadius: BorderRadius.circular(8)),
            child: const Text('💰 Bayar Hutang', textAlign: TextAlign.center,
                style: TextStyle(fontSize: 12, fontWeight: FontWeight.w700, color: Colors.white)),
          ),
        ),
      ]),
    );
  }
}

// ── Bayar Hutang Sheet ────────────────────────────────────────────────────────

class _BayarHutangSheet extends StatefulWidget {
  final HutangModel hutang;
  final MemberModel member;
  const _BayarHutangSheet({required this.hutang, required this.member});

  @override
  State<_BayarHutangSheet> createState() => _BayarHutangSheetState();
}

class _BayarHutangSheetState extends State<_BayarHutangSheet> {
  final _ctrl = TextEditingController();
  bool _saving = false;
  bool _done = false;
  bool _printerConnected = false;
  int _dibayarFinal = 0;
  int _sisaFinal = 0;

  @override
  void initState() {
    super.initState();
    _ctrl.text = '${widget.hutang.sisaHutang}';
    _checkPrinter();
  }

  Future<void> _checkPrinter() async {
    final ok = await PrintService.isConnected;
    if (mounted) setState(() => _printerConnected = ok);
  }

  @override
  void dispose() { _ctrl.dispose(); super.dispose(); }

  Future<void> _bayar() async {
    if (_saving) return;
    final bayar = int.tryParse(_ctrl.text.replaceAll('.', '')) ?? 0;
    if (bayar <= 0) { showAppToast(context, 'Masukkan jumlah bayar!'); return; }
    setState(() => _saving = true);

    final newSisa = (widget.hutang.sisaHutang - bayar).clamp(0, widget.hutang.jumlah);

    await FirebaseService.bayarHutangBaru(widget.hutang.id, bayar, newSisa <= 0);

    if (mounted) {
      setState(() {
        _done = true;
        _saving = false;
        _dibayarFinal = bayar;
        _sisaFinal = newSisa;
      });
    }
  }

  Future<void> _print() async {
    final ok = await PrintService.printBayarHutang(
      memberName: widget.member.nama,
      keterangan: widget.hutang.keterangan,
      jumlahHutang: widget.hutang.jumlah,
      dibayar: _dibayarFinal,
      sisaHutang: _sisaFinal,
    );
    if (mounted) {
      showAppToast(context, ok ? '🖨 Struk tercetak!' : '❌ Printer tidak terhubung');
    }
  }

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: EdgeInsets.fromLTRB(20, 20, 20, MediaQuery.of(context).viewInsets.bottom + 36),
      child: _done ? _buildSuccessView() : _buildInputView(),
    );
  }

  Widget _buildInputView() {
    return Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
      const SheetHandle(),
      Text('💰 Bayar Hutang: ${widget.member.nama}',
          style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w700)),
      const SizedBox(height: 2),
      Text('Hutang: ${widget.hutang.keterangan}',
          style: const TextStyle(fontSize: 12, color: AppColors.text2)),
      const SizedBox(height: 2),
      Text('Sisa hutang: Rp ${_rupiahM.format(widget.hutang.sisaHutang)}',
          style: const TextStyle(fontSize: 13, color: AppColors.orange, fontWeight: FontWeight.w600)),
      const SizedBox(height: 16),
      AppTextField(label: 'Jumlah Bayar (Rp)', controller: _ctrl, keyboardType: TextInputType.number, hint: '0'),
      const SizedBox(height: 18),
      PrimaryButton(
        label: _saving ? 'Memproses...' : '✅ Konfirmasi Bayar',
        onTap: _saving ? () {} : _bayar,
        color: AppColors.green,
      ),
      const SizedBox(height: 8),
      PrimaryButton(label: 'Batal', onTap: () => Navigator.pop(context), color: AppColors.text2),
    ]);
  }

  Widget _buildSuccessView() {
    final lunas = _sisaFinal <= 0;
    return Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
      const SheetHandle(),
      Center(child: Column(children: [
        Container(
          width: 60, height: 60,
          decoration: BoxDecoration(
            color: lunas ? AppColors.green.withOpacity(0.12) : AppColors.green.withOpacity(0.1),
            shape: BoxShape.circle,
          ),
          child: Center(child: Text(lunas ? '🎉' : '✅', style: const TextStyle(fontSize: 28))),
        ),
        const SizedBox(height: 10),
        Text(lunas ? 'Hutang Lunas!' : 'Pembayaran Berhasil!',
            style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w800, color: AppColors.green)),
      ])),
      const SizedBox(height: 18),
      Container(
        width: double.infinity,
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          color: AppColors.surface2,
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: AppColors.border),
        ),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          _summaryRow('Member', widget.member.nama),
          const SizedBox(height: 6),
          _summaryRow('Hutang', widget.hutang.keterangan),
          const SizedBox(height: 6),
          _summaryRow('Total Hutang', 'Rp ${_rupiahM.format(widget.hutang.jumlah)}'),
          const Divider(height: 16),
          _summaryRow('Dibayar', 'Rp ${_rupiahM.format(_dibayarFinal)}',
              valueColor: AppColors.green, bold: true),
          const SizedBox(height: 4),
          _summaryRow(
            'Sisa',
            lunas ? 'LUNAS ✅' : 'Rp ${_rupiahM.format(_sisaFinal)}',
            valueColor: lunas ? AppColors.green : AppColors.orange,
            bold: true,
          ),
        ]),
      ),
      const SizedBox(height: 18),
      if (_printerConnected)
        PrimaryButton(
          label: '🖨 Cetak Bukti Bayar',
          onTap: _print,
          color: AppColors.primary,
        )
      else
        Container(
          width: double.infinity,
          padding: const EdgeInsets.symmetric(vertical: 10),
          decoration: BoxDecoration(
            color: AppColors.surface2,
            borderRadius: BorderRadius.circular(10),
            border: Border.all(color: AppColors.border),
          ),
          child: const Text('🖨 Printer belum terhubung',
              textAlign: TextAlign.center,
              style: TextStyle(fontSize: 12, color: AppColors.text3)),
        ),
      const SizedBox(height: 8),
      PrimaryButton(label: 'Selesai', onTap: () => Navigator.pop(context), color: AppColors.text2),
    ]);
  }

  Widget _summaryRow(String label, String value, {Color? valueColor, bool bold = false}) {
    return Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
      Text(label, style: const TextStyle(fontSize: 13, color: AppColors.text2)),
      Text(value, style: TextStyle(
        fontSize: 13,
        fontWeight: bold ? FontWeight.w800 : FontWeight.w600,
        color: valueColor ?? AppColors.text,
      )),
    ]);
  }
}

// ── Transaction Detail Sheet ──────────────────────────────────────────────────

class _TxDetailSheet extends StatefulWidget {
  final TransaksiModel tx;
  final int memberSisaHutang;
  const _TxDetailSheet({required this.tx, required this.memberSisaHutang});

  @override
  State<_TxDetailSheet> createState() => _TxDetailSheetState();
}

class _TxDetailSheetState extends State<_TxDetailSheet> {
  bool _printerConnected = false;

  @override
  void initState() {
    super.initState();
    _checkPrinter();
  }

  Future<void> _checkPrinter() async {
    final ok = await PrintService.isConnected;
    if (mounted) setState(() => _printerConnected = ok);
  }

  Future<void> _printUlang() async {
    final ok = await PrintService.printStruk(
      tx: widget.tx,
      sisaHutangMember: widget.memberSisaHutang > 0 ? widget.memberSisaHutang : null,
    );
    if (mounted) {
      showAppToast(context, ok ? '🖨 Struk tercetak!' : '❌ Printer tidak terhubung');
    }
  }

  @override
  Widget build(BuildContext context) {
    final tx = widget.tx;
    final jam = DateFormat('d MMM yyyy, HH:mm', 'id_ID').format(tx.dateTime);
    final isHutang = tx.isBayarSebagian;
    final kembalian = tx.dibayar > tx.total ? tx.dibayar - tx.total : 0;

    TransaksiItemModel? hutangItem;
    final belanjaItems = <TransaksiItemModel>[];
    for (final item in tx.items) {
      if (item.itemId == 'bayar_hutang') {
        hutangItem = item;
      } else {
        belanjaItems.add(item);
      }
    }
    final subtotalBelanja = belanjaItems.fold(0, (s, i) => s + i.subtotal);

    return Container(
      constraints: BoxConstraints(maxHeight: MediaQuery.of(context).size.height * 0.88),
      padding: const EdgeInsets.fromLTRB(20, 20, 20, 36),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        const SheetHandle(),
        Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
          Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            const Text('Detail Transaksi', style: TextStyle(fontSize: 16, fontWeight: FontWeight.w800)),
            Text(jam, style: const TextStyle(fontSize: 12, color: AppColors.text3)),
          ]),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
            decoration: BoxDecoration(
              color: isHutang ? AppColors.orange.withOpacity(0.12) : AppColors.green.withOpacity(0.12),
              borderRadius: BorderRadius.circular(8),
              border: Border.all(color: isHutang ? AppColors.orange : AppColors.green),
            ),
            child: Text(
              isHutang ? 'Ada Hutang' : tx.statusBayar,
              style: TextStyle(fontSize: 11, fontWeight: FontWeight.w700, color: isHutang ? AppColors.orange : AppColors.green),
            ),
          ),
        ]),
        const SizedBox(height: 4),
        Text('Kasir: ${tx.namaUser}', style: const TextStyle(fontSize: 12, color: AppColors.text3)),
        const SizedBox(height: 14),
        Expanded(child: SingleChildScrollView(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            const Text('DAFTAR BELANJA', style: TextStyle(fontSize: 10, fontWeight: FontWeight.w700, color: AppColors.text3, letterSpacing: 0.5)),
            const SizedBox(height: 8),
            ...belanjaItems.map((item) {
              final unitLabel = (item.unit.isNotEmpty && item.unit != '-') ? ' ${item.unit}' : '';
              return Padding(
                padding: const EdgeInsets.only(bottom: 8),
                child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Text(item.nama, style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w600)),
                    Text('${item.qty}$unitLabel × Rp ${_rupiahM.format(item.harga)}',
                        style: const TextStyle(fontSize: 11, color: AppColors.text3)),
                  ])),
                  Text('Rp ${_rupiahM.format(item.subtotal)}',
                      style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w700)),
                ]),
              );
            }),
            const Divider(height: 20),
            _detailRow('Subtotal Belanja', 'Rp ${_rupiahM.format(subtotalBelanja)}'),
            if (tx.diskon > 0) ...[
              const SizedBox(height: 6),
              _detailRow('🏷️ Diskon', '- Rp ${_rupiahM.format(tx.diskon)}', valueColor: AppColors.green),
              const SizedBox(height: 6),
              _detailRow('Setelah Diskon', 'Rp ${_rupiahM.format(subtotalBelanja - tx.diskon)}', valueColor: AppColors.green, bold: true),
            ],
            if (hutangItem != null) ...[
              const SizedBox(height: 6),
              _detailRow('Bayar Hutang Lama', 'Rp ${_rupiahM.format(hutangItem.harga)}'),
            ],
            const SizedBox(height: 6),
            _detailRow('Total Dibayar', 'Rp ${_rupiahM.format(tx.total)}', bold: true),
            const SizedBox(height: 6),
            _detailRow('Dibayar', 'Rp ${_rupiahM.format(tx.dibayar)}'),
            if (kembalian > 0) ...[
              const SizedBox(height: 6),
              _detailRow('Kembalian', 'Rp ${_rupiahM.format(kembalian)}', valueColor: AppColors.green),
            ],
            if (isHutang) ...[
              const SizedBox(height: 6),
              _detailRow('Hutang Transaksi Ini', 'Rp ${_rupiahM.format(tx.sisaTagihan)}',
                  valueColor: AppColors.orange, bold: true),
            ],
            const SizedBox(height: 6),
            _detailRow('Metode Bayar', _txMetodeLabel(tx.metodeBayar)),
            const SizedBox(height: 20),
            if (_printerConnected)
              GestureDetector(
                onTap: _printUlang,
                child: Container(
                  width: double.infinity,
                  padding: const EdgeInsets.symmetric(vertical: 13),
                  decoration: BoxDecoration(
                    color: AppColors.primary,
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: const Row(mainAxisAlignment: MainAxisAlignment.center, children: [
                    Icon(Icons.print, color: Colors.white, size: 18),
                    SizedBox(width: 8),
                    Text('Cetak Ulang Struk', style: TextStyle(fontSize: 14, fontWeight: FontWeight.w700, color: Colors.white)),
                  ]),
                ),
              )
            else
              Container(
                width: double.infinity,
                padding: const EdgeInsets.symmetric(vertical: 13),
                decoration: BoxDecoration(
                  color: AppColors.surface2,
                  borderRadius: BorderRadius.circular(10),
                  border: Border.all(color: AppColors.border),
                ),
                child: const Row(mainAxisAlignment: MainAxisAlignment.center, children: [
                  Icon(Icons.print_disabled_outlined, color: AppColors.text3, size: 18),
                  SizedBox(width: 8),
                  Text('Printer belum terhubung', style: TextStyle(fontSize: 13, color: AppColors.text3)),
                ]),
              ),
          ]),
        )),
      ]),
    );
  }

  Widget _detailRow(String label, String value, {Color? valueColor, bool bold = false}) {
    return Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
      Text(label, style: const TextStyle(fontSize: 13, color: AppColors.text2)),
      Text(value, style: TextStyle(
        fontSize: 13,
        fontWeight: bold ? FontWeight.w800 : FontWeight.w600,
        color: valueColor ?? AppColors.text,
      )),
    ]);
  }
}

// ─────────────────────────────────────────────────────────────────────────────

class _MStatCard extends StatelessWidget {
  final String value, label;
  final Color color;
  const _MStatCard(this.value, this.label, this.color);

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 12),
      decoration: BoxDecoration(
        color: color.withOpacity(0.08),
        border: Border.all(color: color.withOpacity(0.4), width: 1.5),
        borderRadius: BorderRadius.circular(12),
      ),
      child: Column(children: [
        Text(value, style: TextStyle(fontSize: 14, fontWeight: FontWeight.w800, color: color), textAlign: TextAlign.center),
        const SizedBox(height: 2),
        Text(label, style: const TextStyle(fontSize: 10, color: AppColors.text3), textAlign: TextAlign.center),
      ]),
    );
  }
}
