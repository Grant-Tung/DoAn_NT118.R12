import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter_lucide/flutter_lucide.dart';
import '../../../core/theme/app_colors.dart';
import '../../../shared/widgets/app_toast.dart';

/// Tracker ghi hành trình GPS nền (mock theo mục 4.7 đặc tả).
class TrackerScreen extends StatefulWidget {
  const TrackerScreen({super.key});

  @override
  State<TrackerScreen> createState() => _TrackerScreenState();
}

class _TrackerScreenState extends State<TrackerScreen> {
  bool _recording = false;
  int _seconds = 0;
  double _distanceKm = 0.0;
  Timer? _timer;
  final List<String> _savedTracks = [
    'Hôm qua · Cung đường Hồ Tây · 8.4 km · 45 phút',
  ];

  void _toggle() {
    if (_recording) {
      _timer?.cancel();
      setState(() {
        _recording = false;
        if (_seconds > 0) {
          _savedTracks.insert(
            0,
            'Vừa ghi · ${_distanceKm.toStringAsFixed(2)} km · ${_seconds}s',
          );
        }
        _seconds = 0;
        _distanceKm = 0;
      });
      showTopAppToast(context, 'Đã lưu hành trình');
    } else {
      setState(() => _recording = true);
      _timer = Timer.periodic(const Duration(seconds: 1), (_) {
        setState(() {
          _seconds++;
          _distanceKm += 0.02;
        });
      });
    }
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Ghi hành trình (Tracker)')),
      body: Padding(
        padding: const EdgeInsets.all(20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Card(
              child: Padding(
                padding: const EdgeInsets.all(20),
                child: Column(
                  children: [
                    Icon(
                      LucideIcons.navigation,
                      size: 48,
                      color: _recording ? AppColors.accentPink : AppColors.primary,
                    ),
                    const SizedBox(height: 12),
                    Text(
                      '${_distanceKm.toStringAsFixed(2)} km',
                      style: const TextStyle(
                        fontSize: 30,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                    Text(
                      'Thời gian: ${_seconds}s · ${_recording ? 'Đang ghi GPS (Mock)' : 'Sẵn sàng'}',
                      style: const TextStyle(color: AppColors.textMuted),
                    ),
                    const SizedBox(height: 16),
                    FilledButton.icon(
                      onPressed: _toggle,
                      style: FilledButton.styleFrom(
                        backgroundColor: _recording
                            ? AppColors.dangerRed
                            : AppColors.primary,
                      ),
                      icon: Icon(
                        _recording ? LucideIcons.square : LucideIcons.play,
                      ),
                      label: Text(_recording ? 'Dừng & Lưu' : 'Bắt đầu ghi'),
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 18),
            const Text(
              'Hành trình đã ghi',
              style: TextStyle(fontWeight: FontWeight.w800, fontSize: 16),
            ),
            const SizedBox(height: 8),
            Expanded(
              child: ListView.builder(
                itemCount: _savedTracks.length,
                itemBuilder: (context, i) => Card(
                  child: ListTile(
                    leading: const Icon(
                      LucideIcons.route,
                      color: AppColors.greenPin,
                    ),
                    title: Text(_savedTracks[i]),
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
