import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:intl/intl.dart';
import 'dart:async';
import '../services/app_state.dart';
import '../models/models.dart';
import '../utils/theme.dart';
import '../widgets/shared_widgets.dart';
import 'gudang_screen.dart';

final _rupiahD = NumberFormat('#,###', 'id_ID');

// ── Simple bar data ───────────────────────────────────────────────────────────
class _BarData {
  final String label;
  final int value;
  const _BarData(this.label, this.value);
}

class DashboardScreen extends StatefulWidget {
  const DashboardScreen({super.key});

  @override
  State<DashboardScreen> createState() => _DashboardScreenState();
}

class _DashboardScreenState extends State<DashboardScreen> {
  Timer? _clockTimer;
  String _clockStr = '';

  // Tab state
  int _tabIndex = 0; // 0 = Ringkasan, 1 = Laporan

  // Laporan state
  String _calType = 'today';
  int _calYear = DateTime.now().year;
  int _calMonth = DateTime.now().month;
  int _lapTabIdx = 0; // 0=pendapatan, 1=member hutang
  int _selectedBarIndex = -1;

  // Date Range Picker state
  DateTime? _rangeStart;
  DateTime? _rangeEnd;

  final List<String> _bulan = ['Jan','Feb','Mar','Apr','Mei','Jun','Jul','Agu','Sep','Okt','Nov','Des'];

  @override
  void initState() {
    super.initState();
    _updateClock();
    _clockTimer = Timer.periodic(const Duration(seconds: 1), (_) => _updateClock());
  }

  void _updateClock() => setState(() =>
      _clockStr = DateFormat('EEEE, d MMMM yyyy · HH:mm:ss', 'id_ID').format(DateTime.now()));

  @override
  void dispose() { _clockTimer?.cancel(); super.dispose(); }

  String _getGreeting() {
    final h = DateTime.now().hour;
    if (h < 12) return 'Selamat Pagi 🌅';
    if (h < 15) return 'Selamat Siang ☀️';
    if (h < 18) return 'Selamat Sore 🌆';
    return 'Selamat Malam 🌙';
  }

  String _toDs(int ts) {
    final d = DateTime.fromMillisecondsSinceEpoch(ts);
    return '${d.year}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';
  }

  List<TransaksiModel> _filteredTx(List<TransaksiModel> all) {
    final now = DateTime.now();
    final todayStr = _toDs(now.millisecondsSinceEpoch);
    if (_calType == 'today') return all.where((t) => _toDs(t.ts) == todayStr).toList();
    if (_calType == 'week') {
      final monday = now.subtract(Duration(days: now.weekday - 1));
      final weekStart = DateTime(monday.year, monday.month, monday.day).millisecondsSinceEpoch;
      final weekEnd   = DateTime(monday.year, monday.month, monday.day + 6, 23, 59, 59).millisecondsSinceEpoch;
      return all.where((t) => t.ts >= weekStart && t.ts <= weekEnd).toList();
    }
    if (_calType == 'month') {
      final prefix = '$_calYear-${_calMonth.toString().padLeft(2, '0')}';
      return all.where((t) => _toDs(t.ts).startsWith(prefix)).toList();
    }
    if (_calType == 'year') return all.where((t) => _toDs(t.ts).startsWith('$_calYear')).toList();
    if (_calType == 'range' && _rangeStart != null && _rangeEnd != null) {
      final start = DateTime(_rangeStart!.year, _rangeStart!.month, _rangeStart!.day).millisecondsSinceEpoch;
      final end   = DateTime(_rangeEnd!.year, _rangeEnd!.month, _rangeEnd!.day, 23, 59, 59).millisecondsSinceEpoch;
      return all.where((t) => t.ts >= start && t.ts <= end).toList();
    }
    return all.where((t) => _toDs(t.ts) == todayStr).toList();
  }

  /// Format singkat: 150000 → "150rb", 2500000 → "2.5jt"
  String _fmtK(int v) {
    if (v >= 1000000) return '${(v / 1000000).toStringAsFixed(v % 1000000 == 0 ? 0 : 1)}jt';
    if (v >= 1000) return '${(v / 1000).toStringAsFixed(0)}rb';
    return '$v';
  }

  // ===========================================================================
  // BUILD
  // ===========================================================================
  @override
  Widget build(BuildContext context) {
    final state = context.watch<AppState>();

    return SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(16, 16, 16, 100),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        // ── Header ──────────────────────────────────────────────────────────
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(_getGreeting(),
                  style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w600, color: AppColors.text3)),
              const Text('Dashboard',
                  style: TextStyle(fontSize: 26, fontWeight: FontWeight.w800, letterSpacing: -0.5)),
              Text(_clockStr,
                  style: const TextStyle(fontSize: 11, color: AppColors.text3, fontWeight: FontWeight.w500)),
            ]),
            Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                gradient: const LinearGradient(
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                  colors: [AppColors.primary, AppColors.primaryLight],
                ),
                shape: BoxShape.circle,
                boxShadow: [BoxShadow(color: AppColors.primary.withOpacity(0.35), blurRadius: 12, offset: const Offset(0, 5))],
              ),
              child: const Icon(Icons.analytics_rounded, color: Colors.white, size: 22),
            ),
          ],
        ),
        const SizedBox(height: 20),

        // ── Main Tab Bar ─────────────────────────────────────────────────────
        Container(
          padding: const EdgeInsets.all(4),
          decoration: BoxDecoration(
            color: AppColors.surface3.withOpacity(0.5),
            borderRadius: BorderRadius.circular(16),
          ),
          child: Row(children: [
            _buildMainTab(0, 'Ringkasan', Icons.grid_view_rounded),
            _buildMainTab(1, 'Laporan & Analitik', Icons.bar_chart_rounded),
          ]),
        ),
        const SizedBox(height: 20),

        // ── Content ──────────────────────────────────────────────────────────
        AnimatedSwitcher(
          duration: const Duration(milliseconds: 300),
          switchInCurve: Curves.easeOutCubic,
          switchOutCurve: Curves.easeInCubic,
          transitionBuilder: (child, anim) => FadeTransition(
            opacity: anim,
            child: SlideTransition(
              position: Tween<Offset>(begin: const Offset(0, 0.03), end: Offset.zero).animate(anim),
              child: child,
            ),
          ),
          child: KeyedSubtree(
            key: ValueKey(_tabIndex),
            child: _tabIndex == 0 ? _buildRingkasanTab(state) : _buildLaporanTab(state),
          ),
        ),
      ]),
    );
  }

  Widget _buildMainTab(int index, String title, IconData icon) {
    final isActive = _tabIndex == index;
    return Expanded(
      child: GestureDetector(
        onTap: () => setState(() => _tabIndex = index),
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 250),
          curve: Curves.easeInOut,
          padding: const EdgeInsets.symmetric(vertical: 12),
          decoration: BoxDecoration(
            color: isActive ? AppColors.surface : Colors.transparent,
            borderRadius: BorderRadius.circular(12),
            boxShadow: isActive
                ? [BoxShadow(color: Colors.black.withOpacity(0.06), blurRadius: 8, offset: const Offset(0, 4))]
                : [],
          ),
          child: Row(mainAxisAlignment: MainAxisAlignment.center, children: [
            Icon(icon, size: 16, color: isActive ? AppColors.primary : AppColors.text3),
            const SizedBox(width: 8),
            Text(title, style: TextStyle(
              fontSize: 13,
              fontWeight: isActive ? FontWeight.w800 : FontWeight.w600,
              color: isActive ? AppColors.primary : AppColors.text3,
            )),
          ]),
        ),
      ),
    );
  }

  // ===========================================================================
  // TAB 1: RINGKASAN
  // ===========================================================================
  Widget _buildRingkasanTab(AppState state) {
    final txHariIni = state.transaksiHariIni;
    final pendapatan = state.pendapatanHariIni;
    final lowCount = state.lowItems.length;
    final itemTerjual = txHariIni.fold<int>(0, (s, t) => s + t.items.fold(0, (a, i) => a + i.qty));
    final memberHutang = state.members.where((m) => m.totalHutang > 0).length;
    final stokAman = state.items.where((i) => i.qty > i.min).length;
    final avgPerTx = txHariIni.isEmpty ? 0 : pendapatan ~/ txHariIni.length;

    int totalCash = 0;
    int totalTransfer = 0;
    for (var tx in txHariIni) {
      if (tx.metodeBayar.toLowerCase().contains('tunai')) totalCash += tx.dibayar;
      if (tx.metodeBayar.toLowerCase().contains('transfer')) totalTransfer += tx.dibayar;
    }

    return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      // ── Hero Revenue Card ────────────────────────────────────────────────
      Container(
        width: double.infinity,
        padding: const EdgeInsets.fromLTRB(22, 22, 22, 20),
        decoration: BoxDecoration(
          gradient: const LinearGradient(
            colors: [AppColors.primaryDark, AppColors.primary, AppColors.primaryLight],
            stops: [0.0, 0.5, 1.0],
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
          ),
          borderRadius: BorderRadius.circular(22),
          boxShadow: [
            BoxShadow(color: AppColors.primaryDark.withOpacity(0.35), blurRadius: 18, offset: const Offset(0, 8)),
          ],
        ),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Row(children: [
            Container(
              padding: const EdgeInsets.all(5),
              decoration: BoxDecoration(
                gradient: const LinearGradient(
                  colors: [AppColors.primaryDark, AppColors.primary, AppColors.primaryLight],
                  stops: [0.0, 0.5, 1.0],
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                ),
                borderRadius: BorderRadius.circular(20),
              ),
              child: const Icon(Icons.account_balance_wallet_rounded, color: Colors.white, size: 15),
            ),
            const SizedBox(width: 9),
            const Text('Pendapatan Hari Ini',
                style: TextStyle(color: Colors.white, fontSize: 13, fontWeight: FontWeight.w700, letterSpacing: 0.2)),
          ]),
          const SizedBox(height: 12),
          TweenAnimationBuilder<double>(
            key: ValueKey(pendapatan),
            tween: Tween(begin: 0, end: pendapatan.toDouble()),
            duration: const Duration(milliseconds: 900),
            curve: Curves.easeOutCubic,
            builder: (_, v, __) => Text(
              'Rp ${_rupiahD.format(v.toInt())}',
              style: const TextStyle(
                  color: Colors.white, fontSize: 32, fontWeight: FontWeight.w800, letterSpacing: -1),
            ),
          ),
          if (txHariIni.isNotEmpty) ...[
            const SizedBox(height: 4),
            Text('Rata-rata Rp ${_rupiahD.format(avgPerTx)} / transaksi',
                style: const TextStyle(color: Colors.white, fontSize: 12, fontWeight: FontWeight.w600)),
            const SizedBox(height: 8),
            Row(children: [
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                decoration: BoxDecoration(color: Colors.white.withOpacity(0.15), borderRadius: BorderRadius.circular(6)),
                child: Text('💵 Tunai: Rp ${_rupiahD.format(totalCash)}', style: const TextStyle(color: Colors.white, fontSize: 11, fontWeight: FontWeight.w600)),
              ),
              const SizedBox(width: 8),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                decoration: BoxDecoration(color: Colors.white.withOpacity(0.15), borderRadius: BorderRadius.circular(6)),
                child: Text('📱 Non-Tunai: Rp ${_rupiahD.format(totalTransfer)}', style: const TextStyle(color: Colors.white, fontSize: 11, fontWeight: FontWeight.w600)),
              ),
            ]),
          ],
          const SizedBox(height: 18),
          Row(children: [
            _GlassChip(icon: '🛒', label: '${txHariIni.length} transaksi'),
            const SizedBox(width: 8),
            _GlassChip(icon: '📦', label: '$itemTerjual item terjual'),
          ]),
        ]),
      ),
      const SizedBox(height: 14),

      // ── Stat Grid ────────────────────────────────────────────────────────
      GridView.count(
        crossAxisCount: 2,
        shrinkWrap: true,
        mainAxisSpacing: 12,
        crossAxisSpacing: 12,
        childAspectRatio: 1.1,
        physics: const NeverScrollableScrollPhysics(),
        children: [
          _SumCard(
            icon: Icons.inventory_2_rounded,
            label: 'Stok Toko',
            numValue: state.items.length,
            sub: '$stokAman item aman',
            accentColor: AppColors.primary,
          ),
          _SumCard(
            icon: Icons.warning_amber_rounded,
            label: 'Perlu Perhatian',
            numValue: lowCount,
            sub: lowCount > 0 ? 'Item menipis/habis' : 'Semua stok aman ✓',
            warn: lowCount > 0,
            accentColor: AppColors.red,
            onTap: lowCount > 0 ? () => _showLowSheet(context, state) : null,
          ),
          _SumCard(
            icon: Icons.money_off_rounded,
            label: 'Member Berhutang',
            numValue: memberHutang,
            sub: memberHutang > 0
                ? 'Rp ${_rupiahD.format(state.totalHutangAktif)}'
                : 'Tidak ada hutang ✓',
            warn: memberHutang > 0,
            warnColor: AppColors.orange,
            accentColor: AppColors.orange,
            onTap: memberHutang > 0 ? () => _showMemberHutangSheet(context, state) : null,
          ),
          _SumCard(
            icon: Icons.group_rounded,
            label: 'Total Member',
            numValue: state.members.length,
            sub: 'Terdaftar',
            accentColor: const Color(0xFF3B7DD8),
            onTap: state.members.isNotEmpty ? () => _showAllMembersSheet(context, state) : null,
          ),
        ],
      ),
      const SizedBox(height: 26),

      // ── Transaksi Terbaru ─────────────────────────────────────────────────
      if (txHariIni.isNotEmpty) ...[
        _buildSectionTitle(
          'Transaksi Hari Ini',
          trailing: 'Lihat Semua →',
          onTrailingTap: () => setState(() { _tabIndex = 1; _calType = 'today'; _lapTabIdx = 0; }),
        ),
        const SizedBox(height: 12),
        ...txHariIni.take(5).map((tx) => _buildTxCard(tx, isToday: true)),
      ] else ...[
        _buildSectionTitle('Transaksi Hari Ini'),
        const SizedBox(height: 12),
        _buildEmptyState('Belum ada transaksi hari ini', icon: '🛒', sub: 'Transaksi baru akan muncul di sini'),
      ],

      // ── Riwayat Mutasi Gudang ─────────────────────────────────────────────
      if (state.gudangEnabled) ...[
        const SizedBox(height: 26),
        _buildSectionTitle(
          'Riwayat Mutasi Gudang',
          trailing: 'Lihat Semua →',
          onTrailingTap: () => _navigateToGudangRiwayat(context),
        ),
        const SizedBox(height: 12),
        if (state.histGudang.isEmpty)
          _buildEmptyState('Belum ada mutasi gudang', icon: '📦', sub: 'Transfer stok dari gudang akan tercatat di sini')
        else
          ...state.histGudang.where((h) => !h.cancelled).take(5).map((h) {
            final jam = DateFormat('d MMM, HH:mm', 'id_ID').format(h.dateTime);
            return Container(
              margin: const EdgeInsets.only(bottom: 10),
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
              decoration: BoxDecoration(
                color: AppColors.surface,
                borderRadius: BorderRadius.circular(14),
                border: Border(
                  left: const BorderSide(color: AppColors.primaryLight, width: 4),
                  top: BorderSide(color: AppColors.border.withOpacity(0.4)),
                  right: BorderSide(color: AppColors.border.withOpacity(0.4)),
                  bottom: BorderSide(color: AppColors.border.withOpacity(0.4)),
                ),
                boxShadow: [BoxShadow(color: Colors.black.withOpacity(0.02), blurRadius: 4, offset: const Offset(0, 2))],
              ),
              child: Row(children: [
                Container(
                  width: 44, height: 44,
                  decoration: BoxDecoration(
                    color: AppColors.primaryLight.withOpacity(0.1),
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Center(child: Text(h.emoji, style: const TextStyle(fontSize: 22))),
                ),
                const SizedBox(width: 12),
                Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text(h.namaItem, style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 14)),
                  const SizedBox(height: 2),
                  Text('${h.namaUser} • $jam', style: const TextStyle(fontSize: 11, color: AppColors.text3)),
                ])),
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                  decoration: BoxDecoration(
                    color: AppColors.primary.withOpacity(0.08),
                    borderRadius: BorderRadius.circular(20),
                    border: Border.all(color: AppColors.primary.withOpacity(0.2)),
                  ),
                  child: Text('${h.qty} ${h.unit}',
                      style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w800, color: AppColors.primary)),
                ),
              ]),
            );
          }),
      ],
    ]);
  }

  // ===========================================================================
  // TAB 2: LAPORAN & ANALITIK
  // ===========================================================================
  Widget _buildLaporanTab(AppState state) {
    final txList = _filteredTx(state.transaksi);
    final pendapatan = txList.fold(0, (s, t) => s + t.dibayar);
    final hutangNota = txList.fold(0, (s, t) => s + t.sisaTagihan);
    final membersHutang = state.members.where((m) => m.totalHutang > 0).toList()
      ..sort((a, b) => b.totalHutang.compareTo(a.totalHutang));

    return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      // Sub-Tabs
      Row(children: [
        _LapTab(label: '💰 Pendapatan', active: _lapTabIdx == 0, onTap: () => setState(() => _lapTabIdx = 0)),
        const SizedBox(width: 10),
        _LapTab(label: '📝 Hutang Member', active: _lapTabIdx == 1, onTap: () => setState(() => _lapTabIdx = 1)),
      ]),
      const SizedBox(height: 20),

      if (_lapTabIdx == 0) ...[
        // Date Filter
        _buildDateFilter(),
        const SizedBox(height: 20),

        // Period Summary Card
        Container(
          width: double.infinity,
          padding: const EdgeInsets.all(22),
          decoration: BoxDecoration(
            gradient: const LinearGradient(
              colors: [AppColors.primaryDark, AppColors.primary, AppColors.primaryLight],
              stops: [0.0, 0.5, 1.0],
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
            ),
            borderRadius: BorderRadius.circular(20),
          ),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text('Total Pendapatan · ${_periodLabel()}',
                style: const TextStyle(color: Colors.white, fontSize: 13, fontWeight: FontWeight.w700)),
            const SizedBox(height: 10),
            TweenAnimationBuilder<double>(
              key: ValueKey('$pendapatan-$_calType-$_calYear-$_calMonth'),
              tween: Tween(begin: 0, end: pendapatan.toDouble()),
              duration: const Duration(milliseconds: 900),
              curve: Curves.easeOutCubic,
              builder: (_, v, __) => Text(
                'Rp ${_rupiahD.format(v.toInt())}',
                style: const TextStyle(color: Colors.white, fontSize: 30, fontWeight: FontWeight.w800, letterSpacing: -0.5),
              ),
            ),
            const SizedBox(height: 18),
            Row(children: [
              _GlassChip(icon: '📊', label: '${txList.length} transaksi'),
              const SizedBox(width: 8),
              _GlassChip(icon: '📒', label: 'Hutang: Rp ${_rupiahD.format(hutangNota)}', color: AppColors.accent),
            ]),
          ]),
        ),
        const SizedBox(height: 20),

        // Bar Chart Pendapatan Harian
        _buildRevenueChart(txList),
        if (_calType != 'today') const SizedBox(height: 20),

        // Detail Transaksi
        _buildSectionTitle('Detail Transaksi', trailing: _periodLabel(), trailingIsLabel: true),
        const SizedBox(height: 12),
        if (txList.isEmpty)
          _buildEmptyState('Belum ada transaksi pada periode ini', sub: 'Coba pilih periode lain')
        else
          ...(txList.toList()..sort((a, b) => b.ts.compareTo(a.ts)))
              .map((tx) => _buildTxCard(tx, isToday: _calType == 'today')),

      ] else ...[
        // Member Hutang View
        Container(
          padding: const EdgeInsets.all(20),
          decoration: BoxDecoration(
            color: membersHutang.isEmpty
                ? AppColors.green.withOpacity(0.07)
                : AppColors.orange.withOpacity(0.07),
            border: Border.all(
              color: membersHutang.isEmpty
                  ? AppColors.green.withOpacity(0.25)
                  : AppColors.orange.withOpacity(0.25),
              width: 1.5,
            ),
            borderRadius: BorderRadius.circular(20),
          ),
          child: Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
            Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              const Text('Total Hutang Beredar',
                  style: TextStyle(fontSize: 12, color: AppColors.text3, fontWeight: FontWeight.w600)),
              const SizedBox(height: 4),
              TweenAnimationBuilder<double>(
                key: ValueKey(state.totalHutangAktif),
                tween: Tween(begin: 0, end: state.totalHutangAktif.toDouble()),
                duration: const Duration(milliseconds: 800),
                curve: Curves.easeOutCubic,
                builder: (_, v, __) => Text(
                  'Rp ${_rupiahD.format(v.toInt())}',
                  style: TextStyle(
                    fontSize: 22, fontWeight: FontWeight.w800, letterSpacing: -0.5,
                    color: membersHutang.isEmpty ? AppColors.green : AppColors.orange,
                  ),
                ),
              ),
            ])),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
              decoration: BoxDecoration(
                color: AppColors.surface,
                borderRadius: BorderRadius.circular(20),
                boxShadow: [BoxShadow(color: Colors.black.withOpacity(0.05), blurRadius: 4)],
              ),
              child: Text('${membersHutang.length} member',
                  style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w700, color: AppColors.text2)),
            ),
          ]),
        ),
        const SizedBox(height: 20),

        if (membersHutang.isEmpty)
          _buildEmptyState('Semua member sudah lunas', icon: '✨', sub: 'Tidak ada hutang yang beredar')
        else
          ...membersHutang.map((m) {
            final mHutangs = state.hutangList.where((h) => h.memberId == m.id && !h.lunas).toList();
            return Container(
              margin: const EdgeInsets.only(bottom: 12),
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                color: AppColors.surface,
                borderRadius: BorderRadius.circular(16),
                border: Border(
                  left: const BorderSide(color: AppColors.orange, width: 4),
                  top: BorderSide(color: AppColors.orange.withOpacity(0.2)),
                  right: BorderSide(color: AppColors.orange.withOpacity(0.2)),
                  bottom: BorderSide(color: AppColors.orange.withOpacity(0.2)),
                ),
                boxShadow: [BoxShadow(color: AppColors.orange.withOpacity(0.04), blurRadius: 8, offset: const Offset(0, 2))],
              ),
              child: Row(children: [
                CircleAvatar(
                  radius: 22,
                  backgroundColor: AppColors.orange.withOpacity(0.15),
                  child: Text(m.nama[0].toUpperCase(),
                      style: const TextStyle(color: AppColors.orange, fontWeight: FontWeight.w800, fontSize: 16)),
                ),
                const SizedBox(width: 14),
                Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text(m.nama, style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 15)),
                  const SizedBox(height: 2),
                  Row(children: [
                    const Icon(Icons.receipt_long_rounded, size: 12, color: AppColors.text3),
                    const SizedBox(width: 4),
                    Text('${mHutangs.length} nota', style: const TextStyle(fontSize: 12, color: AppColors.text3)),
                    if (m.noHp.isNotEmpty) ...[
                      const SizedBox(width: 8),
                      const Icon(Icons.phone_rounded, size: 12, color: AppColors.text3),
                      const SizedBox(width: 4),
                      Text(m.noHp, style: const TextStyle(fontSize: 12, color: AppColors.text3)),
                    ],
                  ]),
                ])),
                Text('Rp ${_rupiahD.format(m.totalHutang)}',
                    style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 14, color: AppColors.orange)),
              ]),
            );
          }),
      ],
    ]);
  }

  // ===========================================================================
  // SHARED COMPONENTS
  // ===========================================================================

  /// Timeline-style transaction card
  Widget _buildTxCard(TransaksiModel tx, {required bool isToday}) {
    final jam = isToday
        ? DateFormat('HH:mm').format(tx.dateTime)
        : DateFormat('d MMM HH:mm', 'id_ID').format(tx.dateTime);
    final isHutang = tx.isBayarSebagian;
    final metodeFirst = tx.metodeBayar.split(',').first.trim();
    final metodeEmoji = metodeFirst == 'tunai' ? '💵'
        : metodeFirst == 'transfer' ? '🏦'
        : '📝';

    return Container(
      margin: const EdgeInsets.only(bottom: 10),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(14),
        border: Border(
          left: BorderSide(color: isHutang ? AppColors.orange : AppColors.green, width: 4),
          top: BorderSide(color: AppColors.border.withOpacity(0.4)),
          right: BorderSide(color: AppColors.border.withOpacity(0.4)),
          bottom: BorderSide(color: AppColors.border.withOpacity(0.4)),
        ),
        boxShadow: [BoxShadow(color: Colors.black.withOpacity(0.02), blurRadius: 4, offset: const Offset(0, 2))],
      ),
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Row(children: [
          // Time + method column
          Column(mainAxisAlignment: MainAxisAlignment.center, children: [
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 5),
              decoration: BoxDecoration(
                color: isHutang ? AppColors.orange.withOpacity(0.1) : AppColors.primary.withOpacity(0.08),
                borderRadius: BorderRadius.circular(8),
              ),
              child: Text(jam, style: TextStyle(
                fontSize: 11, fontWeight: FontWeight.w800,
                color: isHutang ? AppColors.orange : AppColors.primary,
              )),
            ),
            const SizedBox(height: 5),
            Text(metodeEmoji, style: const TextStyle(fontSize: 13)),
          ]),
          const SizedBox(width: 12),
          // Main info
          Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(tx.namaUser,
                style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 14),
                overflow: TextOverflow.ellipsis),
            const SizedBox(height: 3),
            Row(children: [
              Text('${tx.items.length} item', style: const TextStyle(fontSize: 11, color: AppColors.text3)),
              if (tx.namaMember.isNotEmpty) ...[
                const SizedBox(width: 6),
                Flexible(
                  child: Text('• 👤 ${tx.namaMember}',
                      style: const TextStyle(fontSize: 11, color: AppColors.primary, fontWeight: FontWeight.w600),
                      overflow: TextOverflow.ellipsis),
                ),
              ],
            ]),
            if (isHutang) ...[
              const SizedBox(height: 5),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
                decoration: BoxDecoration(
                  color: AppColors.orange.withOpacity(0.1),
                  borderRadius: BorderRadius.circular(6),
                ),
                child: const Text('Bayar Sebagian',
                    style: TextStyle(fontSize: 9, fontWeight: FontWeight.w800, color: AppColors.orange)),
              ),
            ],
          ])),
          const SizedBox(width: 10),
          // Amount
          Column(crossAxisAlignment: CrossAxisAlignment.end, children: [
            Text('Rp ${_rupiahD.format(tx.total)}',
                style: TextStyle(fontWeight: FontWeight.w800, fontSize: 14,
                    color: isHutang ? AppColors.orange : AppColors.primaryDark)),
            if (isHutang)
              Text('Bayar: Rp ${_rupiahD.format(tx.dibayar)}',
                  style: const TextStyle(fontSize: 10, color: AppColors.text3)),
          ]),
        ]),
      ),
    );
  }

  /// Bar chart pendapatan — interaktif, tap bar untuk detail
  Widget _buildRevenueChart(List<TransaksiModel> txList) {
    final showForRange = _calType == 'range' && _rangeStart != null && _rangeEnd != null
        && !_rangeEnd!.isAtSameMomentAs(_rangeStart!);
    if (_calType == 'today') return const SizedBox.shrink();
    if (_calType == 'range' && !showForRange) return const SizedBox.shrink();

    final List<_BarData> bars = [];
    // Map label → tx count (for selected bar detail)
    final Map<String, int> txCountMap = {};

    if (_calType == 'week') {
      final now = DateTime.now();
      final monday = now.subtract(Duration(days: now.weekday - 1));
      const dayLabels = ['Sen', 'Sel', 'Rab', 'Kam', 'Jum', 'Sab', 'Min'];
      for (int d = 0; d < 7; d++) {
        final day = DateTime(monday.year, monday.month, monday.day + d);
        final ds = _toDs(day.millisecondsSinceEpoch);
        final dayTx = txList.where((t) => _toDs(t.ts) == ds).toList();
        bars.add(_BarData(dayLabels[d], dayTx.fold(0, (s, t) => s + t.dibayar)));
        txCountMap[dayLabels[d]] = dayTx.length;
      }
    } else if (_calType == 'month') {
      final Map<int, int> byDay = {};
      final Map<int, int> countByDay = {};
      for (final tx in txList) {
        final d = DateTime.fromMillisecondsSinceEpoch(tx.ts).day;
        byDay[d] = (byDay[d] ?? 0) + tx.dibayar;
        countByDay[d] = (countByDay[d] ?? 0) + 1;
      }
      final daysInMonth = DateTime(_calYear, _calMonth + 1, 0).day;
      for (int d = 1; d <= daysInMonth; d++) {
        bars.add(_BarData('$d', byDay[d] ?? 0));
        txCountMap['$d'] = countByDay[d] ?? 0;
      }
    } else if (_calType == 'year') {
      final Map<int, int> byMonth = {};
      final Map<int, int> countByMonth = {};
      for (final tx in txList) {
        final m = DateTime.fromMillisecondsSinceEpoch(tx.ts).month;
        byMonth[m] = (byMonth[m] ?? 0) + tx.dibayar;
        countByMonth[m] = (countByMonth[m] ?? 0) + 1;
      }
      for (int m = 1; m <= 12; m++) {
        bars.add(_BarData(_bulan[m - 1], byMonth[m] ?? 0));
        txCountMap[_bulan[m - 1]] = countByMonth[m] ?? 0;
      }
    } else if (showForRange) {
      final days = _rangeEnd!.difference(_rangeStart!).inDays + 1;
      final Map<String, int> byDay = {};
      final Map<String, int> countByDay = {};
      for (final tx in txList) {
        final ds = _toDs(tx.ts);
        byDay[ds] = (byDay[ds] ?? 0) + tx.dibayar;
        countByDay[ds] = (countByDay[ds] ?? 0) + 1;
      }
      for (int d = 0; d < days; d++) {
        final day = _rangeStart!.add(Duration(days: d));
        final ds = _toDs(day.millisecondsSinceEpoch);
        final label = days <= 14
            ? '${day.day}/${day.month}'
            : (d % 7 == 0 ? '${day.day}/${day.month}' : '·');
        bars.add(_BarData(label, byDay[ds] ?? 0));
        txCountMap[label] = (txCountMap[label] ?? 0) + (countByDay[ds] ?? 0);
      }
    }

    if (bars.isEmpty || bars.every((b) => b.value == 0)) return const SizedBox.shrink();

    final maxVal = bars.map((b) => b.value).reduce((a, b) => a > b ? a : b);
    const maxBarH = 100.0;
    final isNarrow = bars.length > 20;
    final barWidth = isNarrow ? 14.0 : (bars.length > 12 ? 20.0 : 30.0);
    final hPad = isNarrow ? 2.0 : 3.5;

    final selBar = _selectedBarIndex >= 0 && _selectedBarIndex < bars.length
        ? bars[_selectedBarIndex]
        : null;
    final selCount = selBar != null ? (txCountMap[selBar.label] ?? 0) : 0;

    // Stats
    final activeBars = bars.where((b) => b.value > 0);
    final avgActive = activeBars.isEmpty
        ? 0
        : activeBars.fold(0, (s, b) => s + b.value) ~/ activeBars.length;

    return Container(
      key: ValueKey('chart-$_calType-$_calYear-$_calMonth-${_rangeStart?.millisecondsSinceEpoch}'),
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: AppColors.border.withOpacity(0.5)),
        boxShadow: [BoxShadow(color: Colors.black.withOpacity(0.02), blurRadius: 6, offset: const Offset(0, 2))],
      ),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        // ── Header ──────────────────────────────────────────────────────────
        Row(children: [
          Container(width: 3, height: 16,
              decoration: BoxDecoration(color: AppColors.primary, borderRadius: BorderRadius.circular(2))),
          const SizedBox(width: 8),
          const Text('Grafik Pendapatan', style: TextStyle(fontSize: 14, fontWeight: FontWeight.w800)),
          const Spacer(),
          Text(_periodLabel(),
              style: const TextStyle(fontSize: 11, color: AppColors.text3, fontWeight: FontWeight.w600)),
        ]),
        const SizedBox(height: 10),

        // ── Quick stats row ──────────────────────────────────────────────────
        Row(children: [
          _MiniStat(label: 'Tertinggi', value: _fmtK(maxVal), color: AppColors.accent),
          const SizedBox(width: 8),
          _MiniStat(label: 'Rata-rata', value: _fmtK(avgActive), color: AppColors.primary),
          const SizedBox(width: 8),
          _MiniStat(label: 'Aktif', value: '${activeBars.length}/${bars.length}', color: AppColors.green),
        ]),

        // ── Selected bar detail ──────────────────────────────────────────────
        AnimatedSize(
          duration: const Duration(milliseconds: 200),
          curve: Curves.easeOut,
          child: selBar != null
              ? Padding(
                  padding: const EdgeInsets.only(top: 12),
                  child: Container(
                    padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 9),
                    decoration: BoxDecoration(
                      color: AppColors.accent.withOpacity(0.07),
                      borderRadius: BorderRadius.circular(10),
                      border: Border.all(color: AppColors.accent.withOpacity(0.25)),
                    ),
                    child: Row(children: [
                      const Icon(Icons.touch_app_rounded, size: 13, color: AppColors.accent),
                      const SizedBox(width: 8),
                      Expanded(child: RichText(text: TextSpan(
                        style: const TextStyle(fontSize: 12, color: AppColors.text),
                        children: [
                          TextSpan(text: selBar.label,
                              style: const TextStyle(fontWeight: FontWeight.w800, color: AppColors.accent)),
                          const TextSpan(text: '  ·  '),
                          TextSpan(text: 'Rp ${_rupiahD.format(selBar.value)}',
                              style: const TextStyle(fontWeight: FontWeight.w700)),
                          if (selCount > 0)
                            TextSpan(text: '  ·  $selCount transaksi',
                                style: const TextStyle(color: AppColors.text3)),
                        ],
                      ))),
                      GestureDetector(
                        onTap: () => setState(() => _selectedBarIndex = -1),
                        child: const Icon(Icons.close, size: 14, color: AppColors.text3),
                      ),
                    ]),
                  ),
                )
              : Padding(
                  padding: const EdgeInsets.only(top: 8),
                  child: Text('Tap bar untuk detail',
                      style: const TextStyle(fontSize: 10, color: AppColors.text3)),
                ),
        ),
        const SizedBox(height: 14),

        // ── Chart ────────────────────────────────────────────────────────────
        SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: bars.asMap().entries.map((entry) {
              final idx = entry.key;
              final b = entry.value;
              final isSelected = idx == _selectedBarIndex;
              final isMax = b.value == maxVal && b.value > 0 && !isSelected;
              final targetH = maxVal > 0 ? (b.value / maxVal) * maxBarH : 0.0;

              return GestureDetector(
                onTap: () => setState(() =>
                    _selectedBarIndex = isSelected ? -1 : idx),
                child: Padding(
                  padding: EdgeInsets.symmetric(horizontal: hPad),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.center,
                    children: [
                      // Value label above bar
                      SizedBox(
                        height: 18,
                        child: isSelected
                            ? Text(_fmtK(b.value),
                                style: const TextStyle(fontSize: 9, fontWeight: FontWeight.w800, color: AppColors.accent))
                            : isMax
                                ? Text(_fmtK(b.value),
                                    style: const TextStyle(fontSize: 9, fontWeight: FontWeight.w700, color: AppColors.primary))
                                : null,
                      ),
                      // Bar
                      TweenAnimationBuilder<double>(
                        key: ValueKey('bar-$idx-$_calType-$_calYear-$_calMonth'),
                        tween: Tween(begin: 0, end: targetH),
                        duration: Duration(milliseconds: 400 + (idx * 12).clamp(0, 250)),
                        curve: Curves.easeOutCubic,
                        builder: (_, v, __) => AnimatedContainer(
                          duration: const Duration(milliseconds: 180),
                          width: barWidth,
                          height: v < 2 ? (b.value > 0 ? 3.0 : 2.0) : v,
                          decoration: BoxDecoration(
                            gradient: LinearGradient(
                              begin: Alignment.bottomCenter,
                              end: Alignment.topCenter,
                              colors: isSelected
                                  ? [AppColors.accent, const Color(0xFFf7c948)]
                                  : isMax
                                      ? [AppColors.primaryLight, AppColors.primary.withOpacity(0.6)]
                                      : b.value > 0
                                          ? [AppColors.primary, AppColors.primaryLight]
                                          : [AppColors.border, AppColors.border],
                            ),
                            borderRadius: BorderRadius.circular(5),
                            boxShadow: isSelected
                                ? [BoxShadow(color: AppColors.accent.withOpacity(0.35), blurRadius: 8, offset: const Offset(0, 3))]
                                : [],
                          ),
                        ),
                      ),
                      const SizedBox(height: 5),
                      SizedBox(
                        width: barWidth + 4,
                        child: Text(
                          b.label,
                          textAlign: TextAlign.center,
                          style: TextStyle(
                            fontSize: isNarrow ? 7 : 9,
                            color: isSelected
                                ? AppColors.accent
                                : isMax ? AppColors.primary : AppColors.text3,
                            fontWeight: isSelected || isMax ? FontWeight.w800 : FontWeight.w500,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              );
            }).toList(),
          ),
        ),
      ]),
    );
  }

  Widget _buildSectionTitle(String title, {String? trailing, bool trailingIsLabel = false, VoidCallback? onTrailingTap}) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        Row(children: [
          Container(width: 3, height: 18,
              decoration: BoxDecoration(color: AppColors.primary, borderRadius: BorderRadius.circular(2))),
          const SizedBox(width: 10),
          Text(title, style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w800, color: AppColors.text)),
        ]),
        if (trailing != null)
          GestureDetector(
            onTap: onTrailingTap,
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
              decoration: trailingIsLabel
                  ? null
                  : BoxDecoration(
                      color: AppColors.primaryLight.withOpacity(0.1),
                      borderRadius: BorderRadius.circular(20),
                      border: Border.all(color: AppColors.primary.withOpacity(0.2)),
                    ),
              child: Text(trailing, style: TextStyle(
                fontSize: 12, fontWeight: FontWeight.w600,
                color: trailingIsLabel ? AppColors.text3 : AppColors.primary,
              )),
            ),
          ),
      ],
    );
  }

  Widget _buildEmptyState(String msg, {String icon = '📋', String? sub}) {
    return Container(
      width: double.infinity,
      margin: const EdgeInsets.symmetric(vertical: 8),
      padding: const EdgeInsets.symmetric(vertical: 36, horizontal: 20),
      decoration: BoxDecoration(
        color: AppColors.surface2.withOpacity(0.5),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: AppColors.border.withOpacity(0.6)),
      ),
      child: Column(children: [
        Text(icon, style: const TextStyle(fontSize: 48)),
        const SizedBox(height: 12),
        Text(msg, style: const TextStyle(fontSize: 14, color: AppColors.text2, fontWeight: FontWeight.w600),
            textAlign: TextAlign.center),
        if (sub != null) ...[
          const SizedBox(height: 4),
          Text(sub, style: const TextStyle(fontSize: 12, color: AppColors.text3), textAlign: TextAlign.center),
        ],
      ]),
    );
  }

  Widget _buildDateFilter() {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: AppColors.surface,
        border: Border.all(color: AppColors.border.withOpacity(0.5)),
        borderRadius: BorderRadius.circular(20),
        boxShadow: [BoxShadow(color: Colors.black.withOpacity(0.02), blurRadius: 6, offset: const Offset(0, 2))],
      ),
      child: Column(children: [
        Container(
          padding: const EdgeInsets.all(4),
          decoration: BoxDecoration(color: AppColors.surface2, borderRadius: BorderRadius.circular(12)),
          child: Row(children: [
            for (final t in [['today','Hari'],['week','Minggu'],['month','Bulan'],['year','Tahun'],['range','📅']])
              Expanded(child: GestureDetector(
                onTap: () => setState(() { _calType = t[0]; _selectedBarIndex = -1; }),
                child: AnimatedContainer(
                  duration: const Duration(milliseconds: 200),
                  padding: const EdgeInsets.symmetric(vertical: 8),
                  decoration: BoxDecoration(
                    color: _calType == t[0] ? AppColors.surface : Colors.transparent,
                    borderRadius: BorderRadius.circular(8),
                    boxShadow: _calType == t[0] ? [const BoxShadow(color: Colors.black12, blurRadius: 2, offset: Offset(0, 1))] : [],
                  ),
                  child: Center(child: Text(t[1], textAlign: TextAlign.center,
                      style: TextStyle(fontSize: 11, fontWeight: _calType == t[0] ? FontWeight.w700 : FontWeight.w600,
                          color: _calType == t[0] ? AppColors.primary : AppColors.text2))),
                ),
              )),
          ]),
        ),

        if (_calType == 'month') ...[
          const SizedBox(height: 16),
          Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
            IconButton(onPressed: () => setState(() => _calYear--), icon: const Icon(Icons.chevron_left_rounded, color: AppColors.text2)),
            Text('$_calYear', style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 16)),
            IconButton(onPressed: () => setState(() => _calYear++), icon: const Icon(Icons.chevron_right_rounded, color: AppColors.text2)),
          ]),
          const SizedBox(height: 8),
          GridView.count(
            crossAxisCount: 4, shrinkWrap: true, physics: const NeverScrollableScrollPhysics(),
            mainAxisSpacing: 8, crossAxisSpacing: 8, childAspectRatio: 1.6,
            children: List.generate(12, (i) {
              final active = i + 1 == _calMonth;
              return GestureDetector(
                onTap: () => setState(() => _calMonth = i + 1),
                child: AnimatedContainer(
                  duration: const Duration(milliseconds: 150),
                  decoration: BoxDecoration(
                    color: active ? AppColors.primary : AppColors.surface2,
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: Center(child: Text(_bulan[i], style: TextStyle(fontSize: 12, fontWeight: FontWeight.w700, color: active ? Colors.white : AppColors.text2))),
                ),
              );
            }),
          ),
        ],

        if (_calType == 'year') ...[
          const SizedBox(height: 16),
          Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
            IconButton(onPressed: () => setState(() => _calYear -= 8), icon: const Icon(Icons.chevron_left_rounded, color: AppColors.text2)),
            Text('$_calYear', style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 16)),
            IconButton(onPressed: () => setState(() => _calYear += 8), icon: const Icon(Icons.chevron_right_rounded, color: AppColors.text2)),
          ]),
          const SizedBox(height: 8),
          GridView.count(
            crossAxisCount: 4, shrinkWrap: true, physics: const NeverScrollableScrollPhysics(),
            mainAxisSpacing: 8, crossAxisSpacing: 8, childAspectRatio: 1.6,
            children: List.generate(8, (i) {
              final y = (_calYear ~/ 8) * 8 + i;
              final active = y == _calYear;
              return GestureDetector(
                onTap: () => setState(() => _calYear = y),
                child: AnimatedContainer(
                  duration: const Duration(milliseconds: 150),
                  decoration: BoxDecoration(
                    color: active ? AppColors.primary : AppColors.surface2,
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: Center(child: Text('$y', style: TextStyle(fontSize: 12, fontWeight: FontWeight.w700, color: active ? Colors.white : AppColors.text2))),
                ),
              );
            }),
          ),
        ],

        if (_calType == 'range') ...[
          const SizedBox(height: 16),
          const Align(alignment: Alignment.centerLeft,
              child: Text('Pilih rentang tanggal:', style: TextStyle(fontSize: 12, fontWeight: FontWeight.w600, color: AppColors.text2))),
          const SizedBox(height: 10),
          Row(children: [
            Expanded(child: GestureDetector(
              onTap: () async {
                final picked = await showDatePicker(
                  context: context,
                  initialDate: _rangeStart ?? DateTime.now(),
                  firstDate: DateTime(2020), lastDate: DateTime.now(),
                );
                if (picked != null) setState(() {
                  _rangeStart = picked;
                  if (_rangeEnd != null && _rangeEnd!.isBefore(picked)) _rangeEnd = null;
                });
              },
              child: AnimatedContainer(
                duration: const Duration(milliseconds: 200),
                padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 12),
                decoration: BoxDecoration(
                  color: _rangeStart != null ? AppColors.primaryLight.withOpacity(0.1) : AppColors.surface2,
                  border: Border.all(color: _rangeStart != null ? AppColors.primary : AppColors.border, width: 1.5),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Row(children: [
                  Icon(Icons.calendar_today_rounded, size: 14, color: _rangeStart != null ? AppColors.primary : AppColors.text3),
                  const SizedBox(width: 8),
                  Expanded(child: Text(
                    _rangeStart != null ? DateFormat('d MMM yyyy', 'id_ID').format(_rangeStart!) : 'Mulai',
                    style: TextStyle(fontSize: 13, fontWeight: FontWeight.w600,
                        color: _rangeStart != null ? AppColors.primary : AppColors.text3),
                  )),
                ]),
              ),
            )),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 8),
              child: Text('→', style: TextStyle(fontSize: 18, color: AppColors.text3, fontWeight: FontWeight.w700)),
            ),
            Expanded(child: GestureDetector(
              onTap: () async {
                final picked = await showDatePicker(
                  context: context,
                  initialDate: _rangeEnd ?? (_rangeStart ?? DateTime.now()),
                  firstDate: _rangeStart ?? DateTime(2020), lastDate: DateTime.now(),
                );
                if (picked != null) setState(() => _rangeEnd = picked);
              },
              child: AnimatedContainer(
                duration: const Duration(milliseconds: 200),
                padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 12),
                decoration: BoxDecoration(
                  color: _rangeEnd != null ? AppColors.primaryLight.withOpacity(0.1) : AppColors.surface2,
                  border: Border.all(color: _rangeEnd != null ? AppColors.primary : AppColors.border, width: 1.5),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Row(children: [
                  Icon(Icons.calendar_today_rounded, size: 14, color: _rangeEnd != null ? AppColors.primary : AppColors.text3),
                  const SizedBox(width: 8),
                  Expanded(child: Text(
                    _rangeEnd != null ? DateFormat('d MMM yyyy', 'id_ID').format(_rangeEnd!) : 'Selesai',
                    style: TextStyle(fontSize: 13, fontWeight: FontWeight.w600,
                        color: _rangeEnd != null ? AppColors.primary : AppColors.text3),
                  )),
                ]),
              ),
            )),
          ]),
          if (_rangeStart != null && _rangeEnd != null) ...[
            const SizedBox(height: 10),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
              decoration: BoxDecoration(
                color: AppColors.green.withOpacity(0.08),
                borderRadius: BorderRadius.circular(10),
              ),
              child: Row(children: [
                const Icon(Icons.check_circle_outline, size: 14, color: AppColors.green),
                const SizedBox(width: 8),
                Expanded(child: Text(
                  '${DateFormat('d MMM yyyy', 'id_ID').format(_rangeStart!)} — ${DateFormat('d MMM yyyy', 'id_ID').format(_rangeEnd!)}',
                  style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w600, color: AppColors.green),
                )),
                GestureDetector(
                  onTap: () => setState(() { _rangeStart = null; _rangeEnd = null; }),
                  child: const Icon(Icons.close, size: 14, color: AppColors.text3),
                ),
              ]),
            ),
          ] else ...[
            const SizedBox(height: 8),
            const Text('Pilih tanggal Mulai dan Selesai untuk filter data.',
                style: TextStyle(fontSize: 11, color: AppColors.text3)),
          ],
        ],
      ]),
    );
  }

  void _navigateToGudangRiwayat(BuildContext context) {
    Navigator.of(context).push(MaterialPageRoute(builder: (_) => const GudangScreen(initialTab: 1)));
  }

  String _periodLabel() {
    switch (_calType) {
      case 'today':  return 'Hari Ini';
      case 'week':
        final now = DateTime.now();
        final mon = now.subtract(Duration(days: now.weekday - 1));
        final sun = mon.add(const Duration(days: 6));
        return '${DateFormat('d MMM', 'id_ID').format(mon)} – ${DateFormat('d MMM', 'id_ID').format(sun)}';
      case 'month':  return '${_bulan[_calMonth - 1]} $_calYear';
      case 'year':   return '$_calYear';
      case 'range':
        if (_rangeStart != null && _rangeEnd != null) {
          final f = DateFormat('d MMM', 'id_ID');
          return '${f.format(_rangeStart!)} – ${f.format(_rangeEnd!)}';
        }
        return 'Rentang';
      default: return '';
    }
  }

  void _showMemberHutangSheet(BuildContext context, AppState state) {
    final membersHutang = state.members.where((m) => m.totalHutang > 0).toList()
      ..sort((a, b) => b.totalHutang.compareTo(a.totalHutang));
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: AppColors.surface,
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(24))),
      builder: (_) => DraggableScrollableSheet(
        initialChildSize: 0.6,
        minChildSize: 0.4,
        maxChildSize: 0.9,
        expand: false,
        builder: (_, sc) => Padding(
          padding: const EdgeInsets.fromLTRB(24, 16, 24, 24),
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            const SheetHandle(),
            const SizedBox(height: 8),
            Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
              const Text('💸 Member Berhutang',
                  style: TextStyle(fontSize: 18, fontWeight: FontWeight.w800)),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                decoration: BoxDecoration(
                  color: AppColors.orange.withOpacity(0.1),
                  borderRadius: BorderRadius.circular(20),
                  border: Border.all(color: AppColors.orange.withOpacity(0.3)),
                ),
                child: Text('Total: Rp ${_rupiahD.format(state.totalHutangAktif)}',
                    style: const TextStyle(fontSize: 11, fontWeight: FontWeight.w700, color: AppColors.orange)),
              ),
            ]),
            const SizedBox(height: 16),
            Expanded(child: ListView.builder(
              controller: sc,
              itemCount: membersHutang.length,
              itemBuilder: (_, i) {
                final m = membersHutang[i];
                final mHutangs = state.hutangList.where((h) => h.memberId == m.id && !h.lunas).toList();
                return _DashMemberHutangCard(
                  member: m,
                  hutangs: mHutangs,
                  rupiahFmt: _rupiahD,
                );
              },
            )),
          ]),
        ),
      ),
    );
  }

  void _showAllMembersSheet(BuildContext context, AppState state) {
    final all = List<MemberModel>.from(state.members)
      ..sort((a, b) => a.nama.compareTo(b.nama));
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: AppColors.surface,
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(24))),
      builder: (_) => DraggableScrollableSheet(
        initialChildSize: 0.65,
        minChildSize: 0.4,
        maxChildSize: 0.92,
        expand: false,
        builder: (_, sc) => Padding(
          padding: const EdgeInsets.fromLTRB(24, 16, 24, 24),
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            const SheetHandle(),
            const SizedBox(height: 8),
            Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
              const Text('👥 Semua Member',
                  style: TextStyle(fontSize: 18, fontWeight: FontWeight.w800)),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                decoration: BoxDecoration(
                  color: const Color(0xFF3B7DD8).withOpacity(0.1),
                  borderRadius: BorderRadius.circular(20),
                  border: Border.all(color: const Color(0xFF3B7DD8).withOpacity(0.3)),
                ),
                child: Text('${all.length} terdaftar',
                    style: const TextStyle(fontSize: 11, fontWeight: FontWeight.w700, color: Color(0xFF3B7DD8))),
              ),
            ]),
            const SizedBox(height: 16),
            Expanded(child: ListView.builder(
              controller: sc,
              itemCount: all.length,
              itemBuilder: (_, i) {
                final m = all[i];
                final hutang = m.totalHutang;
                return Container(
                  margin: const EdgeInsets.only(bottom: 10),
                  padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
                  decoration: BoxDecoration(
                    color: AppColors.surface2.withOpacity(0.5),
                    border: Border.all(color: AppColors.border.withOpacity(0.5)),
                    borderRadius: BorderRadius.circular(14),
                  ),
                  child: Row(children: [
                    CircleAvatar(
                      radius: 20,
                      backgroundColor: const Color(0xFF3B7DD8).withOpacity(0.15),
                      child: Text(m.nama[0].toUpperCase(),
                          style: const TextStyle(color: Color(0xFF3B7DD8), fontWeight: FontWeight.w800, fontSize: 15)),
                    ),
                    const SizedBox(width: 12),
                    Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      Text(m.nama, style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 14)),
                      if (m.noHp.isNotEmpty)
                        Text(m.noHp, style: const TextStyle(fontSize: 11, color: AppColors.text3)),
                    ])),
                    if (hutang > 0)
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                        decoration: BoxDecoration(
                          color: AppColors.orange.withOpacity(0.1),
                          borderRadius: BorderRadius.circular(8),
                        ),
                        child: Text('Rp ${_rupiahD.format(hutang)}',
                            style: const TextStyle(fontSize: 11, fontWeight: FontWeight.w700, color: AppColors.orange)),
                      )
                    else
                      const Icon(Icons.check_circle_outline, size: 18, color: AppColors.green),
                  ]),
                );
              },
            )),
          ]),
        ),
      ),
    );
  }

  void _showLowSheet(BuildContext context, AppState state) {
    showModalBottomSheet(
      context: context,
      backgroundColor: AppColors.surface,
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(24))),
      builder: (_) => Padding(
        padding: const EdgeInsets.all(24),
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          const SheetHandle(),
          const Align(alignment: Alignment.centerLeft,
              child: Text('⚠️ Perlu Restock', style: TextStyle(fontSize: 20, fontWeight: FontWeight.w800))),
          const SizedBox(height: 16),
          Flexible(child: ListView(shrinkWrap: true, children: state.lowItems.map((item) => Container(
            margin: const EdgeInsets.only(bottom: 10),
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              color: item.qty <= 0 ? AppColors.red.withOpacity(0.05) : AppColors.orange.withOpacity(0.05),
              border: Border.all(color: item.qty <= 0 ? AppColors.red.withOpacity(0.3) : AppColors.orange.withOpacity(0.3), width: 1.5),
              borderRadius: BorderRadius.circular(16),
            ),
            child: Row(children: [
              Text(item.emoji, style: const TextStyle(fontSize: 24)),
              const SizedBox(width: 12),
              Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(item.nama, style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 14)),
                Text('Min: ${item.min} ${item.unit}', style: const TextStyle(fontSize: 12, color: AppColors.text3)),
              ])),
              StokBadge(qty: item.qty, min: item.min, unit: item.unit,
                  isiPerBesar: item.isiPerBesar, unitBesar: item.unitBesar),
            ]),
          )).toList())),
          const SizedBox(height: 24),
          PrimaryButton(label: 'Tutup', onTap: () => Navigator.pop(context), color: AppColors.text2),
        ]),
      ),
    );
  }
}

// ── Dashboard Member Hutang Card (expandable) ─────────────────────────────────

class _DashMemberHutangCard extends StatefulWidget {
  final MemberModel member;
  final List<HutangModel> hutangs;
  final NumberFormat rupiahFmt;
  const _DashMemberHutangCard({required this.member, required this.hutangs, required this.rupiahFmt});

  @override
  State<_DashMemberHutangCard> createState() => _DashMemberHutangCardState();
}

class _DashMemberHutangCardState extends State<_DashMemberHutangCard> {
  bool _expanded = false;

  @override
  Widget build(BuildContext context) {
    final m = widget.member;
    final hutangs = widget.hutangs;
    final fmt = widget.rupiahFmt;

    return Container(
      margin: const EdgeInsets.only(bottom: 10),
      decoration: BoxDecoration(
        color: AppColors.orange.withOpacity(0.04),
        border: Border.all(color: AppColors.orange.withOpacity(0.25), width: 1.5),
        borderRadius: BorderRadius.circular(14),
      ),
      child: Column(children: [
        // Header row — tap to expand
        GestureDetector(
          onTap: () => setState(() => _expanded = !_expanded),
          behavior: HitTestBehavior.opaque,
          child: Padding(
            padding: const EdgeInsets.all(14),
            child: Row(children: [
              CircleAvatar(
                radius: 20,
                backgroundColor: AppColors.orange.withOpacity(0.15),
                child: Text(m.nama[0].toUpperCase(),
                    style: const TextStyle(color: AppColors.orange, fontWeight: FontWeight.w800, fontSize: 15)),
              ),
              const SizedBox(width: 12),
              Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(m.nama, style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 14)),
                const SizedBox(height: 2),
                Text('${hutangs.length} nota${m.noHp.isNotEmpty ? ' · ${m.noHp}' : ''}',
                    style: const TextStyle(fontSize: 11, color: AppColors.text3)),
              ])),
              Text('Rp ${fmt.format(m.totalHutang)}',
                  style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 13, color: AppColors.orange)),
              const SizedBox(width: 6),
              Icon(_expanded ? Icons.keyboard_arrow_up : Icons.keyboard_arrow_down,
                  size: 18, color: AppColors.orange.withOpacity(0.6)),
            ]),
          ),
        ),
        // Expanded: list hutang
        if (_expanded) ...[
          Divider(height: 1, color: AppColors.orange.withOpacity(0.2)),
          Padding(
            padding: const EdgeInsets.fromLTRB(14, 10, 14, 14),
            child: Column(children: [
              ...hutangs.map((h) => Padding(
                padding: const EdgeInsets.only(bottom: 8),
                child: Row(children: [
                  const Icon(Icons.receipt_long_rounded, size: 14, color: AppColors.text3),
                  const SizedBox(width: 8),
                  Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Text(h.keterangan, style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w600)),
                    if (h.lunasBayar > 0)
                      Text('Terbayar: Rp ${fmt.format(h.lunasBayar)}',
                          style: const TextStyle(fontSize: 10, color: AppColors.green)),
                  ])),
                  Text('Rp ${fmt.format(h.sisaHutang)}',
                      style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w800, color: AppColors.orange)),
                ]),
              )),
            ]),
          ),
        ],
      ]),
    );
  }
}

// ── Stat Card ─────────────────────────────────────────────────────────────────

class _SumCard extends StatelessWidget {
  final IconData icon;
  final String label;
  final int numValue;
  final String sub;
  final bool warn;
  final Color? warnColor;
  final Color accentColor;
  final VoidCallback? onTap;

  const _SumCard({
    required this.icon,
    required this.label,
    required this.numValue,
    required this.sub,
    required this.accentColor,
    this.warn = false,
    this.warnColor,
    this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final c = warnColor ?? AppColors.red;
    final activeColor = warn ? c : accentColor;
    return Material(
      color: Colors.transparent,
      borderRadius: BorderRadius.circular(18),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(18),
        splashColor: activeColor.withOpacity(0.12),
        highlightColor: activeColor.withOpacity(0.06),
        child: Ink(
          decoration: BoxDecoration(
            color: warn ? c.withOpacity(0.04) : AppColors.surface,
            borderRadius: BorderRadius.circular(18),
            border: Border.all(color: warn ? c.withOpacity(0.3) : AppColors.border, width: 1.5),
            boxShadow: [
              BoxShadow(color: Colors.black.withOpacity(0.04), blurRadius: 8, offset: const Offset(0, 3)),
              BoxShadow(color: activeColor.withOpacity(0.06), blurRadius: 4, offset: const Offset(0, 1)),
            ],
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // Accent top bar
              Container(
                height: 5,
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    colors: [activeColor, activeColor.withOpacity(0.6)],
                  ),
                  borderRadius: const BorderRadius.vertical(top: Radius.circular(17)),
                ),
              ),
              Expanded(
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(14, 12, 14, 14),
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Row(children: [
                      Container(
                        padding: const EdgeInsets.all(4),
                        decoration: BoxDecoration(
                          color: activeColor.withOpacity(0.1),
                          borderRadius: BorderRadius.circular(6),
                        ),
                        child: Icon(icon, size: 14, color: activeColor),
                      ),
                      const SizedBox(width: 7),
                      Expanded(child: Text(label,
                          style: TextStyle(fontSize: 12, fontWeight: FontWeight.w700, color: warn ? c : AppColors.text2),
                          overflow: TextOverflow.ellipsis)),
                      if (onTap != null)
                        Icon(Icons.chevron_right_rounded, size: 16, color: activeColor.withOpacity(0.5)),
                    ]),
                    const Spacer(),
                    TweenAnimationBuilder<double>(
                      key: ValueKey(numValue),
                      tween: Tween(begin: 0, end: numValue.toDouble()),
                      duration: const Duration(milliseconds: 650),
                      curve: Curves.easeOutCubic,
                      builder: (_, v, __) => Text(
                        '${v.toInt()}',
                        style: TextStyle(
                            fontSize: 30, fontWeight: FontWeight.w800,
                            color: warn ? c : AppColors.text, letterSpacing: -0.5),
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(sub, style: TextStyle(fontSize: 11, color: warn ? c.withOpacity(0.7) : AppColors.text2, fontWeight: FontWeight.w500),
                        overflow: TextOverflow.ellipsis),
                  ]),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

// ── Glass Chip ────────────────────────────────────────────────────────────────

class _GlassChip extends StatelessWidget {
  final String icon;
  final String label;
  final Color? color;
  const _GlassChip({required this.icon, required this.label, this.color});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
      decoration: BoxDecoration(
        color: AppColors.primaryDark,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: Colors.white.withOpacity(0.25), width: 1),
      ),
      child: Row(mainAxisSize: MainAxisSize.min, children: [
        Text(icon, style: const TextStyle(fontSize: 13)),
        const SizedBox(width: 7),
        Text(label, style: const TextStyle(fontSize: 12, color: Colors.white, fontWeight: FontWeight.w800)),
      ]),
    );
  }
}

// ── Mini Stat Chip ────────────────────────────────────────────────────────────

class _MiniStat extends StatelessWidget {
  final String label;
  final String value;
  final Color color;
  const _MiniStat({required this.label, required this.value, required this.color});

  @override
  Widget build(BuildContext context) {
    return Expanded(
      child: Container(
        padding: const EdgeInsets.symmetric(vertical: 7, horizontal: 10),
        decoration: BoxDecoration(
          color: color.withOpacity(0.07),
          borderRadius: BorderRadius.circular(10),
          border: Border.all(color: color.withOpacity(0.2)),
        ),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(label, style: TextStyle(fontSize: 9, color: color, fontWeight: FontWeight.w600)),
          const SizedBox(height: 2),
          Text(value, style: TextStyle(fontSize: 13, fontWeight: FontWeight.w800, color: color)),
        ]),
      ),
    );
  }
}

// ── Laporan Sub-Tab ───────────────────────────────────────────────────────────

class _LapTab extends StatelessWidget {
  final String label;
  final bool active;
  final VoidCallback onTap;
  const _LapTab({required this.label, required this.active, required this.onTap});

  @override
  Widget build(BuildContext context) {
    return Expanded(
      child: GestureDetector(
        onTap: onTap,
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 200),
          padding: const EdgeInsets.symmetric(vertical: 12),
          decoration: BoxDecoration(
            color: active ? AppColors.primaryLight.withOpacity(0.1) : AppColors.surface,
            border: Border.all(
                color: active ? AppColors.primary : AppColors.border.withOpacity(0.5), width: 1.5),
            borderRadius: BorderRadius.circular(14),
          ),
          child: Center(child: Text(label, style: TextStyle(
              fontSize: 13, fontWeight: FontWeight.w700,
              color: active ? AppColors.primaryDark : AppColors.text2))),
        ),
      ),
    );
  }
}
