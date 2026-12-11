import 'package:flutter/material.dart';
import 'package:flutter_lucide/flutter_lucide.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/theme/app_colors.dart';
import '../../../shared/widgets/animated_widgets.dart';
import '../../../shared/widgets/app_image.dart';
import '../../../shared/widgets/app_toast.dart';
import '../../../shared/widgets/grunt_mascot.dart';
import '../../explore/data/mock_catalog.dart';
import '../application/itinerary_suggestion.dart';
import '../application/trip_provider.dart';
import '../data/trip_models.dart';

/// Màn Gợi ý lộ trình theo ngày (route `/ai-trip`, nằm ngoài shell
/// nên không bị thanh điều hướng nổi che thanh đáy).
///
/// Form 1 trang có sẵn giá trị mặc định (Đà Lạt, 3 ngày, Ẩm thực +
/// Sống ảo, ngân sách Vừa phải) để bấm tạo ngay; kết quả là timeline
/// 4 mốc/ngày lấy từ [MockCatalog] qua [generateItinerarySuggestion],
/// đổi gợi ý xoay variant, lưu thành chuyến đi thật rồi mở chi tiết.
class AiTripScreen extends ConsumerStatefulWidget {
  const AiTripScreen({super.key});

  @override
  ConsumerState<AiTripScreen> createState() => _AiTripScreenState();
}

enum _Phase { form, loading, result }

class _AiTripScreenState extends ConsumerState<AiTripScreen> {
  String _city = 'Đà Lạt';
  int _days = 3;
  final Set<String> _interests = {'Ẩm thực', 'Sống ảo'};
  int _budgetPerDayVnd = 1200000;
  int _variant = 0;
  _Phase _phase = _Phase.form;
  ItinerarySuggestion? _suggestion;
  int _selectedDay = 0;
  bool _saving = false;

  /// Tăng mỗi lần hủy/đổi lượt tạo để kết quả của lượt cũ (đang chờ
  /// shimmer) không ghi đè lên trạng thái mới.
  int _generationToken = 0;

  ItinerarySuggestion _generate(int variant) => generateItinerarySuggestion(
    city: _city,
    days: _days,
    interests: _interests,
    budgetPerDayVnd: _budgetPerDayVnd,
    variant: variant,
  );

  Future<void> _onCreate() async {
    final token = ++_generationToken;
    setState(() => _phase = _Phase.loading);
    // Shimmer ngắn cho cảm giác đang xếp lịch trình, dữ liệu sinh tại chỗ.
    await Future<void>.delayed(const Duration(milliseconds: 600));
    if (!mounted || token != _generationToken) return;
    setState(() {
      _variant = 0;
      _suggestion = _generate(0);
      _selectedDay = 0;
      _phase = _Phase.result;
    });
  }

  void _onChangeSuggestion() {
    setState(() {
      _variant += 1;
      _suggestion = _generate(_variant);
      _selectedDay = 0;
    });
  }

  void _backToForm() {
    _generationToken++;
    setState(() => _phase = _Phase.form);
  }

  Future<void> _onSave() async {
    final suggestion = _suggestion;
    if (suggestion == null || _saving) return;
    setState(() => _saving = true);
    try {
      final trip = await ref
          .read(tripListProvider.notifier)
          .createSuggestedTrip(
            title: 'Gợi ý ${suggestion.city} ${suggestion.dayCount} ngày',
            city: suggestion.city,
            dayCount: suggestion.dayCount,
            budgetLimitVnd: suggestion.budgetPerDayVnd * suggestion.dayCount,
            activities: suggestion.toTripActivities(),
          );
      if (!mounted) return;
      showTopAppToast(context, 'Đã lưu thành chuyến đi');
      context.go('/trips/${trip.id}');
    } catch (e) {
      if (mounted) {
        setState(() => _saving = false);
        showTopAppToast(context, 'Lưu chuyến đi thất bại: $e');
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.screenBg(context),
      appBar: AppBar(
        title: const Text('Gợi ý lộ trình'),
        leading: IconButton(
          icon: const Icon(Icons.arrow_back),
          onPressed: () {
            if (_phase != _Phase.form) {
              _backToForm();
            } else if (context.canPop()) {
              context.pop();
            } else {
              context.go('/home');
            }
          },
        ),
        actions: [
          if (_phase == _Phase.result)
            TextButton.icon(
              key: const ValueKey('ai_trip_edit'),
              onPressed: _backToForm,
              icon: const Icon(LucideIcons.pencil, size: 16),
              label: const Text('Sửa lựa chọn'),
            ),
        ],
      ),
      body: switch (_phase) {
        _Phase.form => _buildForm(context),
        _Phase.loading => _buildLoading(context),
        _Phase.result => _buildResult(context),
      },
      bottomNavigationBar: _buildBottomBar(context),
    );
  }

  // -------------------------------------------------------------------
  // Form chọn thành phố / số ngày / sở thích / ngân sách.
  // -------------------------------------------------------------------
  Widget _buildForm(BuildContext context) {
    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 24),
      children: [
        Row(
          children: [
            const GruntMascot(size: 48),
            const SizedBox(width: 12),
            Expanded(
              child: Text(
                'Chọn thành phố, số ngày và gu của bạn, Grunt xếp sẵn '
                'lịch trình từng ngày để bạn lưu thành chuyến đi.',
                style: TextStyle(
                  color: AppColors.textSecondary(context),
                  height: 1.35,
                ),
              ),
            ),
          ],
        ),
        const SizedBox(height: 20),
        _sectionLabel(context, 'Thành phố'),
        const SizedBox(height: 10),
        Row(
          children: [
            for (var i = 0; i < MockCatalog.cities.length; i++) ...[
              if (i > 0) const SizedBox(width: 10),
              Expanded(child: _cityCard(context, MockCatalog.cities[i])),
            ],
          ],
        ),
        const SizedBox(height: 20),
        _sectionLabel(context, 'Số ngày'),
        const SizedBox(height: 10),
        Row(
          children: [
            for (var d = 1; d <= 5; d++) ...[
              if (d > 1) const SizedBox(width: 8),
              Expanded(
                child: _selectChip(
                  context,
                  key: ValueKey('ai_trip_days_$d'),
                  label: '$d ngày',
                  selected: _days == d,
                  onTap: () => setState(() => _days = d),
                ),
              ),
            ],
          ],
        ),
        const SizedBox(height: 20),
        _sectionLabel(context, 'Sở thích (chọn nhiều)'),
        const SizedBox(height: 10),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            for (final interest in itineraryInterests)
              _interestChip(context, interest),
          ],
        ),
        const SizedBox(height: 20),
        _sectionLabel(context, 'Ngân sách mỗi ngày'),
        const SizedBox(height: 10),
        Row(
          children: [
            for (var i = 0; i < itineraryBudgetOptions.length; i++) ...[
              if (i > 0) const SizedBox(width: 10),
              Expanded(child: _budgetCard(context, itineraryBudgetOptions[i])),
            ],
          ],
        ),
        const SizedBox(height: 16),
        Text(
          'Ước tính đã gồm ăn uống, vé, di chuyển và trải nghiệm tại điểm.',
          style: TextStyle(
            fontSize: 12.5,
            color: AppColors.textSecondary(context),
          ),
        ),
      ],
    );
  }

  Widget _sectionLabel(BuildContext context, String text) => Text(
    text,
    style: TextStyle(
      fontSize: 15,
      fontWeight: FontWeight.w800,
      color: AppColors.textPrimary(context),
    ),
  );

  /// Ảnh thẻ thành phố lấy từ địa điểm thiên nhiên đầu tiên của thành
  /// phố trong catalog (không có thì lấy địa điểm đầu tiên).
  String _cityImage(String city) {
    final places = MockCatalog.placesByCity(city);
    for (final place in places) {
      if (place.category == 'Thiên nhiên') return place.image;
    }
    return places.first.image;
  }

  Widget _cityCard(BuildContext context, String city) {
    final selected = _city == city;
    return GestureDetector(
      key: ValueKey('ai_trip_city_$city'),
      onTap: () => setState(() => _city = city),
      child: Container(
        height: 92,
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(16),
          border: Border.all(
            color: selected
                ? AppColors.primaryFilled
                : AppColors.border(context),
            width: selected ? 2.5 : 1,
          ),
        ),
        child: ClipRRect(
          borderRadius: BorderRadius.circular(14),
          child: Stack(
            fit: StackFit.expand,
            children: [
              AppImage(path: _cityImage(city), fit: BoxFit.cover),
              const DecoratedBox(
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    begin: Alignment.topCenter,
                    end: Alignment.bottomCenter,
                    colors: [Colors.transparent, Colors.black54],
                  ),
                ),
              ),
              Positioned(
                left: 10,
                right: 6,
                bottom: 8,
                child: Text(
                  city,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    color: Colors.white,
                    fontSize: 14,
                    fontWeight: FontWeight.w800,
                  ),
                ),
              ),
              if (selected)
                const Positioned(
                  top: 6,
                  right: 6,
                  child: CircleAvatar(
                    radius: 11,
                    backgroundColor: AppColors.primaryFilled,
                    child: Icon(Icons.check, size: 14, color: Colors.white),
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _selectChip(
    BuildContext context, {
    required Key key,
    required String label,
    required bool selected,
    required VoidCallback onTap,
  }) {
    return Material(
      color: selected ? AppColors.primaryFilled : AppColors.cardBg(context),
      borderRadius: BorderRadius.circular(999),
      child: InkWell(
        key: key,
        borderRadius: BorderRadius.circular(999),
        onTap: onTap,
        child: Container(
          height: 44,
          alignment: Alignment.center,
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(999),
            border: Border.all(
              color: selected
                  ? AppColors.primaryFilled
                  : AppColors.border(context),
            ),
          ),
          child: FittedBox(
            fit: BoxFit.scaleDown,
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 6),
              child: Text(
                label,
                maxLines: 1,
                style: TextStyle(
                  fontSize: 13.5,
                  fontWeight: FontWeight.w700,
                  color: selected
                      ? Colors.white
                      : AppColors.textPrimary(context),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  IconData _interestIcon(String interest) => switch (interest) {
    'Ẩm thực' => LucideIcons.utensils,
    'Thiên nhiên' => LucideIcons.leaf,
    'Văn hóa' => LucideIcons.landmark,
    'Sống ảo' => LucideIcons.camera,
    _ => LucideIcons.coffee,
  };

  Widget _interestChip(BuildContext context, String interest) {
    final selected = _interests.contains(interest);
    return Material(
      color: selected ? AppColors.primaryFilled : AppColors.cardBg(context),
      borderRadius: BorderRadius.circular(999),
      child: InkWell(
        key: ValueKey('ai_trip_interest_$interest'),
        borderRadius: BorderRadius.circular(999),
        onTap: () => setState(() {
          if (selected) {
            _interests.remove(interest);
          } else {
            _interests.add(interest);
          }
        }),
        child: Container(
          height: 40,
          padding: const EdgeInsets.symmetric(horizontal: 14),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(999),
            border: Border.all(
              color: selected
                  ? AppColors.primaryFilled
                  : AppColors.border(context),
            ),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(
                _interestIcon(interest),
                size: 16,
                color: selected
                    ? Colors.white
                    : AppColors.textSecondary(context),
              ),
              const SizedBox(width: 6),
              Text(
                interest,
                style: TextStyle(
                  fontSize: 13.5,
                  fontWeight: FontWeight.w700,
                  color: selected
                      ? Colors.white
                      : AppColors.textPrimary(context),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _budgetCard(BuildContext context, ItineraryBudgetOption option) {
    final selected = _budgetPerDayVnd == option.perDayVnd;
    return Material(
      color: selected
          ? AppColors.primarySoftBg(context)
          : AppColors.cardBg(context),
      borderRadius: BorderRadius.circular(16),
      child: InkWell(
        key: ValueKey('ai_trip_budget_${option.perDayVnd}'),
        borderRadius: BorderRadius.circular(16),
        onTap: () => setState(() => _budgetPerDayVnd = option.perDayVnd),
        child: Container(
          height: 68,
          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 10),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(16),
            border: Border.all(
              color: selected
                  ? AppColors.primaryFilled
                  : AppColors.border(context),
              width: selected ? 2 : 1,
            ),
          ),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              FittedBox(
                fit: BoxFit.scaleDown,
                child: Text(
                  option.label,
                  maxLines: 1,
                  style: TextStyle(
                    fontSize: 13.5,
                    fontWeight: FontWeight.w800,
                    color: AppColors.textPrimary(context),
                  ),
                ),
              ),
              const SizedBox(height: 2),
              FittedBox(
                fit: BoxFit.scaleDown,
                child: Text(
                  '${option.shortLabel}/ngày',
                  maxLines: 1,
                  style: TextStyle(
                    fontSize: 12.5,
                    fontWeight: FontWeight.w600,
                    color: selected
                        ? AppColors.primaryFilled
                        : AppColors.textSecondary(context),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  // -------------------------------------------------------------------
  // Shimmer lúc đang xếp lịch trình (600ms).
  // -------------------------------------------------------------------
  Widget _buildLoading(BuildContext context) {
    final skeletonColor = AppColors.isDark(context)
        ? const Color(0xFF1E293B)
        : const Color(0xFFE5E7EB);
    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 24),
      children: [
        Row(
          children: [
            const GruntMascot(size: 44),
            const SizedBox(width: 12),
            Expanded(
              child: Text(
                'Grunt đang xếp lịch trình $_city $_days ngày cho bạn...',
                style: TextStyle(
                  fontWeight: FontWeight.w700,
                  color: AppColors.textPrimary(context),
                ),
              ),
            ),
          ],
        ),
        const SizedBox(height: 18),
        SkeletonBox(
          width: double.infinity,
          height: 72,
          borderRadius: 16,
          color: skeletonColor,
        ),
        const SizedBox(height: 14),
        for (var i = 0; i < 4; i++) ...[
          SkeletonBox(
            width: double.infinity,
            height: 84,
            borderRadius: 16,
            color: skeletonColor,
          ),
          const SizedBox(height: 12),
        ],
      ],
    );
  }

  // -------------------------------------------------------------------
  // Kết quả: header tổng quan + tab ngày + timeline 4 mốc.
  // -------------------------------------------------------------------
  Widget _buildResult(BuildContext context) {
    final suggestion = _suggestion;
    if (suggestion == null) return const SizedBox.shrink();
    final day = suggestion.days[_selectedDay.clamp(0, suggestion.dayCount - 1)];
    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 24),
      children: [
        Container(
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            color: AppColors.cardBg(context),
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: AppColors.border(context)),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                '${suggestion.city} · ${suggestion.dayCount} ngày · '
                'Ước tính ${formatVndTrieu(suggestion.totalCostVnd)}',
                style: TextStyle(
                  fontSize: 16,
                  fontWeight: FontWeight.w800,
                  color: AppColors.textPrimary(context),
                ),
              ),
              const SizedBox(height: 4),
              Text(
                'Phương án ${suggestion.variant + 1} · ngân sách '
                '${formatVndShort(suggestion.budgetPerDayVnd)}/ngày · '
                'đã gồm ăn uống, vé, di chuyển và trải nghiệm tại điểm.',
                style: TextStyle(
                  fontSize: 12.5,
                  height: 1.35,
                  color: AppColors.textSecondary(context),
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 14),
        SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          child: Row(
            children: [
              for (var i = 0; i < suggestion.dayCount; i++) ...[
                if (i > 0) const SizedBox(width: 8),
                SizedBox(
                  width: 84,
                  child: _selectChip(
                    context,
                    key: ValueKey('ai_trip_day_tab_${i + 1}'),
                    label: 'Ngày ${i + 1}',
                    selected: _selectedDay == i,
                    onTap: () => setState(() => _selectedDay = i),
                  ),
                ),
              ],
            ],
          ),
        ),
        const SizedBox(height: 6),
        Align(
          alignment: Alignment.centerRight,
          child: Text(
            'Ngày ${day.dayIndex}: ước tính '
            '${formatVndShort(day.totalCostVnd)}',
            style: TextStyle(
              fontSize: 12.5,
              fontWeight: FontWeight.w700,
              color: AppColors.textSecondary(context),
            ),
          ),
        ),
        const SizedBox(height: 10),
        for (var i = 0; i < day.stops.length; i++)
          _timelineStop(
            context,
            day.stops[i],
            isLast: i == day.stops.length - 1,
          ),
      ],
    );
  }

  Widget _timelineStop(
    BuildContext context,
    SuggestedStop stop, {
    required bool isLast,
  }) {
    return IntrinsicHeight(
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          SizedBox(
            width: 52,
            child: Column(
              children: [
                Text(
                  stop.timeLabel,
                  style: TextStyle(
                    fontSize: 12.5,
                    fontWeight: FontWeight.w800,
                    color: AppColors.textPrimary(context),
                  ),
                ),
                Text(
                  stop.slotLabel,
                  style: TextStyle(
                    fontSize: 11.5,
                    color: AppColors.textSecondary(context),
                  ),
                ),
                const SizedBox(height: 6),
                Container(
                  width: 10,
                  height: 10,
                  decoration: const BoxDecoration(
                    color: AppColors.primaryFilled,
                    shape: BoxShape.circle,
                  ),
                ),
                if (!isLast)
                  Expanded(
                    child: Container(
                      width: 2,
                      margin: const EdgeInsets.symmetric(vertical: 4),
                      color: AppColors.border(context),
                    ),
                  ),
              ],
            ),
          ),
          const SizedBox(width: 8),
          Expanded(
            child: Padding(
              padding: EdgeInsets.only(bottom: isLast ? 0 : 12),
              child: Material(
                color: AppColors.cardBg(context),
                borderRadius: BorderRadius.circular(16),
                child: InkWell(
                  key: ValueKey('suggested_stop_${stop.itemId}'),
                  borderRadius: BorderRadius.circular(16),
                  onTap: () => context.push(stop.routePath),
                  child: Container(
                    padding: const EdgeInsets.all(10),
                    decoration: BoxDecoration(
                      borderRadius: BorderRadius.circular(16),
                      border: Border.all(color: AppColors.border(context)),
                    ),
                    child: Row(
                      children: [
                        AppImage(
                          path: stop.image,
                          width: 64,
                          height: 64,
                          borderRadius: 12,
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                stop.title,
                                maxLines: 2,
                                overflow: TextOverflow.ellipsis,
                                style: TextStyle(
                                  fontSize: 14.5,
                                  fontWeight: FontWeight.w800,
                                  color: AppColors.textPrimary(context),
                                ),
                              ),
                              const SizedBox(height: 2),
                              Text(
                                '★ ${stop.rating.toStringAsFixed(1)} · '
                                '${stop.subtitle}',
                                maxLines: 2,
                                overflow: TextOverflow.ellipsis,
                                style: TextStyle(
                                  fontSize: 12,
                                  height: 1.3,
                                  color: AppColors.textSecondary(context),
                                ),
                              ),
                              const SizedBox(height: 4),
                              Text(
                                'Ước tính ${_formatVndFull(stop.estimatedCostVnd)}',
                                style: const TextStyle(
                                  fontSize: 12.5,
                                  fontWeight: FontWeight.w800,
                                  color: AppColors.primaryFilled,
                                ),
                              ),
                            ],
                          ),
                        ),
                        Icon(
                          Icons.chevron_right,
                          size: 20,
                          color: AppColors.textSecondary(context),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  /// `450000` -> `450.000đ` cho chi phí từng mốc.
  String _formatVndFull(int vnd) {
    final digits = vnd.toString();
    final buffer = StringBuffer();
    for (var i = 0; i < digits.length; i++) {
      if (i > 0 && (digits.length - i) % 3 == 0) buffer.write('.');
      buffer.write(digits[i]);
    }
    return '$bufferđ';
  }

  // -------------------------------------------------------------------
  // Thanh đáy cố định theo từng pha.
  // -------------------------------------------------------------------
  Widget _buildBottomBar(BuildContext context) {
    return SafeArea(
      top: false,
      child: Container(
        padding: const EdgeInsets.fromLTRB(16, 10, 16, 12),
        decoration: BoxDecoration(
          color: AppColors.cardBg(context),
          border: Border(top: BorderSide(color: AppColors.border(context))),
        ),
        child: switch (_phase) {
          _Phase.form => FilledButton.icon(
            key: const ValueKey('ai_trip_generate'),
            onPressed: _onCreate,
            style: FilledButton.styleFrom(
              backgroundColor: AppColors.primaryFilled,
              minimumSize: const Size.fromHeight(52),
            ),
            icon: const Icon(LucideIcons.sparkles),
            label: const Text('Tạo lộ trình gợi ý'),
          ),
          _Phase.loading => FilledButton.icon(
            onPressed: null,
            style: FilledButton.styleFrom(
              minimumSize: const Size.fromHeight(52),
            ),
            icon: const Icon(LucideIcons.sparkles),
            label: const Text('Đang tạo lộ trình...'),
          ),
          _Phase.result => Row(
            children: [
              Expanded(
                child: OutlinedButton.icon(
                  key: const ValueKey('ai_trip_change'),
                  onPressed: _saving ? null : _onChangeSuggestion,
                  style: OutlinedButton.styleFrom(
                    minimumSize: const Size.fromHeight(52),
                    foregroundColor: AppColors.primaryFilled,
                    side: const BorderSide(color: AppColors.primaryFilled),
                  ),
                  icon: const Icon(LucideIcons.shuffle, size: 18),
                  label: const Text('Đổi gợi ý'),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                flex: 2,
                child: FilledButton.icon(
                  key: const ValueKey('ai_trip_save'),
                  onPressed: _saving ? null : _onSave,
                  style: FilledButton.styleFrom(
                    backgroundColor: AppColors.accentPink,
                    minimumSize: const Size.fromHeight(52),
                  ),
                  icon: _saving
                      ? const SizedBox(
                          width: 18,
                          height: 18,
                          child: CircularProgressIndicator(
                            strokeWidth: 2,
                            color: Colors.white,
                          ),
                        )
                      : const Icon(Icons.bookmark_add_outlined, size: 18),
                  label: Text(_saving ? 'Đang lưu...' : 'Lưu thành chuyến đi'),
                ),
              ),
            ],
          ),
        },
      ),
    );
  }
}
