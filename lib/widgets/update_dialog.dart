import 'dart:async';
import 'package:flutter/material.dart';
import 'package:ota_update/ota_update.dart';

class UpdateDialog extends StatefulWidget {
  final String updateUrl;
  const UpdateDialog({super.key, required this.updateUrl});

  @override
  State<UpdateDialog> createState() => _UpdateDialogState();
}

class _UpdateDialogState extends State<UpdateDialog> {
  StreamSubscription<OtaEvent>? _sub;
  bool _downloading = false;
  double _progress = 0;
  String _statusText = '';
  String? _errorText;

  @override
  void dispose() {
    _sub?.cancel();
    super.dispose();
  }

  void _startUpdate() {
    setState(() {
      _downloading = true;
      _errorText = null;
      _statusText = 'Mempersiapkan unduhan...';
      _progress = 0;
    });

    try {
      _sub = OtaUpdate()
          .execute(widget.updateUrl, destinationFilename: 'jamu_update.apk')
          .listen(
        (OtaEvent event) {
          if (!mounted) return;
          switch (event.status) {
            case OtaStatus.DOWNLOADING:
              setState(() {
                _progress = (double.tryParse(event.value ?? '0') ?? 0) / 100;
                _statusText = 'Mengunduh ${event.value ?? '0'}%';
              });
            case OtaStatus.INSTALLING:
              setState(() => _statusText = 'Meluncurkan installer...');
            case OtaStatus.ALREADY_RUNNING_ERROR:
              setState(() {
                _downloading = false;
                _errorText = 'Unduhan sedang berjalan. Tunggu sebentar.';
              });
            case OtaStatus.PERMISSION_NOT_GRANTED_ERROR:
              setState(() {
                _downloading = false;
                _errorText =
                    'Izin install belum diberikan. Aktifkan "Sumber Tidak Dikenal" di Pengaturan.';
              });
            case OtaStatus.CHECKSUM_ERROR:
            case OtaStatus.INTERNAL_ERROR:
            case OtaStatus.DOWNLOAD_ERROR:
              setState(() {
                _downloading = false;
                _errorText = 'Gagal mengunduh (${event.value}). Coba lagi.';
              });
          }
        },
        onError: (_) {
          if (!mounted) return;
          setState(() {
            _downloading = false;
            _errorText = 'Terjadi kesalahan. Periksa koneksi dan coba lagi.';
          });
        },
      );
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _downloading = false;
        _errorText = 'Gagal memulai unduhan: $e';
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final tt = Theme.of(context).textTheme;

    return PopScope(
      canPop: false,
      child: AlertDialog(
        icon: Icon(Icons.system_update_rounded,
            size: 40, color: cs.primary),
        title: const Text('Pembaruan Tersedia',
            textAlign: TextAlign.center),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              'Versi baru aplikasi tersedia. Perbarui sekarang untuk melanjutkan menggunakan Inventori Jamu.',
              textAlign: TextAlign.center,
              style: tt.bodyMedium,
            ),
            if (_downloading || _statusText.isNotEmpty) ...[
              const SizedBox(height: 20),
              ClipRRect(
                borderRadius: BorderRadius.circular(4),
                child: LinearProgressIndicator(
                  value: _progress > 0 ? _progress : null,
                  minHeight: 6,
                ),
              ),
              const SizedBox(height: 8),
              Text(_statusText,
                  style: tt.bodySmall?.copyWith(color: cs.outline),
                  textAlign: TextAlign.center),
            ],
            if (_errorText != null) ...[
              const SizedBox(height: 10),
              Container(
                padding: const EdgeInsets.symmetric(
                    horizontal: 12, vertical: 8),
                decoration: BoxDecoration(
                  color: cs.errorContainer,
                  borderRadius: BorderRadius.circular(8),
                ),
                child: Text(
                  _errorText!,
                  style: tt.bodySmall?.copyWith(color: cs.onErrorContainer),
                  textAlign: TextAlign.center,
                ),
              ),
            ],
          ],
        ),
        actionsAlignment: MainAxisAlignment.center,
        actions: [
          if (!_downloading)
            FilledButton.icon(
              onPressed: _startUpdate,
              icon: const Icon(Icons.download_rounded),
              label: Text(_errorText != null
                  ? 'Coba Lagi'
                  : 'Perbarui Sekarang'),
            ),
        ],
      ),
    );
  }
}
