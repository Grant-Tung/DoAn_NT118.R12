import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/theme/app_colors.dart';
import '../../../shared/widgets/app_image.dart';
import '../../../shared/widgets/app_images.dart';
import '../../../shared/widgets/app_toast.dart';
import '../../goong/application/goong_provider.dart';
import '../../goong/data/goong_models.dart';
import '../application/trip_provider.dart';

/// Tạo lịch trình 4 bước (Hình 14.15, 14.17, 14.18).
/// Bước 4/4 "Xem lại" là suy luận hợp lý (chưa có ảnh thật — ghi vào MEMORY.md).
class CreateTripScreen extends ConsumerStatefulWidget {
  const CreateTripScreen({super.key});

  @override
  ConsumerState<CreateTripScreen> createState() => _CreateTripScreenState();
}

class _CreateTripScreenState extends ConsumerState<CreateTripScreen> {
  static const _stepTitles = [
    'Chọn điểm đến',
    'Lên lịch thời gian',
    'Ngân sách',
    'Xem lại',
  ];
  static const _destinations = [
    ('Hà Nội', 'Việt Nam', AppImages.hanoiLake),
    ('Sài Gòn', 'Việt Nam', AppImages.saigon),
    ('Huế', 'Việt Nam', AppImages.hueTemple),
    ('Đà Nẵng', 'Việt Nam', AppImages.daNangBeach),
    ('Hội An', 'Việt Nam', AppImages.hoiAnLanterns),
    ('Hà Giang', 'Việt Nam', AppImages.haGiang),
    ('Cao Bằng', 'Việt Nam', AppImages.banGioc),
    ('Hoàng Su Phì', 'Việt Nam', AppImages.saPaTerraces),
    ('Y Tý', 'Việt Nam', AppImages.mountainClouds),
  ];
  static const _budgetQuickChips = [
    '1.000.000 VND',
    '3.000.000 VND',
    '5.000.000 VND',
    '10.000.000 VND',
    '20.000.000 VND',
  ];

  int _step = 0;
  String _query = '';
  final List<(String, String, String)> _selected = [];

  DateTime _shownMonth = DateTime(2026, 12, 1);
  DateTime? _startDate;
  DateTime? _endDate;
  static final DateTime _today = DateTime(2026, 12, 5);

  final _budgetCtrl = TextEditingController();

  @override
  void dispose() {
    _budgetCtrl.dispose();
    super.dispose();
  }

  bool get _canContinue {
    switch (_step) {
      case 0:
        return _selected.isNotEmpty;
      case 1:
        return _startDate != null;
      default:
        return true;
    }
  }

  void _back() {
    if (_step > 0) {
      setState(() => _step--);
    } else {
      context.pop();
    }
  }

  void _toggleDest((String, String, String) dest) {
    setState(() {
      if (_selected.contains(dest)) {
        _selected.remove(dest);
      } else {
        _selected.add(dest);
      }
    });
  }

  void _onDayTap(DateTime day) {
    setState(() {
      if (_startDate == null || (_startDate != null && _endDate != null)) {
        _startDate = day;
        _endDate = null;
      } else if (day == _startDate) {
        _endDate = day;
      } else if (day.isBefore(_startDate!)) {
        _startDate = day;
      } else {
        _endDate = day;
      }
    });
  }

  String _groupDigits(int value) {
    final s = value.toString();
    final buf = StringBuffer();
    for (var i = 0; i < s.length; i++) {
      if (i > 0 && (s.length - i) % 3 == 0) buf.write('.');
      buf.write(s[i]);
    }
    return buf.toString();
  }

  String get _dateSummary {
    if (_startDate == null) return 'Chưa chọn ngày';
    final end = _endDate ?? _startDate!;
    if (_startDate == end) {
      return '${_startDate!.day} thg ${_startDate!.month}, ${_startDate!.year}';
    }
    return '${_startDate!.day}/${_startDate!.month} – ${end.day}/${end.month}/${end.year}';
  }

  int get _dayCount {
    if (_startDate == null) return 3;
    final end = _endDate ?? _startDate!;
    return end.difference(_startDate!).inDays + 1;
  }

  String get _budgetSummary {
    final t = _budgetCtrl.text.trim();
    if (t.isEmpty) return 'Chưa đặt ngân sách';
    final v = int.tryParse(t);
    return v == null ? '$t VND' : '${_groupDigits(v)} VND';
  }

  Future<void> _submitTrip() async {
    final budget = int.tryParse(_budgetCtrl.text.trim()) ?? 0;
    final names = _selected.map((e) => e.$1).toList();
    final days = _dayCount;
    try {
      final trip = await ref
          .read(tripListProvider.notifier)
          .createTrip(
            title: names.join(' – '),
            destinations: names,
            dayCount: days,
            budgetLimitVnd: budget,
            startDate: _startDate,
            endDate: _endDate ?? _startDate,
          );
      if (!mounted) return;
      showTopAppToast(context, 'Đã tạo chuyến đi');
      if (context.canPop()) {
        context.pushReplacement('/trips/${trip.id}');
      } else {
        context.go('/trips/${trip.id}');
      }
    } catch (e) {
      if (mounted) showTopAppToast(context, 'Tạo lịch trình thất bại: $e');
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.surfaceBg(context),
      body: SafeArea(
        child: Column(
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(4, 8, 4, 0),
              child: Row(
                children: [
                  IconButton(
                    icon: Icon(
                      Icons.arrow_back,
                      color: AppColors.textPrimary(context),
                    ),
                    onPressed: _back,
                  ),
                  Expanded(
                    child: Text(
                      _stepTitles[_step],
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        fontSize: 20,
                        fontWeight: FontWeight.w800,
                        color: AppColors.textPrimary(context),
                      ),
                    ),
                  ),
                  IconButton(
                    icon: Icon(
                      Icons.close,
                      color: AppColors.textPrimary(context),
                    ),
                    onPressed: () => context.pop(),
                  ),
                ],
              ),
            ),
            // Thanh tiến trình 4 đoạn (Hình 14.15, 14.17, 14.18)
            Padding(
              padding: const EdgeInsets.fromLTRB(24, 8, 24, 0),
              child: Row(
                children: List.generate(4, (i) {
                  final done = i <= _step;
                  return Expanded(
                    child: Container(
                      height: 4,
                      margin: EdgeInsets.only(right: i == 3 ? 0 : 8),
                      decoration: BoxDecoration(
                        color: done
                            ? AppColors.textPrimary(context)
                            : AppColors.border(context),
                        borderRadius: BorderRadius.circular(2),
                      ),
                    ),
                  );
                }),
              ),
            ),
            Expanded(
              child: SingleChildScrollView(
                padding: const EdgeInsets.fromLTRB(24, 16, 24, 24),
                child: switch (_step) {
                  0 => _buildStep1(context),
                  1 => _buildStep2(context),
                  2 => _buildStep3(context),
                  _ => _buildStep4(context),
                },
              ),
            ),
            _buildBottomBar(context),
          ],
        ),
      ),
    );
  }

  Widget _buildStep1(BuildContext context) {
    final q = _query.trim().toLowerCase();
    final filtered = _destinations
        .where((d) => q.isEmpty || d.$1.toLowerCase().contains(q))
        .toList();

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          'Chọn điểm đến cho chuyến đi của bạn',
          style: TextStyle(
            fontSize: 17,
            fontWeight: FontWeight.w700,
            color: AppColors.textPrimary(context),
          ),
        ),
        const SizedBox(height: 8),
        Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Icon(
              Icons.info_outline,
              size: 18,
              color: AppColors.textSecondary(context),
            ),
            const SizedBox(width: 6),
            Expanded(
              child: Text(
                'Có thể chọn nhiều điểm đến — chọn theo thứ tự bạn sẽ đi (1 → 2 → 3).',
                style: TextStyle(
                  fontSize: 14,
                  color: AppColors.textSecondary(context),
                ),
              ),
            ),
          ],
        ),
        const SizedBox(height: 16),
        TextField(
          onChanged: (v) {
            setState(() => _query = v);
            ref.read(goongProvider.notifier).suggest(v);
          },
          decoration: InputDecoration(
            hintText: 'Tìm điểm đến...',
            prefixIcon: const Icon(Icons.search),
            border: OutlineInputBorder(
              borderRadius: BorderRadius.circular(28),
              borderSide: BorderSide(color: AppColors.border(context)),
            ),
            enabledBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(28),
              borderSide: BorderSide(color: AppColors.border(context)),
            ),
          ),
        ),
        const SizedBox(height: 8),
        ...filtered.map((dest) {
          final order = _selected.indexOf(dest);
          final selected = order >= 0;
          return InkWell(
            onTap: () => _toggleDest(dest),
            child: Padding(
              padding: const EdgeInsets.symmetric(vertical: 10),
              child: Row(
                children: [
                  AppImage(path: dest.$3,
                    width: 56,
                    height: 56,
                    borderRadius: 12,
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          dest.$1,
                          style: TextStyle(
                            fontSize: 16,
                            fontWeight: FontWeight.w700,
                            color: AppColors.textPrimary(context),
                          ),
                        ),
                        Text(
                          dest.$2,
                          style: TextStyle(
                            fontSize: 14,
                            color: AppColors.textSecondary(context),
                          ),
                        ),
                      ],
                    ),
                  ),
                  Container(
                    width: 28,
                    height: 28,
                    decoration: BoxDecoration(
                      color: selected
                          ? AppColors.accentPink
                          : AppColors.cardBg(context),
                      shape: BoxShape.circle,
                      border: Border.all(
                        color: selected
                            ? AppColors.accentPink
                            : AppColors.border(context),
                        width: 1.5,
                      ),
                    ),
                    child: selected
                        ? Center(
                            child: Text(
                              '${order + 1}',
                              style: const TextStyle(
                                fontSize: 13,
                                fontWeight: FontWeight.w800,
                                color: Colors.white,
                              ),
                            ),
                          )
                        : null,
                  ),
                ],
              ),
            ),
          );
        }),
        // P2-8: gợi ý địa điểm qua Goong proxy (backend MOCK — chưa có key
        // Goong). Chạm để thêm địa điểm đó vào danh sách đã chọn.
        if (_query.trim().isNotEmpty) _buildGoongSuggestions(context),
      ],
    );
  }

  /// Gợi ý địa điểm từ Goong proxy theo từ khóa đang gõ.
  Widget _buildGoongSuggestions(BuildContext context) {
    final goong = ref.watch(goongProvider);
    if (goong.isLoading && goong.suggestions.isEmpty) {
      return const Padding(
        padding: EdgeInsets.symmetric(vertical: 12),
        child: Center(child: CircularProgressIndicator()),
      );
    }
    if (goong.suggestions.isEmpty) return const SizedBox.shrink();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const SizedBox(height: 12),
        Text(
          'Gợi ý địa điểm (Goong)',
          style: TextStyle(
            fontSize: 14,
            fontWeight: FontWeight.w700,
            color: AppColors.textSecondary(context),
          ),
        ),
        const SizedBox(height: 4),
        ...goong.suggestions.map((s) => _goongSuggestionTile(context, s)),
      ],
    );
  }

  Widget _goongSuggestionTile(BuildContext context, GoongSuggestion s) {
    final alreadyAdded = _selected.any((d) => d.$1 == s.name);
    return InkWell(
      onTap: alreadyAdded
          ? null
          : () {
              // Địa điểm Goong chưa có ảnh riêng — dùng ảnh thật chung,
              // tên + địa chỉ thật từ server.
              setState(() {
                _selected.add((
                  s.name,
                  s.address.isEmpty ? 'Việt Nam' : s.address,
                  AppImages.hanoiLake,
                ));
              });
              ref.read(goongProvider.notifier).clear();
              showTopAppToast(context, 'Đã thêm ${s.name} vào điểm đến');
            },
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 10),
        child: Row(
          children: [
            AppImage(
              path: AppImages.hanoiLake,
              width: 56,
              height: 56,
              borderRadius: 12,
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    s.name,
                    style: TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.w700,
                      color: AppColors.textPrimary(context),
                    ),
                  ),
                  Text(
                    s.address.isEmpty ? 'Việt Nam' : s.address,
                    style: TextStyle(
                      fontSize: 14,
                      color: AppColors.textSecondary(context),
                    ),
                  ),
                ],
              ),
            ),
            if (alreadyAdded)
              const Icon(Icons.check_circle, color: AppColors.primary)
            else
              const Icon(Icons.add_circle_outline),
          ],
        ),
      ),
    );
  }

  Widget _buildStep2(BuildContext context) {
    final first = _selected.isNotEmpty ? _selected.first : _destinations.first;
    final year = _shownMonth.year;
    final month = _shownMonth.month;
    final daysInMonth = DateTime(year, month + 1, 0).day;
    final leadingBlanks = DateTime(year, month, 1).weekday % 7;

    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: AppColors.cardBg(context),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: AppColors.border(context)),
        boxShadow: AppColors.isDark(context) ? null : AppColors.cardShadow,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              AppImage(path: first.$3,
                width: 56,
                height: 56,
                borderRadius: 12,
              ),
              const SizedBox(width: 12),
              Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    first.$1,
                    style: TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.w700,
                      color: AppColors.textPrimary(context),
                    ),
                  ),
                  Text(
                    first.$2,
                    style: TextStyle(
                      fontSize: 14,
                      color: AppColors.textSecondary(context),
                    ),
                  ),
                ],
              ),
            ],
          ),
          const SizedBox(height: 14),
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Icon(
                Icons.info_outline,
                size: 18,
                color: AppColors.textSecondary(context),
              ),
              const SizedBox(width: 6),
              Expanded(
                child: Text(
                  'Chạm ngày bắt đầu, rồi chạm ngày kết thúc. Đi trong ngày thì chạm cùng một ngày hai lần.',
                  style: TextStyle(
                    fontSize: 14,
                    color: AppColors.textSecondary(context),
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 14),
          Row(
            children: [
              IconButton(
                icon: const Icon(Icons.chevron_left, size: 28),
                onPressed: () => setState(() {
                  _shownMonth = DateTime(year, month - 1, 1);
                }),
              ),
              // Expanded + căn giữa: tiêu đề tháng không tràn phải 16px
              // ở màn hẹp 320 (trước đây Row spaceBetween để Text tự
              // đo chiều rộng tự nhiên).
              Expanded(
                child: Text(
                  'tháng $month năm $year',
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.w700,
                    color: AppColors.textPrimary(context),
                  ),
                ),
              ),
              IconButton(
                icon: const Icon(Icons.chevron_right, size: 28),
                onPressed: () => setState(() {
                  _shownMonth = DateTime(year, month + 1, 1);
                }),
              ),
            ],
          ),
          const SizedBox(height: 8),
          const Row(
            children: [
              _WeekdayLabel('CN'),
              _WeekdayLabel('Th 2'),
              _WeekdayLabel('Th 3'),
              _WeekdayLabel('Th 4'),
              _WeekdayLabel('Th 5'),
              _WeekdayLabel('Th 6'),
              _WeekdayLabel('Th 7'),
            ],
          ),
          const SizedBox(height: 4),
          GridView.count(
            shrinkWrap: true,
            physics: const NeverScrollableScrollPhysics(),
            crossAxisCount: 7,
            mainAxisSpacing: 4,
            crossAxisSpacing: 4,
            children: [
              for (var i = 0; i < leadingBlanks; i++) const SizedBox.shrink(),
              for (var d = 1; d <= daysInMonth; d++)
                _buildDayCell(context, DateTime(year, month, d)),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildDayCell(BuildContext context, DateTime day) {
    final isToday = day == _today;
    final isStart = day == _startDate;
    final isEnd = day == _endDate;
    final inRange =
        _startDate != null &&
        _endDate != null &&
        day.isAfter(_startDate!) &&
        day.isBefore(_endDate!);
    final isEndpoint = isStart || isEnd;

    Color? bg;
    Color? borderColor;
    Color fg = AppColors.textPrimary(context);
    if (isEndpoint) {
      bg = AppColors.accentPink;
      fg = Colors.white;
    } else if (inRange) {
      bg = AppColors.accentSoft;
      fg = AppColors.ink;
    } else if (isToday) {
      borderColor = AppColors.textSecondary(context);
    }

    return InkWell(
      onTap: () => _onDayTap(day),
      customBorder: const CircleBorder(),
      child: Container(
        decoration: BoxDecoration(
          color: bg,
          shape: BoxShape.circle,
          border: borderColor != null ? Border.all(color: borderColor) : null,
        ),
        child: Center(
          child: Text(
            '${day.day}',
            style: TextStyle(
              fontSize: 15,
              fontWeight: isEndpoint ? FontWeight.w800 : FontWeight.w500,
              color: fg,
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildStep3(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          'Tiền tệ',
          style: TextStyle(
            fontSize: 16,
            fontWeight: FontWeight.w700,
            color: AppColors.textPrimary(context),
          ),
        ),
        const SizedBox(height: 8),
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
          decoration: BoxDecoration(
            color: AppColors.cardBg(context),
            borderRadius: BorderRadius.circular(12),
            border: Border.all(color: AppColors.border(context)),
          ),
          child: Row(
            children: [
              Icon(
                Icons.monetization_on_outlined,
                color: AppColors.textSecondary(context),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Text(
                  '₫ VND - Việt Nam Đồng',
                  style: TextStyle(
                    fontSize: 15,
                    fontWeight: FontWeight.w600,
                    color: AppColors.textPrimary(context),
                  ),
                ),
              ),
              Icon(
                Icons.keyboard_arrow_down,
                color: AppColors.textSecondary(context),
              ),
            ],
          ),
        ),
        const SizedBox(height: 20),
        Text(
          'Ngân sách (không bắt buộc)',
          style: TextStyle(
            fontSize: 16,
            fontWeight: FontWeight.w700,
            color: AppColors.textPrimary(context),
          ),
        ),
        const SizedBox(height: 8),
        TextField(
          controller: _budgetCtrl,
          keyboardType: TextInputType.number,
          inputFormatters: [FilteringTextInputFormatter.digitsOnly],
          onChanged: (_) => setState(() {}),
          decoration: const InputDecoration(
            hintText: 'Nhập số tiền',
            prefixIcon: Icon(Icons.account_balance_wallet_outlined),
            suffixText: 'VND',
          ),
        ),
        const SizedBox(height: 16),
        GridView.builder(
          shrinkWrap: true,
          physics: const NeverScrollableScrollPhysics(),
          gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
            crossAxisCount: 2,
            mainAxisSpacing: 10,
            crossAxisSpacing: 10,
            childAspectRatio: 3.2,
          ),
          itemCount: _budgetQuickChips.length,
          itemBuilder: (context, i) {
            final chip = _budgetQuickChips[i];
            final digits = chip.replaceAll(RegExp(r'[^0-9]'), '');
            final selected = _budgetCtrl.text == digits;
            return InkWell(
              onTap: () => setState(() => _budgetCtrl.text = digits),
              borderRadius: BorderRadius.circular(24),
              child: Container(
                decoration: BoxDecoration(
                  color: selected
                      ? AppColors.accentSoft
                      : AppColors.cardBg(context),
                  borderRadius: BorderRadius.circular(24),
                  border: Border.all(
                    color: selected
                        ? AppColors.accentPink
                        : AppColors.border(context),
                    width: selected ? 1.5 : 1,
                  ),
                ),
                child: Center(
                  child: Text(
                    chip,
                    style: TextStyle(
                      fontSize: 14,
                      fontWeight: FontWeight.w600,
                      color: selected
                          ? AppColors.accentPink
                          : AppColors.textPrimary(context),
                    ),
                  ),
                ),
              ),
            );
          },
        ),
      ],
    );
  }

  Widget _buildStep4(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          'Xem lại chuyến đi của bạn',
          style: TextStyle(
            fontSize: 17,
            fontWeight: FontWeight.w700,
            color: AppColors.textPrimary(context),
          ),
        ),
        const SizedBox(height: 16),
        Container(
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            color: AppColors.cardBg(context),
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: AppColors.border(context)),
          ),
          child: Column(
            children: [
              _SummaryRow(
                icon: Icons.place_outlined,
                label: 'Điểm đến',
                value: _selected
                    .asMap()
                    .entries
                    .map((e) => '${e.key + 1}. ${e.value.$1}')
                    .join('\n'),
              ),
              const Divider(height: 24),
              _SummaryRow(
                icon: Icons.calendar_today_outlined,
                label: 'Thời gian',
                value: _dateSummary,
              ),
              const Divider(height: 24),
              _SummaryRow(
                icon: Icons.account_balance_wallet_outlined,
                label: 'Ngân sách',
                value: _budgetSummary,
              ),
              const Divider(height: 24),
              const _SummaryRow(
                icon: Icons.person_outline,
                label: 'Người đi',
                value: '1 người',
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _buildBottomBar(BuildContext context) {
    final nextBtn = Expanded(
      child: ElevatedButton(
        onPressed: _canContinue
            ? () {
                if (_step == 3) {
                  _submitTrip();
                } else {
                  setState(() => _step++);
                }
              }
            : null,
        style: ElevatedButton.styleFrom(
          backgroundColor: AppColors.accentPink,
          disabledBackgroundColor: AppColors.border(context),
          foregroundColor: Colors.white,
          elevation: 0,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(28),
          ),
          padding: const EdgeInsets.symmetric(vertical: 14),
        ),
        child: Text(
          _step == 3 ? 'Tạo chuyến đi' : 'Tiếp tục',
          style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w700),
        ),
      ),
    );

    if (_step == 0) {
      return Padding(
        padding: const EdgeInsets.fromLTRB(24, 8, 24, 16),
        child: Row(children: [nextBtn]),
      );
    }

    return Padding(
      padding: const EdgeInsets.fromLTRB(24, 8, 24, 16),
      child: Row(
        children: [
          Expanded(
            child: OutlinedButton(
              onPressed: _back,
              style: OutlinedButton.styleFrom(
                padding: const EdgeInsets.symmetric(vertical: 14),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(28),
                ),
              ),
              child: const Text(
                'Quay lại',
                style: TextStyle(fontSize: 16, fontWeight: FontWeight.w700),
              ),
            ),
          ),
          const SizedBox(width: 12),
          nextBtn,
        ],
      ),
    );
  }
}

class _WeekdayLabel extends StatelessWidget {
  const _WeekdayLabel(this.text);

  final String text;

  @override
  Widget build(BuildContext context) {
    return Expanded(
      child: Center(
        child: Text(
          text,
          style: TextStyle(
            fontSize: 12.5,
            fontWeight: FontWeight.w600,
            color: AppColors.textSecondary(context),
          ),
        ),
      ),
    );
  }
}

class _SummaryRow extends StatelessWidget {
  const _SummaryRow({
    required this.icon,
    required this.label,
    required this.value,
  });

  final IconData icon;
  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Icon(icon, size: 20, color: AppColors.textSecondary(context)),
        const SizedBox(width: 12),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                label,
                style: TextStyle(
                  fontSize: 12.5,
                  color: AppColors.textSecondary(context),
                ),
              ),
              const SizedBox(height: 2),
              Text(
                value,
                style: TextStyle(
                  fontSize: 15,
                  fontWeight: FontWeight.w700,
                  color: AppColors.textPrimary(context),
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }
}
