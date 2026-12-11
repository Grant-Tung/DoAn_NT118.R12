import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../../core/theme/app_colors.dart';
import '../../trip_detail/data/trip_models.dart';

/// Tỷ giá tham khảo cố định (VND cho 1 đơn vị ngoại tệ) — khớp bảng
/// tỷ giá mẫu đang dùng ở Ví (`MockSettlementRepository`) để mọi màn
/// quy đổi cho cùng một kết quả. Chỉ để tham khảo khi nhập chi tiêu;
/// màn chính của app vẫn tính bằng VND.
const referenceRatesVndPerUnit = <String, double>{
  'USD': 25000,
  'EUR': 27000,
  'JPY': 170,
  'KRW': 19,
  'THB': 720,
  'SGD': 18600,
};

const _currencyMeta = <String, (String symbol, String name, int decimals)>{
  'USD': ('\$', 'Đô la Mỹ', 2),
  'EUR': ('€', 'Euro', 2),
  'JPY': ('¥', 'Yên Nhật', 0),
  'KRW': ('₩', 'Won Hàn Quốc', 0),
  'THB': ('฿', 'Baht Thái', 2),
  'SGD': ('\$', 'Đô la Singapore', 2),
};

/// Ngoại tệ -> VND theo tỷ giá tham khảo (làm tròn tới đồng).
int convertForeignToVnd(double amount, String currency) {
  final rate = referenceRatesVndPerUnit[currency];
  if (rate == null || amount <= 0) return 0;
  return (amount * rate).round();
}

/// VND -> ngoại tệ theo tỷ giá tham khảo.
double convertVndToForeign(int vnd, String currency) {
  final rate = referenceRatesVndPerUnit[currency];
  if (rate == null || vnd <= 0) return 0;
  return vnd / rate;
}

/// Mở sheet "Quy đổi nhanh". Trả về số tiền VND người dùng chọn dùng
/// (nút "Dùng số tiền này"), hoặc null nếu đóng sheet.
Future<int?> showCurrencyConverterSheet(
  BuildContext context, {
  int? initialVnd,
}) {
  return showModalBottomSheet<int>(
    context: context,
    isScrollControlled: true,
    backgroundColor: AppColors.cardBg(context),
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
    ),
    builder: (_) => _CurrencyConverterSheet(initialVnd: initialVnd),
  );
}

class _CurrencyConverterSheet extends StatefulWidget {
  const _CurrencyConverterSheet({this.initialVnd});

  final int? initialVnd;

  @override
  State<_CurrencyConverterSheet> createState() =>
      _CurrencyConverterSheetState();
}

class _CurrencyConverterSheetState extends State<_CurrencyConverterSheet> {
  String _currency = 'USD';
  final _foreignCtrl = TextEditingController();
  final _vndCtrl = TextEditingController();

  int get _decimals => _currencyMeta[_currency]!.$3;

  int get _vndValue =>
      int.tryParse(_vndCtrl.text.replaceAll(RegExp(r'\D'), '')) ?? 0;

  @override
  void initState() {
    super.initState();
    final initial = widget.initialVnd ?? 0;
    if (initial > 0) {
      _vndCtrl.text = '$initial';
      _foreignCtrl.text = _formatForeign(
        convertVndToForeign(initial, _currency),
      );
    }
  }

  @override
  void dispose() {
    _foreignCtrl.dispose();
    _vndCtrl.dispose();
    super.dispose();
  }

  String _formatForeign(double value) {
    if (value <= 0) return '';
    var text = value.toStringAsFixed(_decimals);
    if (text.contains('.')) {
      text = text.replaceFirst(RegExp(r'0+$'), '');
      text = text.replaceFirst(RegExp(r'\.$'), '');
    }
    return text.replaceAll('.', ',');
  }

  double _parseForeign(String raw) =>
      double.tryParse(raw.trim().replaceAll('.', '').replaceAll(',', '.')) ?? 0;

  void _onForeignChanged(String raw) {
    final vnd = convertForeignToVnd(_parseForeign(raw), _currency);
    _vndCtrl.text = vnd > 0 ? '$vnd' : '';
    setState(() {});
  }

  void _onVndChanged(String raw) {
    final vnd = int.tryParse(raw.replaceAll(RegExp(r'\D'), '')) ?? 0;
    _foreignCtrl.text = _formatForeign(convertVndToForeign(vnd, _currency));
    setState(() {});
  }

  void _selectCurrency(String code) {
    setState(() => _currency = code);
    // Giữ nguyên phía VND (tiền chính của app), tính lại ngoại tệ.
    _foreignCtrl.text = _formatForeign(convertVndToForeign(_vndValue, code));
  }

  @override
  Widget build(BuildContext context) {
    final meta = _currencyMeta[_currency]!;
    final rate = referenceRatesVndPerUnit[_currency]!;
    return SafeArea(
      child: SingleChildScrollView(
        padding: EdgeInsets.fromLTRB(
          20,
          16,
          20,
          MediaQuery.of(context).viewInsets.bottom + 20,
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            const Text(
              'Quy đổi nhanh',
              style: TextStyle(fontSize: 18, fontWeight: FontWeight.w800),
            ),
            const SizedBox(height: 4),
            Text(
              'Tỷ giá tham khảo — màn chính vẫn tính bằng VND.',
              style: TextStyle(
                fontSize: 13,
                color: AppColors.textSecondary(context),
              ),
            ),
            const SizedBox(height: 14),
            Wrap(
              spacing: 8,
              runSpacing: 6,
              children: [
                for (final code in referenceRatesVndPerUnit.keys)
                  ChoiceChip(
                    label: Text(code),
                    selected: code == _currency,
                    selectedColor: AppColors.primary.withValues(alpha: 0.16),
                    onSelected: (_) => _selectCurrency(code),
                  ),
              ],
            ),
            const SizedBox(height: 14),
            TextField(
              key: const ValueKey('fx_foreign_field'),
              controller: _foreignCtrl,
              keyboardType: const TextInputType.numberWithOptions(
                decimal: true,
              ),
              inputFormatters: [
                FilteringTextInputFormatter.allow(RegExp(r'[0-9.,]')),
              ],
              onChanged: _onForeignChanged,
              decoration: InputDecoration(
                labelText: 'Số tiền $_currency (${meta.$2})',
                prefixText: '${meta.$1} ',
                border: const OutlineInputBorder(),
              ),
            ),
            const Padding(
              padding: EdgeInsets.symmetric(vertical: 6),
              child: Icon(Icons.swap_vert, size: 20),
            ),
            TextField(
              key: const ValueKey('fx_vnd_field'),
              controller: _vndCtrl,
              keyboardType: TextInputType.number,
              inputFormatters: [FilteringTextInputFormatter.digitsOnly],
              onChanged: _onVndChanged,
              decoration: const InputDecoration(
                labelText: 'Số tiền VND',
                prefixText: '₫ ',
                border: OutlineInputBorder(),
              ),
            ),
            const SizedBox(height: 10),
            Text(
              '1 $_currency ≈ ${formatVndExact(rate.round())} '
              '(tỷ giá tham khảo)',
              style: TextStyle(
                fontSize: 13,
                color: AppColors.textSecondary(context),
              ),
            ),
            const SizedBox(height: 16),
            Row(
              children: [
                Expanded(
                  child: OutlinedButton(
                    onPressed: () => Navigator.pop(context),
                    style: OutlinedButton.styleFrom(
                      padding: const EdgeInsets.symmetric(vertical: 14),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(999),
                      ),
                    ),
                    child: const Text('Đóng'),
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: FilledButton(
                    onPressed: _vndValue > 0
                        ? () => Navigator.pop(context, _vndValue)
                        : null,
                    style: FilledButton.styleFrom(
                      backgroundColor: AppColors.primaryFilled,
                      padding: const EdgeInsets.symmetric(vertical: 14),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(999),
                      ),
                    ),
                    child: const Text(
                      'Dùng số tiền này',
                      style: TextStyle(fontWeight: FontWeight.w700),
                    ),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
