import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:intl/intl.dart';
import '../services/app_state.dart';
import '../models/models.dart';
import '../utils/theme.dart';

final _rupiahL = NumberFormat('#,###', 'id_ID');

class LaporanScreen extends StatefulWidget {
  const LaporanScreen({super.key});

  @override
  State<LaporanScreen> createState() => _LaporanScreenState();
}

class _LaporanScreenState extends State<LaporanScreen> {
  String _calType = 'today';
  int _calYear = DateTime.now().year;
  int _calMonth = DateTime.now().month;
  int _tabIdx = 0; // 0=pendapatan, 1=member hutang

  final List<String> _bulan = ['Jan','Feb','Mar','Apr','Mei','Jun','Jul','Agu','Sep','Okt','Nov','Des'];

  String _toDs(int ts) {
    final d = DateTime.fromMillisecondsSinceEpoch(ts);
    return '${d.year}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';
  }

  List<TransaksiModel> _filteredTx(List<TransaksiModel> all) {
    final now = DateTime.now();
    final todayStr = _toDs(now.millisecondsSinceEpoch);
    if (_calType == 'today') return all.where((t) => _toDs(t.ts) == todayStr).toList();
    if (_calType == 'month') {
      final prefix = '$_calYear-${_calMonth.toString().padLeft(2, '0')}';
      return all.where((t) => _toDs(t.ts).startsWith(prefix)).toList();
    }
    if (_calType == 'year') return all.where((t) => _toDs(t.ts).startsWith('$_calYear')).toList();
    return all.where((t) => _toDs(t.ts) == todayStr).toList();
  }

  @override
  Widget build(BuildContext context) {
    final state = context.watch<AppState>();
    final txList = _filteredTx(state.transaksi);
    // Zero-Error Data Rule: pendapatan = Σ dibayar (bukan total), hutang = Σ sisa tagihan
    final pendapatan = txList.fold(0, (s, t) => s + t.dibayar);
    final hutangNota = txList.fold(0, (s, t) => s + t.sisaTagihan);
    final membersHutang = state.members.where((m) => m.totalHutang > 0).toList()
      ..sort((a, b) => b.totalHutang.compareTo(a.totalHutang));

    // Top items sold
    final Map<String, Map<String, dynamic>> byItem = {};
    for (final tx in txList) {
      for (final item in tx.items) {
        byItem[item.nama] ??= {'emoji': item.emoji, 'unit': item.unit, 'qty': 0, 'revenue': 0};
        byItem[item.nama]!['qty'] = (byItem[item.nama]!['qty'] as int) + item.qty;
        byItem[item.nama]!['revenue'] = (byItem[item.nama]!['revenue'] as int) + item.subtotal;
      }
    }
    final topItems = byItem.entries.toList()
      ..sort((a, b) => (b.value['revenue'] as int).compareTo(a.value['revenue'] as int));

    return SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(14, 14, 14, 90),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        const Text('Laporan', style: TextStyle(fontSize: 20, fontWeight: FontWeight.w700)),
        const Text('Rekap pendapatan & hutang member', style: TextStyle(fontSize: 12, color: AppColors.text3)),
        const SizedBox(height: 12),

        // Tab selector
        Row(children: [
          _LapTab(label: '💰 Pendapatan', active: _tabIdx == 0, onTap: () => setState(() => _tabIdx = 0)),
          const SizedBox(width: 8),
          _LapTab(label: '📝 Hutang Member', active: _tabIdx == 1, onTap: () => setState(() => _tabIdx = 1)),
        ]),
        const SizedBox(height: 12),

        if (_tabIdx == 0) ...[
          // ── Date filter ────────────────────────────────────────────────────
          _buildDateFilter(),
          const SizedBox(height: 12),

          // ── Summary ────────────────────────────────────────────────────────
          Container(
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              gradient: const LinearGradient(colors: [AppColors.primary, AppColors.primaryLight]),
              borderRadius: BorderRadius.circular(14),
            ),
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              const Text('Total Pendapatan', style: TextStyle(color: Colors.white70, fontSize: 12)),
              const SizedBox(height: 4),
              Text('Rp ${_rupiahL.format(pendapatan)}',
                  style: const TextStyle(color: Colors.white, fontSize: 22, fontWeight: FontWeight.w800)),
              const SizedBox(height: 8),
              Row(children: [
                _InfoChip('${txList.length} transaksi'),
                const SizedBox(width: 8),
                _InfoChip('Hutang: Rp ${_rupiahL.format(hutangNota)}'),
              ]),
            ]),
          ),
          const SizedBox(height: 12),

          // ── Top products ───────────────────────────────────────────────────
          if (topItems.isNotEmpty) ...[
            const Text('TOP PRODUK', style: TextStyle(fontSize: 10, fontWeight: FontWeight.w700, color: AppColors.text3, letterSpacing: 0.5)),
            const SizedBox(height: 8),
            ...topItems.take(10).map((e) => Padding(
              padding: const EdgeInsets.only(bottom: 8),
              child: Row(children: [
                Text(e.value['emoji'] ?? '🌿', style: const TextStyle(fontSize: 20)),
                const SizedBox(width: 10),
                Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text(e.key, style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 13)),
                  Text('${e.value['qty']} ${e.value['unit']} terjual', style: const TextStyle(fontSize: 11, color: AppColors.text3)),
                ])),
                Text('Rp ${_rupiahL.format(e.value['revenue'])}',
                    style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 13, color: AppColors.primary)),
              ]),
            )),
          ] else
            const Center(child: Padding(
              padding: EdgeInsets.all(30),
              child: Column(children: [
                Text('📋', style: TextStyle(fontSize: 40)),
                SizedBox(height: 10),
                Text('Belum ada transaksi pada periode ini', style: TextStyle(fontSize: 13, color: AppColors.text3)),
              ]),
            )),
        ] else ...[
          // ── Member hutang ──────────────────────────────────────────────────
          Container(
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              color: membersHutang.isEmpty ? const Color(0xFFe8f5e9) : const Color(0xFFfff3e0),
              border: Border.all(color: membersHutang.isEmpty ? AppColors.green : AppColors.orange, width: 1.5),
              borderRadius: BorderRadius.circular(14),
            ),
            child: Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
              Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                const Text('Total Hutang Beredar', style: TextStyle(fontSize: 12, color: AppColors.text3)),
                Text('Rp ${_rupiahL.format(state.totalHutangAktif)}',
                    style: TextStyle(fontSize: 18, fontWeight: FontWeight.w800,
                        color: membersHutang.isEmpty ? AppColors.green : AppColors.orange)),
              ]),
              Text('${membersHutang.length} member', style: const TextStyle(fontSize: 13, color: AppColors.text2)),
            ]),
          ),
          const SizedBox(height: 12),
          if (membersHutang.isEmpty)
            const Center(child: Padding(
              padding: EdgeInsets.all(30),
              child: Column(children: [
                Text('✅', style: TextStyle(fontSize: 40)),
                SizedBox(height: 10),
                Text('Tidak ada hutang aktif', style: TextStyle(fontSize: 15, fontWeight: FontWeight.w700)),
                Text('Semua member sudah melunasi hutang', style: TextStyle(fontSize: 12, color: AppColors.text3)),
              ]),
            ))
          else
            ...membersHutang.map((m) {
              final mHutangs = state.hutangList.where((h) => h.memberId == m.id && !h.lunas).toList();
              return Container(
                margin: const EdgeInsets.only(bottom: 8),
                padding: const EdgeInsets.all(14),
                decoration: BoxDecoration(
                  color: const Color(0xFFfff8f0),
                  border: Border.all(color: AppColors.orange, width: 1.5),
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Row(children: [
                  CircleAvatar(
                    radius: 18,
                    backgroundColor: AppColors.orange,
                    child: Text(m.nama[0].toUpperCase(), style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w700)),
                  ),
                  const SizedBox(width: 10),
                  Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Text(m.nama, style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 14)),
                    Text('${mHutangs.length} nota hutang', style: const TextStyle(fontSize: 11, color: AppColors.text3)),
                    if (m.noHp.isNotEmpty) Text(m.noHp, style: const TextStyle(fontSize: 11, color: AppColors.text3)),
                  ])),
                  Text('Rp ${_rupiahL.format(m.totalHutang)}',
                      style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 14, color: AppColors.orange)),
                ]),
              );
            }),
        ],
      ]),
    );
  }

  Widget _buildDateFilter() {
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
                  child: Text(t[1], style: TextStyle(fontSize: 12, fontWeight: FontWeight.w600, color: _calType == t[0] ? Colors.white : AppColors.text2)),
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
                  child: Center(child: Text(_bulan[i], style: TextStyle(fontSize: 12, fontWeight: FontWeight.w600, color: active ? Colors.white : AppColors.text2))),
                ),
              );
            }),
          ),
        ],
        if (_calType == 'year') ...[
          const SizedBox(height: 10),
          Row(children: [
            IconButton(onPressed: () => setState(() => _calYear -= 8), icon: const Icon(Icons.arrow_left)),
            Expanded(child: Center(child: Text('$_calYear', style: const TextStyle(fontWeight: FontWeight.w800)))),
            IconButton(onPressed: () => setState(() => _calYear += 8), icon: const Icon(Icons.arrow_right)),
          ]),
          GridView.count(
            crossAxisCount: 4, shrinkWrap: true, physics: const NeverScrollableScrollPhysics(),
            mainAxisSpacing: 6, crossAxisSpacing: 6, childAspectRatio: 1.5,
            children: List.generate(8, (i) {
              final y = (_calYear ~/ 8) * 8 + i;
              final active = y == _calYear;
              return GestureDetector(
                onTap: () => setState(() => _calYear = y),
                child: Container(
                  decoration: BoxDecoration(
                    color: active ? AppColors.primary : AppColors.surface2,
                    border: Border.all(color: active ? AppColors.primary : AppColors.border, width: 1.5),
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: Center(child: Text('$y', style: TextStyle(fontSize: 12, fontWeight: FontWeight.w600, color: active ? Colors.white : AppColors.text2))),
                ),
              );
            }),
          ),
        ],
      ]),
    );
  }
}

class _LapTab extends StatelessWidget {
  final String label;
  final bool active;
  final VoidCallback onTap;
  const _LapTab({required this.label, required this.active, required this.onTap});

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 9),
        decoration: BoxDecoration(
          color: active ? AppColors.primary : AppColors.surface,
          border: Border.all(color: active ? AppColors.primary : AppColors.border, width: 1.5),
          borderRadius: BorderRadius.circular(10),
        ),
        child: Text(label, style: TextStyle(fontSize: 13, fontWeight: FontWeight.w700, color: active ? Colors.white : AppColors.text2)),
      ),
    );
  }
}

class _InfoChip extends StatelessWidget {
  final String label;
  const _InfoChip(this.label);

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
      decoration: BoxDecoration(color: Colors.white.withOpacity(0.2), borderRadius: BorderRadius.circular(20)),
      child: Text(label, style: const TextStyle(fontSize: 11, color: Colors.white, fontWeight: FontWeight.w600)),
    );
  }
}
