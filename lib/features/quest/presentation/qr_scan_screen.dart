import 'package:flutter/material.dart';
import 'package:flutter_lucide/flutter_lucide.dart';
import 'package:mobile_scanner/mobile_scanner.dart';

import '../../../core/theme/app_colors.dart';
import '../data/qr_code.dart';

/// Quét mã QR checkpoint của quest. Chấp nhận định dạng
/// `travelplanner://quest/<id>/checkpoint/<cpId>`, JSON {"checkpointId":...}
/// hoặc mã checkpoint trần (`cp1`). Quét xong trả về mã checkpoint qua
/// Navigator.pop; không khớp định dạng thì báo và tiếp tục quét.
class QrScanScreen extends StatefulWidget {
  const QrScanScreen({super.key, required this.questTitle});

  final String questTitle;

  @override
  State<QrScanScreen> createState() => _QrScanScreenState();
}

class _QrScanScreenState extends State<QrScanScreen> {
  final _controller = MobileScannerController();
  bool _handled = false;
  String? _error;

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  void _onDetect(BarcodeCapture capture) {
    if (_handled) return;
    final raw = capture.barcodes.firstOrNull?.rawValue;
    if (raw == null || raw.isEmpty) return;
    final parsed = parseQuestQr(raw);
    if (parsed == null) {
      setState(() => _error = 'Mã này không phải mã checkpoint của TravelPlanner.');
      return;
    }
    _handled = true;
    Navigator.of(context).pop<(String, String?)>(
      (parsed.checkpointId, parsed.answer),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: Text('Quét QR — ${widget.questTitle}')),
      body: Stack(
        children: [
          MobileScanner(controller: _controller, onDetect: _onDetect),
          Positioned(
            left: 0,
            right: 0,
            bottom: 0,
            child: Container(
              padding: const EdgeInsets.fromLTRB(20, 16, 20, 28),
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.topCenter,
                  end: Alignment.bottomCenter,
                  colors: [
                    Colors.black.withValues(alpha: 0),
                    Colors.black.withValues(alpha: 0.75),
                  ],
                ),
              ),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const Text(
                    'Hướng camera vào mã QR tại địa điểm checkpoint',
                    textAlign: TextAlign.center,
                    style: TextStyle(color: Colors.white, fontSize: 14),
                  ),
                  if (_error != null) ...[
                    const SizedBox(height: 8),
                    Text(
                      _error!,
                      textAlign: TextAlign.center,
                      style: const TextStyle(
                        color: Colors.amber,
                        fontSize: 13,
                      ),
                    ),
                  ],
                  const SizedBox(height: 12),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      FilledButton.icon(
                        onPressed: () => _controller.toggleTorch(),
                        icon: const Icon(LucideIcons.flashlight, size: 18),
                        label: const Text('Đèn pin'),
                        style: FilledButton.styleFrom(
                          backgroundColor: AppColors.primary,
                        ),
                      ),
                      const SizedBox(width: 10),
                      OutlinedButton.icon(
                        onPressed: () => _controller.switchCamera(),
                        icon: const Icon(
                          LucideIcons.refresh_ccw,
                          size: 18,
                          color: Colors.white,
                        ),
                        label: const Text(
                          'Đổi camera',
                          style: TextStyle(color: Colors.white),
                        ),
                        style: OutlinedButton.styleFrom(
                          side: const BorderSide(color: Colors.white),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}
