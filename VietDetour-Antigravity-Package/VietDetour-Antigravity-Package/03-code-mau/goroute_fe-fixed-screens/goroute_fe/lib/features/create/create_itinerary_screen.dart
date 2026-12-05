import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:go_router/go_router.dart';
import '../../core/mock/mock_data.dart';
import '../../core/mock/mock_models.dart';
import '../../core/theme/app_colors.dart';
import '../../shared/widgets/toast.dart';

/// Tạo lịch trình — wizard 4 bước (phone_15 / phone_17 / phone_18).
/// Bước 4 "Xem lại" KHÔNG có ảnh thật — tự suy luận (xem báo cáo).
/// State wizard giữ trong State của màn hình, không dùng provider.
class CreateItineraryScreen extends StatefulWidget {
  const CreateItineraryScreen({super.key});

  @override
  State<CreateItineraryScreen> createState() => _CreateItineraryScreenState();
}

class _CreateItineraryScreenState extends State<CreateItineraryScreen> {
  static const List<String> _stepTitles = [
    'Chọn điểm đến',
    'Lên lịch thời gian',
    'Ngân sách',
    'Xem lại',
  ];

  int _step = 0;

  // Bước 1: điểm đến đã chọn, theo thứ tự chọn (1 → 2 → 3).
  final List<Destination> _selected = [];
  String _query = '';

  // Bước 2: ngày bắt đầu / kết thúc; lịch mặc định mở tháng 12/2026.
  DateTime _shownMonth = DateTime(2026, 12, 1);
  DateTime? _startDate;
  DateTime? _endDate;
  static final DateTime _today = DateTime(2026, 12, 5);

  // Bước 3: ngân sách (không bắt buộc), tiền tệ cố định VND.
  final TextEditingController _budgetController = TextEditingController();

  @override
  void dispose() {
    _budgetController.dispose();
    super.dispose();
  }

  bool get _canContinue {
    switch (_step) {
      case 0:
        return _selected.isNotEmpty;
      case 1:
        return _startDate != null;
      default:
        return true; // bước 3: ngân sách không bắt buộc; bước 4: luôn đi tiếp
    }
  }

  void _next() {
    if (!_canContinue) return;
    if (_step < 3) setState(() => _step++);
  }

  void _back() {
    if (_step > 0) {
      setState(() => _step--);
    } else {
      context.pop();
    }
  }

  void _toggleDestination(Destination destination) {
    setState(() {
      if (_selected.contains(destination)) {
        _selected.remove(destination);
      } else {
        _selected.add(destination);
      }
    });
  }

  void _onDayTap(DateTime day) {
    setState(() {
      if (_startDate == null || (_startDate != null && _endDate != null)) {
        // Chưa chọn gì, hoặc đã chọn đủ cặp → bắt đầu lại từ ngày mới.
        _startDate = day;
        _endDate = null;
      } else if (day == _startDate) {
        // Đi trong ngày: chạm cùng một ngày hai lần.
        _endDate = day;
      } else if (day.isBefore(_startDate!)) {
        _startDate = day;
      } else {
        _endDate = day;
      }
    });
  }

  void _applyQuickChip(String chipLabel) {
    // Chip dạng "1.000.000 VND" → điền số "1000000" vào ô nhập.
    final digits = chipLabel.replaceAll(RegExp(r'[^0-9]'), '');
    setState(() => _budgetController.text = digits);
  }

  String _formatDay(DateTime date) =>
      '${date.day} thg ${date.month}, ${date.year}';

  String get _dateSummary {
    if (_startDate == null) return 'Chưa chọn ngày';
    if (_endDate == null) return _formatDay(_startDate!);
    if (_startDate == _endDate) return _formatDay(_startDate!);
    return '${_startDate!.day} – ${_endDate!.day} thg ${_startDate!.month}, ${_startDate!.year}';
  }

  String get _budgetSummary {
    final text = _budgetController.text.trim();
    if (text.isEmpty) return 'Chưa đặt ngân sách';
    final value = int.tryParse(text);
    if (value == null) return '$text VND';
    return '${_groupDigits(value)} VND';
  }

  String _groupDigits(int value) {
    // 1000000 → "1.000.000" (dấu chấm ngăn cách nghìn như ảnh thật).
    final digits = value.toString();
    final buffer = StringBuffer();
    for (var i = 0; i < digits.length; i++) {
      if (i > 0 && (digits.length - i) % 3 == 0) buffer.write('.');
      buffer.write(digits[i]);
    }
    return buffer.toString();
  }

  void _createTrip() {
    showAddedToast(context, message: 'Đã tạo chuyến đi');
    context.go('/my-trip');
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.white,
      body: SafeArea(
        child: Column(
          children: [
            // ---- Header: back + tiêu đề bước + X đóng ----
            Padding(
              padding: const EdgeInsets.fromLTRB(4, 8, 4, 0),
              child: Row(
                children: [
                  IconButton(
                    icon: const Icon(Icons.arrow_back, color: AppColors.ink),
                    onPressed: _back,
                  ),
                  Expanded(
                    child: Text(
                      _stepTitles[_step],
                      textAlign: TextAlign.center,
                      style: const TextStyle(
                        fontSize: 20,
                        fontWeight: FontWeight.w800,
                        color: AppColors.ink,
                      ),
                    ),
                  ),
                  IconButton(
                    icon: const Icon(Icons.close, color: AppColors.ink),
                    onPressed: () => context.pop(),
                  ),
                ],
              ),
            ),
            // ---- Thanh tiến trình 4 đoạn (đã qua = đen, còn lại = xám) ----
            Padding(
              padding: const EdgeInsets.fromLTRB(24, 8, 24, 0),
              child: Row(
                children: List.generate(4, (index) {
                  final done = index <= _step;
                  return Expanded(
                    child: Container(
                      height: 4,
                      margin: EdgeInsets.only(right: index == 3 ? 0 : 8),
                      decoration: BoxDecoration(
                        color: done ? AppColors.ink : const Color(0xFFE5E7EB),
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
                child: _buildStepBody(),
              ),
            ),
            _buildBottomBar(),
          ],
        ),
      ),
    );
  }

  // ================= Bước 1: Chọn điểm đến (phone_15) =================

  Widget _buildStepBody() {
    switch (_step) {
      case 0:
        return _buildStep1();
      case 1:
        return _buildStep2();
      case 2:
        return _buildStep3();
      default:
        return _buildStep4();
    }
  }

  Widget _buildStep1() {
    final query = _query.trim().toLowerCase();
    final destinations = MockData.destinations
        .where((d) => query.isEmpty || d.name.toLowerCase().contains(query))
        .toList();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Text(
          'Chọn điểm đến cho chuyến đi của bạn',
          style: TextStyle(
            fontSize: 17,
            fontWeight: FontWeight.w700,
            color: AppColors.ink,
          ),
        ),
        const SizedBox(height: 8),
        const Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Icon(Icons.info_outline, size: 18, color: AppColors.grey),
            SizedBox(width: 6),
            Expanded(
              child: Text(
                'Có thể chọn nhiều điểm đến — chọn theo thứ tự bạn sẽ đi (1 → 2 → 3).',
                style: TextStyle(fontSize: 14, color: AppColors.grey),
              ),
            ),
          ],
        ),
        const SizedBox(height: 16),
        TextField(
          onChanged: (value) => setState(() => _query = value),
          decoration: InputDecoration(
            hintText: 'Tìm điểm đến...',
            hintStyle: const TextStyle(color: AppColors.muted),
            prefixIcon: const Icon(Icons.search, color: AppColors.grey),
            filled: true,
            fillColor: Colors.white,
            contentPadding: const EdgeInsets.symmetric(vertical: 14),
            border: OutlineInputBorder(
              borderRadius: BorderRadius.circular(28),
              borderSide: const BorderSide(color: Color(0xFFE5E7EB)),
            ),
            enabledBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(28),
              borderSide: const BorderSide(color: Color(0xFFE5E7EB)),
            ),
            focusedBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(28),
              borderSide: const BorderSide(color: AppColors.accent),
            ),
          ),
        ),
        const SizedBox(height: 8),
        ...destinations.map((destination) {
          final order = _selected.indexOf(destination); // -1 = chưa chọn
          final selected = order >= 0;
          return InkWell(
            onTap: () => _toggleDestination(destination),
            child: Padding(
              padding: const EdgeInsets.symmetric(vertical: 10),
              child: Row(
                children: [
                  ClipRRect(
                    borderRadius: BorderRadius.circular(12),
                    child: Image.asset(
                      destination.image,
                      width: 56,
                      height: 56,
                      fit: BoxFit.cover,
                      errorBuilder: (_, __, ___) => Container(
                        width: 56,
                        height: 56,
                        color: const Color(0xFFF3F4F6),
                        child: const Icon(
                          Icons.image_outlined,
                          color: AppColors.muted,
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          destination.name,
                          style: const TextStyle(
                            fontSize: 16,
                            fontWeight: FontWeight.w700,
                            color: AppColors.ink,
                          ),
                        ),
                        Text(
                          destination.country,
                          style: const TextStyle(
                            fontSize: 14,
                            color: AppColors.grey,
                          ),
                        ),
                      ],
                    ),
                  ),
                  // Vòng check ở phải: chọn = hồng đậm có tick trắng + số thứ tự.
                  Container(
                    width: 28,
                    height: 28,
                    decoration: BoxDecoration(
                      color: selected ? AppColors.accent : Colors.white,
                      shape: BoxShape.circle,
                      border: Border.all(
                        color: selected
                            ? AppColors.accent
                            : const Color(0xFFD1D5DB),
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
      ],
    );
  }

  // ================= Bước 2: Lên lịch thời gian (phone_17) =================

  Widget _buildStep2() {
    final first = _selected.isNotEmpty ? _selected.first : null;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        // Thẻ điểm đến đầu tiên đã chọn.
        Container(
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: const Color(0xFFE5E7EB)),
            boxShadow: AppColors.cardShadow,
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              if (first != null)
                Row(
                  children: [
                    ClipRRect(
                      borderRadius: BorderRadius.circular(12),
                      child: Image.asset(
                        first.image,
                        width: 56,
                        height: 56,
                        fit: BoxFit.cover,
                        errorBuilder: (_, __, ___) => Container(
                          width: 56,
                          height: 56,
                          color: const Color(0xFFF3F4F6),
                          child: const Icon(
                            Icons.image_outlined,
                            color: AppColors.muted,
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            first.name,
                            style: const TextStyle(
                              fontSize: 16,
                              fontWeight: FontWeight.w700,
                              color: AppColors.ink,
                            ),
                          ),
                          Text(
                            first.country,
                            style: const TextStyle(
                              fontSize: 14,
                              color: AppColors.grey,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              const SizedBox(height: 16),
              const Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Icon(Icons.info_outline, size: 18, color: AppColors.grey),
                  SizedBox(width: 6),
                  Expanded(
                    child: Text(
                      'Chạm ngày bắt đầu, rồi chạm ngày kết thúc. Đi trong ngày thì chạm cùng một ngày hai lần.',
                      style: TextStyle(fontSize: 14, color: AppColors.grey),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 16),
              // Điều hướng tháng.
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  IconButton(
                    icon: const Icon(Icons.chevron_left, size: 28),
                    color: AppColors.ink,
                    onPressed: () => setState(() {
                      _shownMonth = DateTime(
                        _shownMonth.year,
                        _shownMonth.month - 1,
                        1,
                      );
                    }),
                  ),
                  Text(
                    'tháng ${_shownMonth.month} năm ${_shownMonth.year}',
                    style: const TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.w700,
                      color: AppColors.ink,
                    ),
                  ),
                  IconButton(
                    icon: const Icon(Icons.chevron_right, size: 28),
                    color: AppColors.ink,
                    onPressed: () => setState(() {
                      _shownMonth = DateTime(
                        _shownMonth.year,
                        _shownMonth.month + 1,
                        1,
                      );
                    }),
                  ),
                ],
              ),
              const SizedBox(height: 8),
              // Header thứ.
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
              _buildCalendarGrid(),
            ],
          ),
        ),
      ],
    );
  }

  Widget _buildCalendarGrid() {
    final year = _shownMonth.year;
    final month = _shownMonth.month;
    final daysInMonth = DateTime(year, month + 1, 0).day;
    // DateTime.weekday: T2=1 … CN=7. Lưới bắt đầu từ CN → offset = weekday % 7.
    final leadingBlanks = DateTime(year, month, 1).weekday % 7;
    final cells = <Widget>[];
    for (var i = 0; i < leadingBlanks; i++) {
      cells.add(const SizedBox.shrink());
    }
    for (var day = 1; day <= daysInMonth; day++) {
      cells.add(_buildDayCell(DateTime(year, month, day)));
    }
    return GridView.count(
      shrinkWrap: true,
      physics: const NeverScrollableScrollPhysics(),
      crossAxisCount: 7,
      mainAxisSpacing: 4,
      crossAxisSpacing: 4,
      childAspectRatio: 1,
      children: cells,
    );
  }

  Widget _buildDayCell(DateTime day) {
    final isToday = day == _today;
    final isStart = day == _startDate;
    final isEnd = day == _endDate;
    final inRange = _startDate != null &&
        _endDate != null &&
        day.isAfter(_startDate!) &&
        day.isBefore(_endDate!);
    final isEndpoint = isStart || isEnd;

    Color? background;
    Color? borderColor;
    Color textColor = AppColors.ink;
    if (isEndpoint) {
      background = AppColors.accent;
      textColor = Colors.white;
    } else if (inRange) {
      background = AppColors.accentSoft;
    } else if (isToday) {
      borderColor = AppColors.grey;
    }

    return InkWell(
      onTap: () => _onDayTap(day),
      customBorder: const CircleBorder(),
      child: Container(
        decoration: BoxDecoration(
          color: background,
          shape: BoxShape.circle,
          border: borderColor != null
              ? Border.all(color: borderColor)
              : null,
        ),
        child: Center(
          child: Text(
            '${day.day}',
            style: TextStyle(
              fontSize: 15,
              fontWeight:
                  isEndpoint ? FontWeight.w800 : FontWeight.w500,
              color: textColor,
            ),
          ),
        ),
      ),
    );
  }

  // ================= Bước 3: Ngân sách (phone_18) =================

  Widget _buildStep3() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Text(
          'Tiền tệ',
          style: TextStyle(
            fontSize: 16,
            fontWeight: FontWeight.w700,
            color: AppColors.ink,
          ),
        ),
        const SizedBox(height: 8),
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(12),
            border: Border.all(color: const Color(0xFFE5E7EB)),
          ),
          child: const Row(
            children: [
              Icon(Icons.monetization_on_outlined, color: AppColors.grey),
              SizedBox(width: 10),
              Expanded(
                child: Text(
                  '₫ VND - Việt Nam Đồng',
                  style: TextStyle(
                    fontSize: 15,
                    fontWeight: FontWeight.w600,
                    color: AppColors.ink,
                  ),
                ),
              ),
              Icon(Icons.keyboard_arrow_down, color: AppColors.grey),
            ],
          ),
        ),
        const SizedBox(height: 20),
        const Text(
          'Ngân sách (không bắt buộc)',
          style: TextStyle(
            fontSize: 16,
            fontWeight: FontWeight.w700,
            color: AppColors.ink,
          ),
        ),
        const SizedBox(height: 8),
        TextField(
          controller: _budgetController,
          keyboardType: TextInputType.number,
          inputFormatters: [FilteringTextInputFormatter.digitsOnly],
          onChanged: (_) => setState(() {}),
          decoration: InputDecoration(
            hintText: 'Nhập số tiền',
            hintStyle: const TextStyle(color: AppColors.muted),
            prefixIcon: const Icon(
              Icons.account_balance_wallet_outlined,
              color: AppColors.grey,
            ),
            suffixText: 'VND',
            suffixStyle: const TextStyle(
              fontWeight: FontWeight.w700,
              color: AppColors.grey,
            ),
            filled: true,
            fillColor: Colors.white,
            contentPadding: const EdgeInsets.symmetric(vertical: 14),
            border: OutlineInputBorder(
              borderRadius: BorderRadius.circular(12),
              borderSide: const BorderSide(color: Color(0xFFE5E7EB)),
            ),
            enabledBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(12),
              borderSide: const BorderSide(color: Color(0xFFE5E7EB)),
            ),
            focusedBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(12),
              borderSide: const BorderSide(color: AppColors.accent),
            ),
          ),
        ),
        const SizedBox(height: 16),
        // Chip nhanh: 2 cột + 1 (5 chip từ MockData.budgetQuickChips).
        GridView.builder(
          shrinkWrap: true,
          physics: const NeverScrollableScrollPhysics(),
          gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
            crossAxisCount: 2,
            mainAxisSpacing: 10,
            crossAxisSpacing: 10,
            childAspectRatio: 3.2,
          ),
          itemCount: MockData.budgetQuickChips.length,
          itemBuilder: (context, index) {
            final chip = MockData.budgetQuickChips[index];
            final selected = _budgetController.text.isNotEmpty &&
                _groupDigits(
                      int.tryParse(_budgetController.text) ?? 0,
                    ) ==
                    chip.replaceAll(' VND', '');
            return InkWell(
              onTap: () => _applyQuickChip(chip),
              borderRadius: BorderRadius.circular(24),
              child: Container(
                decoration: BoxDecoration(
                  color: selected ? AppColors.accentSoft : Colors.white,
                  borderRadius: BorderRadius.circular(24),
                  border: Border.all(
                    color: selected
                        ? AppColors.accent
                        : const Color(0xFFE5E7EB),
                    width: selected ? 1.5 : 1,
                  ),
                ),
                child: Center(
                  child: Text(
                    chip,
                    style: TextStyle(
                      fontSize: 14,
                      fontWeight: FontWeight.w600,
                      color: selected ? AppColors.accent : AppColors.ink,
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

  // ================= Bước 4: Xem lại (SUY LUẬN — không có ảnh thật) =================

  Widget _buildStep4() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Text(
          'Xem lại chuyến đi của bạn',
          style: TextStyle(
            fontSize: 17,
            fontWeight: FontWeight.w700,
            color: AppColors.ink,
          ),
        ),
        const SizedBox(height: 16),
        Container(
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: const Color(0xFFE5E7EB)),
            boxShadow: AppColors.cardShadow,
          ),
          child: Column(
            children: [
              _SummaryRow(
                icon: Icons.place_outlined,
                label: 'Điểm đến',
                value: _selected
                    .asMap()
                    .entries
                    .map((e) => '${e.key + 1}. ${e.value.name}')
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
        const SizedBox(height: 12),
        const Text(
          'Kiểm tra lại thông tin trước khi tạo chuyến đi.',
          style: TextStyle(fontSize: 13, color: AppColors.grey),
        ),
      ],
    );
  }

  // ================= Thanh nút dưới =================

  Widget _buildBottomBar() {
    final pinkButton = Expanded(
      child: ElevatedButton(
        onPressed: _canContinue
            ? (_step == 3 ? _createTrip : _next)
            : null,
        style: ElevatedButton.styleFrom(
          backgroundColor: AppColors.accent,
          disabledBackgroundColor: const Color(0xFFE5E7EB),
          foregroundColor: Colors.white,
          disabledForegroundColor: AppColors.grey,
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

    // Bước 1 (phone_15): chỉ có nút "Tiếp tục" full-width.
    if (_step == 0) {
      return Container(
        padding: const EdgeInsets.fromLTRB(24, 8, 24, 16),
        child: Row(children: [pinkButton]),
      );
    }
    return Container(
      padding: const EdgeInsets.fromLTRB(24, 8, 24, 16),
      child: Row(
        children: [
          Expanded(
            child: OutlinedButton(
              onPressed: _back,
              style: OutlinedButton.styleFrom(
                foregroundColor: AppColors.ink,
                side: const BorderSide(color: Color(0xFFD1D5DB)),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(28),
                ),
                padding: const EdgeInsets.symmetric(vertical: 14),
              ),
              child: const Text(
                '← Quay lại',
                style: TextStyle(fontSize: 16, fontWeight: FontWeight.w700),
              ),
            ),
          ),
          const SizedBox(width: 12),
          pinkButton,
        ],
      ),
    );
  }
}

class _WeekdayLabel extends StatelessWidget {
  const _WeekdayLabel(this.label);
  final String label;

  @override
  Widget build(BuildContext context) {
    return Expanded(
      child: Center(
        child: Text(
          label,
          style: const TextStyle(
            fontSize: 13,
            fontWeight: FontWeight.w600,
            color: AppColors.grey,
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
        Icon(icon, size: 20, color: AppColors.grey),
        const SizedBox(width: 12),
        SizedBox(
          width: 84,
          child: Text(
            label,
            style: const TextStyle(fontSize: 14, color: AppColors.grey),
          ),
        ),
        Expanded(
          child: Text(
            value,
            style: const TextStyle(
              fontSize: 15,
              fontWeight: FontWeight.w600,
              color: AppColors.ink,
            ),
          ),
        ),
      ],
    );
  }
}
