import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'dart:math';
import '../utils/theme.dart';
import '../env/app_env.dart';
import '../services/firebase_service.dart';
import '../services/app_state.dart';
import '../services/update_service.dart';
import '../widgets/update_dialog.dart';
import 'login_screen.dart';

class SplashScreen extends StatefulWidget {
  const SplashScreen({super.key});

  @override
  State<SplashScreen> createState() => _SplashScreenState();
}

class _SplashScreenState extends State<SplashScreen>
    with TickerProviderStateMixin {
  late AnimationController _logoController;
  late AnimationController _loadController;
  late Animation<double> _logoFloat;
  late Animation<double> _loadProgress;
  String _loadText = 'Memuat aplikasi...';

  @override
  void initState() {
    super.initState();
    _logoController = AnimationController(
      vsync: this,
      duration: const Duration(seconds: 4),
    )..repeat(reverse: true);
    _loadController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 2500),
    )..forward();

    _logoFloat = Tween<double>(begin: 0, end: -8).animate(
      CurvedAnimation(parent: _logoController, curve: Curves.easeInOut),
    );
    _loadProgress = Tween<double>(begin: 0, end: 1).animate(
      CurvedAnimation(parent: _loadController, curve: Curves.easeInOut),
    );

    _initApp();
  }

  Future<void> _initApp() async {
    await Future.delayed(const Duration(milliseconds: 800));
    final ok = await FirebaseService.checkConnection();
    if (!mounted) return;
    if (!ok) {
      setState(() => _loadText = '⚠️ Gagal konek. Cek internet & reload.');
      await Future.delayed(const Duration(seconds: 2));
      if (!mounted) return;
    }

    // Cek update hanya di environment production
    if (AppEnv.isProduction) {
      setState(() => _loadText = 'Memeriksa pembaruan...');
      final updateInfo = await UpdateService.checkForUpdate();
      if (!mounted) return;
      if (updateInfo != null) {
        await showDialog(
          context: context,
          barrierDismissible: false,
          builder: (_) => UpdateDialog(updateUrl: updateInfo.updateUrl),
        );
        // Setelah install, OS restart app otomatis.
        // Jika dialog ditutup (tidak seharusnya), hentikan navigasi.
        return;
      }
    }

    await Future.delayed(const Duration(milliseconds: 700));
    if (!mounted) return;
    Navigator.of(context).pushReplacement(
      PageRouteBuilder(
        pageBuilder: (_, __, ___) => const LoginScreen(),
        transitionsBuilder: (_, anim, __, child) =>
            FadeTransition(opacity: anim, child: child),
        transitionDuration: const Duration(milliseconds: 500),
      ),
    );
  }

  @override
  void dispose() {
    _logoController.dispose();
    _loadController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: Container(
        width: double.infinity,
        height: double.infinity,
        decoration: const BoxDecoration(
          gradient: RadialGradient(
            center: Alignment(0, -0.2),
            radius: 1.2,
            colors: [Color(0xFF2D6A4F), Color(0xFF1B4332)],
          ),
        ),
        child: Stack(
          children: [
            // Background circles
            _BgCircle(size: 500, top: -180, left: -100, delay: 0),
            _BgCircle(size: 400, bottom: -150, right: -80, delay: 1),
            // Particles
            ..._buildParticles(),
            // Center content
            Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                // Logo
                AnimatedBuilder(
                  animation: _logoFloat,
                  builder: (_, child) => Transform.translate(
                    offset: Offset(0, _logoFloat.value),
                    child: child,
                  ),
                  child: Container(
                    width: 140,
                    height: 140,
                    decoration: BoxDecoration(
                      borderRadius: BorderRadius.circular(28),
                      boxShadow: [
                        BoxShadow(
                          color: Colors.black.withOpacity(0.4),
                          blurRadius: 30,
                          offset: const Offset(0, 15),
                        ),
                      ],
                    ),
                    child: ClipRRect(
                      borderRadius: BorderRadius.circular(28),
                      child: Image.asset('assets/logo.png',
                          fit: BoxFit.cover,
                          errorBuilder: (_, __, ___) => Container(
                                color: AppColors.primaryLight,
                                child: const Center(
                                  child: Text('🌿',
                                      style: TextStyle(fontSize: 60)),
                                ),
                              )),
                    ),
                  ),
                ),
                const SizedBox(height: 32),
                // App name
                RichText(
                  textAlign: TextAlign.center,
                  text: const TextSpan(
                    style: TextStyle(
                      fontSize: 48,
                      fontWeight: FontWeight.w900,
                      color: Color(0xFFD8F3DC),
                      letterSpacing: 2,
                    ),
                    children: [
                      TextSpan(text: 'Inventori '),
                      TextSpan(
                          text: 'Jamu',
                          style: TextStyle(color: Color(0xFF74C69D))),
                    ],
                  ),
                ),
                const SizedBox(height: 8),
                const Text(
                  'MANAJEMEN STOK HERBAL',
                  style: TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w300,
                    color: Color(0x7095D5B2),
                    letterSpacing: 6,
                  ),
                ),
                const SizedBox(height: 20),
                Container(
                  width: 60,
                  height: 1,
                  color: const Color(0xFF52B788),
                ),
                const SizedBox(height: 16),
                const Text(
                  'Kelola dengan bijak, layani dengan hati',
                  style: TextStyle(
                    fontSize: 12,
                    color: Color(0x7052B788),
                    letterSpacing: 2,
                    fontStyle: FontStyle.italic,
                  ),
                ),
              ],
            ),
            // Loader at bottom
            Positioned(
              bottom: 60,
              left: 0,
              right: 0,
              child: Column(
                children: [
                  AnimatedBuilder(
                    animation: _loadProgress,
                    builder: (_, __) => Container(
                      margin: const EdgeInsets.symmetric(horizontal: 120),
                      height: 3,
                      decoration: BoxDecoration(
                        color: Colors.white.withOpacity(0.1),
                        borderRadius: BorderRadius.circular(99),
                      ),
                      child: FractionallySizedBox(
                        widthFactor: _loadProgress.value,
                        alignment: Alignment.centerLeft,
                        child: Container(
                          decoration: BoxDecoration(
                            gradient: const LinearGradient(
                              colors: [Color(0xFF52B788), Color(0xFF95D5B2)],
                            ),
                            borderRadius: BorderRadius.circular(99),
                          ),
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(height: 12),
                  Text(
                    _loadText,
                    textAlign: TextAlign.center,
                    style: const TextStyle(
                        fontSize: 11,
                        color: Color(0x6052B788),
                        letterSpacing: 2),
                  ),
                ],
              ),
            ),
            // Brand
            const Positioned(
              bottom: 24,
              right: 28,
              child: Text(
                'Jamu Moris © 2026',
                style: TextStyle(fontSize: 10, color: Color(0x33ffffff)),
              ),
            ),
          ],
        ),
      ),
    );
  }

  List<Widget> _buildParticles() {
    final rand = Random(42);
    return List.generate(18, (i) {
      final size = 2.0 + rand.nextDouble() * 4;
      return _Particle(
        left: rand.nextDouble() * 400,
        size: size,
        duration: Duration(milliseconds: (5000 + rand.nextDouble() * 8000).toInt()),
        delay: Duration(milliseconds: (rand.nextDouble() * 8000).toInt()),
      );
    });
  }
}

class _BgCircle extends StatelessWidget {
  final double size;
  final double? top, bottom, left, right;
  final int delay;

  const _BgCircle(
      {required this.size,
      this.top,
      this.bottom,
      this.left,
      this.right,
      required this.delay});

  @override
  Widget build(BuildContext context) {
    return Positioned(
      top: top,
      bottom: bottom,
      left: left,
      right: right,
      child: Container(
        width: size,
        height: size,
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          color: const Color(0xFF52B788).withOpacity(0.05),
        ),
      ),
    );
  }
}

class _Particle extends StatefulWidget {
  final double left, size;
  final Duration duration, delay;

  const _Particle(
      {required this.left,
      required this.size,
      required this.duration,
      required this.delay});

  @override
  State<_Particle> createState() => _ParticleState();
}

class _ParticleState extends State<_Particle>
    with SingleTickerProviderStateMixin {
  late AnimationController _ctrl;
  late Animation<double> _anim;

  @override
  void initState() {
    super.initState();
    _ctrl = AnimationController(vsync: this, duration: widget.duration);
    _anim = Tween<double>(begin: 0, end: 1).animate(_ctrl);
    Future.delayed(widget.delay, () {
      if (mounted) _ctrl.repeat();
    });
  }

  @override
  void dispose() {
    _ctrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: _anim,
      builder: (_, __) {
        final screenH = MediaQuery.of(context).size.height;
        return Positioned(
          left: widget.left,
          bottom: _anim.value * screenH,
          child: Opacity(
            opacity: (_anim.value < 0.2
                    ? _anim.value / 0.2
                    : _anim.value > 0.8
                        ? (1 - _anim.value) / 0.2
                        : 0.7) *
                0.7,
            child: Container(
              width: widget.size,
              height: widget.size,
              decoration: const BoxDecoration(
                shape: BoxShape.circle,
                color: Color(0xFF95D5B2),
              ),
            ),
          ),
        );
      },
    );
  }
}
