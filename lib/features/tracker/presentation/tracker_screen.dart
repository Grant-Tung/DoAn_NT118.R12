import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_lucide/flutter_lucide.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/theme/app_colors.dart';
import '../../../shared/widgets/app_toast.dart';
import '../application/tracker_provider.dart';

/// Tracker ghi hành trình GPS thật (đặc tả §4.7): stream vị trí bằng
/// geolocator, cộng quãng đường haversine, đánh dấu điểm ghé, đồng bộ
/// POST /me/tracks. Không có GPS/quyền thì chuyển chế độ demo (ghi rõ).
/// LƯU Ý: chưa có foreground service — ghi dừng khi app bị tắt/kill.
class TrackerScreen extends ConsumerWidget {
  const TrackerScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final state = ref.watch(trackerProvider);
    final notifier = ref.read(trackerProvider.notifier);

    return Scaffold(
      appBar: AppBar(
        title: const Text('Ghi hành trình (Tracker)'),
        actions: [
          if (state.status != TrackerStatus.idle)
            IconButton(
              tooltip: 'Chia sẻ lộ trình',
              onPressed: () async {
                await Clipboard.setData(
                  ClipboardData(text: notifier.shareSummary()),
                );
                if (context.mounted) {
                  showTopAppToast(context, 'Đã copy tóm tắt hành trình');
                }
              },
              icon: const Icon(LucideIcons.share_2),
            ),
        ],
      ),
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
                      color: state.isRecording
                          ? AppColors.accentPink
                          : AppColors.primary,
                    ),
                    const SizedBox(height: 12),
                    Text(
                      state.distanceLabel,
                      style: const TextStyle(
                        fontSize: 30,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                    Text(
                      'Thời gian: ${state.durationLabel} · '
                      '${state.isRecording ? 'Đang ghi GPS' : 'Sẵn sàng'}'
                      '${state.mockMode ? ' (Demo)' : ''}',
                      style: const TextStyle(color: AppColors.textMuted),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      'Tốc độ TB: ${state.avgSpeedKmh.toStringAsFixed(1)} km/h · '
                      '${state.points.length} điểm GPS · '
                      '${state.visits.length} điểm ghé',
                      style: const TextStyle(
                        color: AppColors.textMuted,
                        fontSize: 12,
                      ),
                    ),
                    if (state.gpsMessage != null) ...[
                      const SizedBox(height: 8),
                      Text(
                        state.gpsMessage!,
                        textAlign: TextAlign.center,
                        style: const TextStyle(
                          color: Colors.orange,
                          fontSize: 12,
                        ),
                      ),
                    ],
                    if (state.error != null) ...[
                      const SizedBox(height: 8),
                      Text(
                        state.error!,
                        textAlign: TextAlign.center,
                        style: const TextStyle(
                          color: Colors.red,
                          fontSize: 12,
                        ),
                      ),
                    ],
                    const SizedBox(height: 16),
                    if (!state.isRecording)
                      FilledButton.icon(
                        onPressed: () => notifier.start(),
                        style: FilledButton.styleFrom(
                          backgroundColor: AppColors.primary,
                        ),
                        icon: const Icon(LucideIcons.play),
                        label: const Text('Bắt đầu ghi'),
                      )
                    else
                      Row(
                        children: [
                          Expanded(
                            child: OutlinedButton.icon(
                              onPressed: () => notifier.markVisit(),
                              icon: const Icon(LucideIcons.map_pin),
                              label: const Text('Đánh dấu điểm ghé'),
                            ),
                          ),
                          const SizedBox(width: 10),
                          Expanded(
                            child: FilledButton.icon(
                              onPressed: () async {
                                await notifier.stopAndSave();
                                if (context.mounted) {
                                  showTopAppToast(
                                    context,
                                    'Đã lưu & đồng bộ hành trình',
                                  );
                                }
                              },
                              style: FilledButton.styleFrom(
                                backgroundColor: AppColors.dangerRed,
                              ),
                              icon: const Icon(LucideIcons.square),
                              label: const Text('Dừng & Lưu'),
                            ),
                          ),
                        ],
                      ),
                    if (state.isRecording) ...[
                      const SizedBox(height: 8),
                      TextButton(
                        onPressed: () => notifier.discard(),
                        child: const Text('Hủy phiên ghi (không lưu)'),
                      ),
                    ],
                  ],
                ),
              ),
            ),
            const SizedBox(height: 18),
            Row(
              children: [
                const Expanded(
                  child: Text(
                    'Hành trình đã ghi',
                    style: TextStyle(fontWeight: FontWeight.w800, fontSize: 16),
                  ),
                ),
                if (state.isLoading)
                  const SizedBox(
                    width: 18,
                    height: 18,
                    child: CircularProgressIndicator(strokeWidth: 2),
                  ),
              ],
            ),
            const SizedBox(height: 8),
            Expanded(
              child: state.savedTracks.isEmpty
                  ? Center(
                      child: Text(
                        'Chưa có hành trình nào.',
                        style: TextStyle(
                          color: AppColors.textSecondary(context),
                        ),
                      ),
                    )
                  : RefreshIndicator(
                      onRefresh: () => notifier.loadSaved(),
                      child: ListView.builder(
                        itemCount: state.savedTracks.length,
                        itemBuilder: (context, i) {
                          final t = state.savedTracks[i];
                          return Card(
                            child: ListTile(
                              leading: const Icon(
                                LucideIcons.route,
                                color: AppColors.greenPin,
                              ),
                              title: Text(
                                '${t.day} · ${t.distanceLabel}',
                              ),
                              subtitle: Text(
                                '${t.segments.length} đoạn · ${t.visits.length} điểm ghé',
                              ),
                            ),
                          );
                        },
                      ),
                    ),
            ),
            Text(
              'Ghi GPS dừng khi app bị tắt — foreground service chưa có '
              '(xem MEMORY.md).',
              textAlign: TextAlign.center,
              style: TextStyle(
                fontSize: 11,
                color: AppColors.textSecondary(context),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
