import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../services/app_state.dart';
import '../utils/theme.dart';
import 'main_screen.dart';

class LoginScreen extends StatefulWidget {
  const LoginScreen({super.key});

  @override
  State<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends State<LoginScreen> {
  String _loginRole = 'owner';
  String _pinBuf = '';
  String _error = '';
  String? _selectedKaryId;

  @override
  void initState() {
    super.initState();
    // Load only karyawan + config before login (lightweight)
    WidgetsBinding.instance.addPostFrameCallback((_) {
      context.read<AppState>().startPreLoginListeners();
    });
  }

  void _setRole(String r) {
    setState(() {
      _loginRole = r;
      _pinBuf = '';
      _error = '';
    });
  }

  void _pinInput(String d) {
    if (_pinBuf.length >= 4) return;
    setState(() => _pinBuf += d);
    if (_pinBuf.length == 4) {
      Future.delayed(const Duration(milliseconds: 180), _checkPin);
    }
  }

  void _pinDel() => setState(() {
        if (_pinBuf.isNotEmpty) _pinBuf = _pinBuf.substring(0, _pinBuf.length - 1);
      });

  void _checkPin() {
    final state = context.read<AppState>();
    if (_loginRole == 'owner') {
      if (_pinBuf == state.ownerPin) {
        _doLogin('owner', 'Owner');
      } else {
        _loginErr('PIN salah!');
      }
    } else {
      if (_selectedKaryId == null) {
        _loginErr('Pilih nama dulu!');
        return;
      }
      final k = state.karys.firstWhere((x) => x.id == _selectedKaryId,
          orElse: () => throw Exception());
      if (_pinBuf == k.pin) {
        _doLogin('karyawan', k.nama, karyawanId: k.id);
      } else {
        _loginErr('PIN salah!');
      }
    }
    setState(() => _pinBuf = '');
  }

  void _loginErr(String msg) {
    setState(() {
      _error = msg;
      _pinBuf = '';
    });
    Future.delayed(const Duration(seconds: 2), () {
      if (mounted) setState(() => _error = '');
    });
  }

  void _doLogin(String role, String name, {String? karyawanId}) {
    context.read<AppState>().login(role, name, karyawanId: karyawanId);
    Navigator.of(context).pushReplacement(
      MaterialPageRoute(builder: (_) => const MainScreen()),
    );
  }

  @override
  Widget build(BuildContext context) {
    final state = context.watch<AppState>();

    return Scaffold(
      backgroundColor: AppColors.primaryDark,
      body: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(24),
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                const Text('🌿', style: TextStyle(fontSize: 52)),
                const SizedBox(height: 6),
                const Text('Inventori Jamu',
                    style: TextStyle(
                        color: Colors.white,
                        fontSize: 22,
                        fontWeight: FontWeight.w800)),
                const SizedBox(height: 2),
                const Text('Manajemen Stok Toko',
                    style: TextStyle(
                        color: Color(0x73ffffff), fontSize: 13)),
                const SizedBox(height: 32),
                Container(
                  padding: const EdgeInsets.all(22),
                  decoration: BoxDecoration(
                    color: Colors.white.withOpacity(0.07),
                    border: Border.all(
                        color: Colors.white.withOpacity(0.12), width: 1),
                    borderRadius: BorderRadius.circular(20),
                  ),
                  constraints: const BoxConstraints(maxWidth: 360),
                  child: Column(
                    children: [
                      // Role tabs
                      Row(
                        children: [
                          _RoleTab(
                            label: '👑 Owner',
                            active: _loginRole == 'owner',
                            onTap: () => _setRole('owner'),
                          ),
                          const SizedBox(width: 8),
                          _RoleTab(
                            label: '👤 Karyawan',
                            active: _loginRole == 'karyawan',
                            onTap: () => _setRole('karyawan'),
                          ),
                        ],
                      ),
                      const SizedBox(height: 16),
                      // Karyawan selector
                      if (_loginRole == 'karyawan') ...[
                        Align(
                          alignment: Alignment.centerLeft,
                          child: Text('Pilih nama kamu',
                              style: TextStyle(
                                  color: Colors.white.withOpacity(0.55),
                                  fontSize: 12)),
                        ),
                        const SizedBox(height: 6),
                        Container(
                          decoration: BoxDecoration(
                            color: Colors.black.withOpacity(0.3),
                            border: Border.all(
                                color: Colors.white.withOpacity(0.2)),
                            borderRadius: BorderRadius.circular(10),
                          ),
                          padding: const EdgeInsets.symmetric(
                              horizontal: 14, vertical: 2),
                          child: DropdownButton<String>(
                            value: _selectedKaryId,
                            isExpanded: true,
                            dropdownColor: const Color(0xFF1a2e1a),
                            style: const TextStyle(
                                color: Colors.white, fontSize: 14),
                            underline: const SizedBox(),
                            hint: Text('-- Pilih --',
                                style: TextStyle(
                                    color: Colors.white.withOpacity(0.5))),
                            items: state.karys.isEmpty
                                ? [
                                    const DropdownMenuItem(
                                        value: null,
                                        child: Text('Belum ada karyawan'))
                                  ]
                                : state.karys
                                    .map((k) => DropdownMenuItem(
                                          value: k.id,
                                          child: Text(k.nama),
                                        ))
                                    .toList(),
                            onChanged: (v) =>
                                setState(() => _selectedKaryId = v),
                          ),
                        ),
                        const SizedBox(height: 14),
                      ],
                      // PIN label
                      Align(
                        alignment: Alignment.centerLeft,
                        child: Text('PIN',
                            style: TextStyle(
                                color: Colors.white.withOpacity(0.55),
                                fontSize: 12)),
                      ),
                      const SizedBox(height: 6),
                      // PIN dots
                      Container(
                        padding: const EdgeInsets.symmetric(
                            horizontal: 16, vertical: 14),
                        decoration: BoxDecoration(
                          color: Colors.black.withOpacity(0.3),
                          borderRadius: BorderRadius.circular(10),
                        ),
                        child: Row(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: List.generate(
                            4,
                            (i) => Padding(
                              padding:
                                  const EdgeInsets.symmetric(horizontal: 6),
                              child: AnimatedContainer(
                                duration:
                                    const Duration(milliseconds: 150),
                                width: 14,
                                height: 14,
                                decoration: BoxDecoration(
                                  shape: BoxShape.circle,
                                  color: i < _pinBuf.length
                                      ? AppColors.accent
                                      : Colors.white.withOpacity(0.2),
                                ),
                              ),
                            ),
                          ),
                        ),
                      ),
                      const SizedBox(height: 14),
                      // Numpad
                      GridView.count(
                        crossAxisCount: 3,
                        shrinkWrap: true,
                        mainAxisSpacing: 8,
                        crossAxisSpacing: 8,
                        childAspectRatio: 1.6,
                        physics: const NeverScrollableScrollPhysics(),
                        children: [
                          ...['1', '2', '3', '4', '5', '6', '7', '8', '9']
                              .map((n) => _NumBtn(
                                  label: n,
                                  onTap: () => _pinInput(n))),
                          const SizedBox(),
                          _NumBtn(label: '0', onTap: () => _pinInput('0')),
                          _NumBtn(
                              label: '⌫', onTap: _pinDel, isDelete: true),
                        ],
                      ),
                      // Error
                      if (_error.isNotEmpty) ...[
                        const SizedBox(height: 10),
                        Text(_error,
                            style: const TextStyle(
                                color: AppColors.accent,
                                fontSize: 12),
                            textAlign: TextAlign.center),
                      ],
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _RoleTab extends StatelessWidget {
  final String label;
  final bool active;
  final VoidCallback onTap;

  const _RoleTab(
      {required this.label, required this.active, required this.onTap});

  @override
  Widget build(BuildContext context) {
    return Expanded(
      child: GestureDetector(
        onTap: onTap,
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 200),
          padding: const EdgeInsets.symmetric(vertical: 10),
          decoration: BoxDecoration(
            color:
                active ? AppColors.accent : Colors.transparent,
            border: Border.all(
              color: active
                  ? AppColors.accent
                  : Colors.white.withOpacity(0.2),
              width: 1.5,
            ),
            borderRadius: BorderRadius.circular(10),
          ),
          child: Text(
            label,
            textAlign: TextAlign.center,
            style: TextStyle(
              color: active ? Colors.black : Colors.white.withOpacity(0.5),
              fontSize: 13,
              fontWeight: FontWeight.w600,
            ),
          ),
        ),
      ),
    );
  }
}

class _NumBtn extends StatelessWidget {
  final String label;
  final VoidCallback onTap;
  final bool isDelete;

  const _NumBtn(
      {required this.label, required this.onTap, this.isDelete = false});

  @override
  Widget build(BuildContext context) {
    return Material(
      color: Colors.white.withOpacity(0.1),
      borderRadius: BorderRadius.circular(12),
      child: InkWell(
        borderRadius: BorderRadius.circular(12),
        onTap: onTap,
        child: Center(
          child: Text(
            label,
            style: const TextStyle(
                color: Colors.white,
                fontSize: 20,
                fontWeight: FontWeight.w600),
          ),
        ),
      ),
    );
  }
}
