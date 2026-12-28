import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/theme/app_colors.dart';
import '../application/trip_provider.dart';
import '../data/trip_models.dart';

/// Bottom sheet "Thêm vào chuyến đi" — chọn 1 chuyến đi của mình rồi
/// chọn ngày, sau đó thêm [TripActivity] thật vào chuyến đó qua
/// [TripListNotifier.addActivity] (state local; backend chưa có endpoint
/// thêm hoạt động vào lịch trình nên chưa đồng bộ lên server).
///
/// Nút ⊕ trên 1 điểm dừng / 1 địa điểm
/// thêm điểm đó vào chuyến của mình và hiện toast "Đã thêm"; điểm đã
/// thêm thì không còn nút ⊕ nữa. Vì vậy hàm trả về `true` khi đã thêm
/// (màn gọi ẩn nút ⊕ của item đó), `false` khi user đóng sheet mà
/// chưa thêm gì.
///
/// Trước đây 3 chỗ dùng nút ⊕ chỉ gọi `showTopAppToast('Đã thêm')` mà
/// không thêm gì cả (Chi tiết địa điểm "Thêm vào chuyến đi", ⊕ ở
/// danh sách gọn của Shared trip, ⊕ ở "Mọi người hay đến") — nay đều
/// đi qua sheet này.
Future<bool> showAddToTripSheet(
  BuildContext context,
  WidgetRef ref, {
  required String title,
  String category = 'Tham quan',
  int costVnd = 0,
  String time = '09:00',
}) async {
  final result = await showModalBottomSheet<bool>(
    context: context,
    useRootNavigator: true,
    useSafeArea: true,
    isScrollControlled: true,
    backgroundColor: AppColors.cardBg(context),
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
    ),
    builder: (sheetCtx) => _AddToTripSheet(
      title: title,
      category: category,
      costVnd: costVnd,
      time: time,
    ),
  );
  return result ?? false;
}

class _AddToTripSheet extends ConsumerStatefulWidget {
  const _AddToTripSheet({
    required this.title,
    required this.category,
    required this.costVnd,
    required this.time,
  });

  final String title;
  final String category;
  final int costVnd;
  final String time;

  @override
  ConsumerState<_AddToTripSheet> createState() => _AddToTripSheetState();
}

class _AddToTripSheetState extends ConsumerState<_AddToTripSheet> {
  String? _selectedTripId;
  int _selectedDay = 1;
  bool _adding = false;

  @override
  Widget build(BuildContext context) {
    final trips = ref.watch(tripListProvider);
    // Chọn sẵn chuyến gần nhất để người dùng chỉ cần kiểm tra ngày
    // rồi bấm Thêm, không phải đoán chuyến nào đang được chọn.
    _selectedTripId ??= pickNearestUpcomingOrActiveTrip(trips)?.id;
    final selectedTrip = trips.cast<Trip?>().firstWhere(
      (t) => t?.id == _selectedTripId,
      orElse: () => null,
    );

    final bottomInset =
        MediaQuery.of(context).viewInsets.bottom +
        MediaQuery.viewPaddingOf(context).bottom +
        24;

    return SafeArea(
      top: false,
      child: ConstrainedBox(
        constraints: BoxConstraints(
          maxHeight: MediaQuery.sizeOf(context).height * 0.82,
        ),
        child: Padding(
          padding: EdgeInsets.fromLTRB(20, 12, 20, bottomInset),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Center(
                child: Container(
                  width: 36,
                  height: 4,
                  decoration: BoxDecoration(
                    color: AppColors.muted.withValues(alpha: 0.4),
                    borderRadius: BorderRadius.circular(2),
                  ),
                ),
              ),
              const SizedBox(height: 12),
              Text(
                'Thêm vào chuyến đi',
                style: TextStyle(
                  fontSize: 20,
                  fontWeight: FontWeight.w800,
                  color: AppColors.textPrimary(context),
                ),
              ),
              const SizedBox(height: 4),
              Text(
                widget.title,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  fontSize: 14,
                  color: AppColors.textSecondary(context),
                ),
              ),
              const SizedBox(height: 16),
              if (trips.isEmpty) ...[
                Text(
                  'Bạn chưa có chuyến đi nào. Tạo chuyến đi trước rồi quay lại thêm điểm này vào lịch trình.',
                  style: TextStyle(
                    fontSize: 14,
                    height: 1.5,
                    color: AppColors.textSecondary(context),
                  ),
                ),
                const SizedBox(height: 16),
                SizedBox(
                  width: double.infinity,
                  child: ElevatedButton(
                    onPressed: () {
                      Navigator.pop(context, false);
                      context.push('/trips/create');
                    },
                    style: ElevatedButton.styleFrom(
                      backgroundColor: AppColors.primaryFilled,
                      foregroundColor: Colors.white,
                      elevation: 0,
                      padding: const EdgeInsets.symmetric(vertical: 14),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(12),
                      ),
                    ),
                    child: const Text(
                      'Tạo lịch trình',
                      style: TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                ),
              ] else ...[
                Text(
                  'Chọn chuyến đi',
                  style: TextStyle(
                    fontSize: 14,
                    fontWeight: FontWeight.w700,
                    color: AppColors.textPrimary(context),
                  ),
                ),
                const SizedBox(height: 8),
                Flexible(
                  child: SingleChildScrollView(
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        for (final trip in trips)
                          _TripRow(
                            trip: trip,
                            selected: trip.id == _selectedTripId,
                            onTap: () => setState(() {
                              _selectedTripId = trip.id;
                              _selectedDay = 1;
                            }),
                          ),
                      ],
                    ),
                  ),
                ),
                if (selectedTrip != null) ...[
                  const SizedBox(height: 16),
                  Text(
                    'Chọn ngày',
                    style: TextStyle(
                      fontSize: 14,
                      fontWeight: FontWeight.w700,
                      color: AppColors.textPrimary(context),
                    ),
                  ),
                  const SizedBox(height: 8),
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: [
                      for (var d = 1; d <= selectedTrip.dayCount; d++)
                        ChoiceChip(
                          label: Text('Ngày $d'),
                          selected: _selectedDay == d,
                          selectedColor: AppColors.primaryFilled,
                          labelStyle: TextStyle(
                            color: _selectedDay == d ? Colors.white : null,
                            fontWeight: FontWeight.w600,
                          ),
                          onSelected: (_) => setState(() => _selectedDay = d),
                        ),
                    ],
                  ),
                  const SizedBox(height: 16),
                  SizedBox(
                    width: double.infinity,
                    child: FilledButton(
                      onPressed: _adding
                          ? null
                          : () async {
                              setState(() => _adding = true);
                              await ref
                                  .read(tripListProvider.notifier)
                                  .addActivity(
                                    selectedTrip.id,
                                    TripActivity(
                                      id: 'a_${DateTime.now().millisecondsSinceEpoch}',
                                      dayIndex: _selectedDay,
                                      time: widget.time,
                                      title: widget.title,
                                      category: widget.category,
                                      costVnd: widget.costVnd,
                                    ),
                                  );
                              if (!context.mounted) return;
                              Navigator.pop(context, true);
                            },
                      style: FilledButton.styleFrom(
                        backgroundColor: AppColors.primaryFilled,
                        minimumSize: const Size.fromHeight(48),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(12),
                        ),
                      ),
                      child: Text(
                        _adding
                            ? 'Đang thêm...'
                            : 'Thêm vào Ngày $_selectedDay',
                        style: const TextStyle(fontWeight: FontWeight.w700),
                      ),
                    ),
                  ),
                ],
              ],
            ],
          ),
        ),
      ),
    );
  }
}

class _TripRow extends StatelessWidget {
  const _TripRow({
    required this.trip,
    required this.selected,
    required this.onTap,
  });

  final Trip trip;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(12),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
        decoration: BoxDecoration(
          color: selected
              ? AppColors.primary.withValues(alpha: 0.1)
              : Colors.transparent,
          borderRadius: BorderRadius.circular(12),
          border: Border.all(
            color: selected
                ? AppColors.primaryFilled
                : AppColors.border(context),
          ),
        ),
        child: Row(
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    trip.title,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: 15,
                      fontWeight: FontWeight.w700,
                      color: AppColors.textPrimary(context),
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    '${trip.dateRangeLabel} · ${trip.dayCount} ngày',
                    style: TextStyle(
                      fontSize: 12.5,
                      color: AppColors.textSecondary(context),
                    ),
                  ),
                ],
              ),
            ),
            if (selected)
              const Icon(Icons.check_circle, color: AppColors.primary),
          ],
        ),
      ),
    );
  }
}
