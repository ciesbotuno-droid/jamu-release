import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';
import '../services/app_state.dart';
import '../utils/theme.dart';
import '../widgets/shared_widgets.dart';
import 'dashboard_screen.dart';
import 'daftar_stok_screen.dart';
import 'gudang_screen.dart';
import 'kasir_screen.dart';
import 'member_screen.dart';
import 'pengaturan_screen.dart';
import 'login_screen.dart';

class MainScreen extends StatefulWidget {
  const MainScreen({super.key});

  @override
  State<MainScreen> createState() => _MainScreenState();
}

class _MainScreenState extends State<MainScreen> {
  int _currentIndex = 0;
  final GlobalKey<ScaffoldState> _scaffoldKey = GlobalKey<ScaffoldState>();

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      final state = context.read<AppState>();
      state.startListeners();
      if (state.role == 'karyawan') setState(() => _currentIndex = 0);
    });
  }

  /// Menu DINAMIS — react ke `gudangEnabled` toggle.
  /// IMPORTANT: jangan cache di `initState()` karena toggle bisa berubah runtime.
  /// Item dengan `dariGudang = true` TIDAK terpengaruh toggle ini — mereka tetap
  /// muncul di Toko karena sudah dipindah masuk ke koleksi `items`.
  List<_MenuItem> get _menus {
    final state = context.read<AppState>();
    if (state.role == 'owner') {
      final menus = <_MenuItem>[
        _MenuItem('pageDashboard', '📊', 'Dashboard'),
        _MenuItem('pageDaftar',    '📦', 'Daftar Stok'),
      ];
      if (state.gudangEnabled) {
        menus.add(_MenuItem('pageAmbil', '🏭', 'Gudang'));
      }
      menus.addAll([
        _MenuItem('pageKasir',     '🛒', 'Kasir'),
        _MenuItem('pageMember',    '👥', 'Member'),
        _MenuItem('pagePengaturan','⚙️', 'Pengaturan'),
      ]);
      return menus;
    }
    // Karyawan: build menu dari permissions + cek gudangEnabled
    final perms = state.currentPermissions;
    final menus = <_MenuItem>[];
    if (perms.contains('kasir'))  menus.add(_MenuItem('pageKasir',  '🛒', 'Kasir'));
    if (perms.contains('stok'))   menus.add(_MenuItem('pageDaftar', '📦', 'Stok'));
    if (perms.contains('gudang') && state.gudangEnabled) {
      menus.add(_MenuItem('pageAmbil',  '🏭', 'Gudang'));
    }
    menus.add(_MenuItem('pageMember',  '👥', 'Member'));
    return menus.isEmpty ? [_MenuItem('pageKasir', '🛒', 'Kasir')] : menus;
  }

  Widget _buildPage(int index, String role) {
    final menus = _menus;
    if (index < 0 || index >= menus.length) return const DashboardScreen();
    final id = menus[index].id;
    switch (id) {
      case 'pageDashboard':  return const DashboardScreen();
      case 'pageDaftar':     return const DaftarStokScreen();
      case 'pageAmbil':      return const GudangScreen();
      case 'pageKasir':      return const KasirScreen();
      case 'pageMember':     return const MemberScreen();
      case 'pagePengaturan': return const PengaturanScreen();
      default:               return const DashboardScreen();
    }
  }

  void _navigate(int idx) {
    setState(() => _currentIndex = idx);
    _scaffoldKey.currentState?.closeDrawer();
  }

  void _showExitDialog(BuildContext context) {
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        title: const Text('Keluar Aplikasi?', style: TextStyle(fontWeight: FontWeight.w800)),
        content: const Text('Yakin ingin keluar dari aplikasi?'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('Batal', style: TextStyle(fontWeight: FontWeight.w600)),
          ),
          TextButton(
            onPressed: () {
              Navigator.pop(ctx);
              SystemNavigator.pop(); // Tutup app secara bersih
            },
            child: const Text('Keluar', style: TextStyle(color: AppColors.red, fontWeight: FontWeight.w700)),
          ),
        ],
      ),
    );
  }

  void _logout() {
    final state = context.read<AppState>();
    state.stopListeners();
    state.logout();
    Navigator.of(context).pushReplacement(
      MaterialPageRoute(builder: (_) => const LoginScreen()),
    );
  }

  @override
  Widget build(BuildContext context) {
    final state = context.watch<AppState>();
    final role = state.role ?? 'karyawan';
    final menus = _menus;
    final safeIndex = menus.isEmpty ? 0 : _currentIndex.clamp(0, menus.length - 1);
    final lowCount = state.lowItems.length;
    final pageTitle = menus.isEmpty ? '' : menus[safeIndex].label;

    return PopScope(
      canPop: false, // Cegah pop langsung — handle manual
      onPopInvokedWithResult: (didPop, _) {
        if (didPop) return;
        // Jika drawer terbuka → tutup drawer dulu
        if (_scaffoldKey.currentState?.isDrawerOpen == true) {
          _scaffoldKey.currentState?.closeDrawer();
          return;
        }
        // Kalau bukan di index 0 → kembali ke halaman pertama
        if (_currentIndex != 0) {
          setState(() => _currentIndex = 0);
          return;
        }
        // Sudah di halaman utama → tanya keluar
        _showExitDialog(context);
      },
      child: Scaffold(
      key: _scaffoldKey,
      backgroundColor: AppColors.bg,
      appBar: AppBar(
        backgroundColor: AppColors.primary,
        elevation: 2,
        shadowColor: Colors.black.withOpacity(0.2),
        leading: IconButton(
          icon: const Icon(Icons.menu, color: Colors.white, size: 22),
          onPressed: () => _scaffoldKey.currentState?.openDrawer(),
        ),
        title: Text(pageTitle,
            style: const TextStyle(color: Colors.white, fontSize: 17, fontWeight: FontWeight.w700)),
        actions: [
          // Sync dot
          GestureDetector(
            onTap: state.streamError != null ? () => _showErrorSnack(context, state.streamError!) : null,
            child: Row(
              children: [
                if (state.isSyncing)
                  const Padding(
                    padding: EdgeInsets.only(right: 6),
                    child: Text('Menghubungkan...', style: TextStyle(fontSize: 10, color: AppColors.accent, fontWeight: FontWeight.bold)),
                  )
                else if (!state.isOnline)
                  const Padding(
                    padding: EdgeInsets.only(right: 6),
                    child: Text('Offline', style: TextStyle(fontSize: 10, color: AppColors.red, fontWeight: FontWeight.bold)),
                  ),
                Container(
                  width: 8, height: 8,
                  margin: const EdgeInsets.only(right: 4),
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: state.isSyncing
                        ? AppColors.accent
                        : !state.isOnline
                            ? AppColors.red
                            : const Color(0xFF4ade80),
                  ),
                ),
              ],
            ),
          ),
          // Low stock warning — Bug 4: now reads from gudang when enabled
          if (lowCount > 0)
            GestureDetector(
              onTap: () => _showLowStockSheet(context, state),
              child: Container(
                margin: const EdgeInsets.only(right: 12),
                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                decoration: BoxDecoration(
                  color: AppColors.accent, borderRadius: BorderRadius.circular(20)),
                child: Text('⚠️ $lowCount menipis',
                    style: const TextStyle(fontSize: 11, fontWeight: FontWeight.w700, color: Colors.black)),
              ),
            ),
        ],
      ),
      drawer: _buildDrawer(context, state, menus, safeIndex),
      body: Column(
        children: [
          if (!state.isOnline)
            GestureDetector(
              onTap: () => _showErrorSnack(context, state.streamError ?? 'Unknown'),
              child: Container(
                width: double.infinity,
                color: AppColors.red,
                padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
                child: const Text(
                  '⚠️ Tidak bisa konek ke Firebase. Tap untuk detail.',
                  style: TextStyle(color: Colors.white, fontSize: 11),
                  textAlign: TextAlign.center,
                ),
              ),
            ),
          Expanded(child: _buildPage(safeIndex, role)),
        ],
      ),
    ),   // closes child: Scaffold
  );     // closes PopScope
  }

  Widget _buildDrawer(BuildContext context, AppState state, List<_MenuItem> menus, int safeIndex) {
    return Drawer(
      backgroundColor: AppColors.primaryDark,
      child: SafeArea(
        child: Column(
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 20, 16, 16),
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                const Text('🌿 Inventori Jamu',
                    style: TextStyle(color: Colors.white, fontSize: 16, fontWeight: FontWeight.w800)),
                const SizedBox(height: 2),
                Text('Manajemen Stok Toko',
                    style: TextStyle(color: Colors.white.withOpacity(0.4), fontSize: 11)),
              ]),
            ),
            Divider(color: Colors.white.withOpacity(0.1)),
            Expanded(
              child: ListView.builder(
                padding: const EdgeInsets.all(8),
                itemCount: menus.length,
                itemBuilder: (_, i) {
                  final m = menus[i];
                  final active = i == safeIndex;
                  return InkWell(
                    onTap: () => _navigate(i),
                    borderRadius: BorderRadius.circular(10),
                    child: AnimatedContainer(
                      duration: const Duration(milliseconds: 150),
                      margin: const EdgeInsets.only(bottom: 2),
                      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 11),
                      decoration: BoxDecoration(
                        color: active ? AppColors.accent : Colors.transparent,
                        borderRadius: BorderRadius.circular(10),
                      ),
                      child: Row(children: [
                        Text(m.icon, style: const TextStyle(fontSize: 18)),
                        const SizedBox(width: 12),
                        Text(m.label,
                            style: TextStyle(
                              color: active ? Colors.black : Colors.white.withOpacity(0.7),
                              fontSize: 14,
                              fontWeight: active ? FontWeight.w700 : FontWeight.w500,
                            )),
                      ]),
                    ),
                  );
                },
              ),
            ),
            Divider(color: Colors.white.withOpacity(0.1)),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
              child: Row(children: [
                CircleAvatar(
                  radius: 18,
                  backgroundColor: AppColors.accent,
                  child: Text((state.user ?? '?')[0].toUpperCase(),
                      style: const TextStyle(color: Colors.black, fontWeight: FontWeight.w700)),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Text(state.user ?? '-',
                        style: const TextStyle(color: Colors.white, fontSize: 13, fontWeight: FontWeight.w600)),
                    Text(state.role == 'owner' ? 'Owner' : 'Karyawan',
                        style: TextStyle(color: Colors.white.withOpacity(0.45), fontSize: 11)),
                  ]),
                ),
                IconButton(
                  onPressed: _logout,
                  icon: const Icon(Icons.logout, color: Color(0x99ffffff), size: 20),
                ),
              ]),
            ),
          ],
        ),
      ),
    );
  }

  void _showErrorSnack(BuildContext context, String error) {
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(
      content: Text('⚠️ Firebase error: $error\n\nPastikan Firestore Security Rules mengizinkan baca/tulis.',
          style: const TextStyle(fontSize: 12)),
      backgroundColor: AppColors.red,
      duration: const Duration(seconds: 8),
      action: SnackBarAction(label: 'OK', textColor: Colors.white, onPressed: () {}),
    ));
  }

  void _showLowStockSheet(BuildContext context, AppState state) {
    showModalBottomSheet(
      context: context,
      backgroundColor: AppColors.surface,
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(20))),
      builder: (_) => _LowStockSheet(items: state.lowItems, isGudang: state.gudangEnabled),
    );
  }
}

class _LowStockSheet extends StatelessWidget {
  final List items;
  final bool isGudang;
  const _LowStockSheet({required this.items, required this.isGudang});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.fromLTRB(20, 20, 20, 36),
      constraints: BoxConstraints(maxHeight: MediaQuery.of(context).size.height * 0.8),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          const SheetHandle(),
          Align(
            alignment: Alignment.centerLeft,
            child: Text(
              isGudang ? '⚠️ Stok Gudang Menipis / Habis' : '⚠️ Stok Toko Menipis / Habis',
              style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w700),
            ),
          ),
          const SizedBox(height: 12),
          Flexible(
            child: ListView(
              shrinkWrap: true,
              children: items.map((item) {
                final c = item.statusClass;
                final borderColor = c == 'empty' ? AppColors.red : AppColors.orange;
                return Container(
                  margin: const EdgeInsets.only(bottom: 8),
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: c == 'empty' ? const Color(0xFFfff0f0) : const Color(0xFFfff8f0),
                    border: Border.all(color: borderColor, width: 1.5),
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: Row(children: [
                    Text(item.emoji, style: const TextStyle(fontSize: 22)),
                    const SizedBox(width: 10),
                    Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      Text(item.nama, style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 14)),
                      Text('Min: ${item.min} ${item.unit}',
                          style: const TextStyle(fontSize: 12, color: AppColors.text3)),
                    ])),
                    StokBadge(
                      qty: item.qty,
                      min: item.min,
                      unit: item.unit,
                      isiPerBesar: item.isiPerBesar,
                      unitBesar: item.unitBesar,
                    ),
                  ]),
                );
              }).toList(),
            ),
          ),
          const SizedBox(height: 16),
          PrimaryButton(label: 'Tutup', onTap: () => Navigator.pop(context), color: AppColors.text2),
        ],
      ),
    );
  }
}

class _MenuItem {
  final String id, icon, label;
  _MenuItem(this.id, this.icon, this.label);
}
