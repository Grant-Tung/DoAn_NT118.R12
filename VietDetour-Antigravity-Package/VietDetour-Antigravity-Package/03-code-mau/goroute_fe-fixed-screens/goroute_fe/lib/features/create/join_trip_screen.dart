import 'package:flutter/material.dart';
import '../../core/theme/app_colors.dart';
import '../../shared/widgets/toast.dart';

/// Tham gia chuyến đi — MÀN HÌNH SUY LUẬN, không có ảnh thật
/// (chỉ biết đây là 1 trong 4 mục của menu nút +, audit mục 18).
/// Nhập mã/link mời hoặc quét mã QR (khung QR giả vẽ bằng lưới ô vuông).
class JoinTripScreen extends StatefulWidget {
  const JoinTripScreen({super.key});

  @override
  State<JoinTripScreen> createState() => _JoinTripScreenState();
}

class _JoinTripScreenState extends State<JoinTripScreen> {
  final TextEditingController _codeController = TextEditingController();

  @override
  void dispose() {
    _codeController.dispose();
    super.dispose();
  }

  // Lưới QR giả 21x21, pattern cố định (deterministic).
  bool _qrDark(int r, int c) {
    bool finder(int fr, int fc) {
      if (r < fr || r >= fr + 7 || c < fc || c >= fc + 7) return false;
      final lr = r - fr;
      final lc = c - fc;
      return lr == 0 ||
          lr == 6 ||
          lc == 0 ||
          lc == 6 ||
          (lr >= 2 && lr <= 4 && lc >= 2 && lc <= 4);
    }

    if (finder(0, 0) || finder(0, 14) || finder(14, 0)) return true;
    return (r * 31 + c * 17) % 7 < 3;
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.white,
      appBar: AppBar(
        backgroundColor: Colors.white,
        elevation: 0,
        leading: IconButton(
          icon: const Icon(Icons.arrow_back, color: AppColors.ink),
          onPressed: () => Navigator.of(context).pop(),
        ),
        title: const Text(
          'Tham gia chuyến đi',
          style: TextStyle(
            fontSize: 18,
            fontWeight: FontWeight.w800,
            color: AppColors.ink,
          ),
        ),
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(24, 16, 24, 40),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            // Ô nhập mã / link mời.
            TextField(
              controller: _codeController,
              decoration: InputDecoration(
                hintText: 'Nhập mã chuyến đi hoặc dán link mời',
                hintStyle: const TextStyle(color: AppColors.muted),
                filled: true,
                fillColor: const Color(0xFFF5F5F9),
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(16),
                  borderSide: BorderSide.none,
                ),
                contentPadding: const EdgeInsets.symmetric(
                  horizontal: 16,
                  vertical: 16,
                ),
              ),
            ),
            const SizedBox(height: 16),
            GestureDetector(
              onTap: () => showAddedToast(
                context,
                message: 'Đã gửi yêu cầu tham gia',
              ),
              child: Container(
                height: 52,
                decoration: BoxDecoration(
                  color: AppColors.accent,
                  borderRadius: BorderRadius.circular(26),
                ),
                child: const Center(
                  child: Text(
                    'Tham gia',
                    style: TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.w700,
                      color: Colors.white,
                    ),
                  ),
                ),
              ),
            ),
            const SizedBox(height: 32),
            const Center(
              child: Text(
                'Hoặc quét mã QR của chuyến đi',
                style: TextStyle(fontSize: 14, color: AppColors.grey),
              ),
            ),
            const SizedBox(height: 16),
            // Khung giả mã QR.
            Center(
              child: Container(
                width: 240,
                height: 240,
                padding: const EdgeInsets.all(16),
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(16),
                  border: Border.all(color: const Color(0xFFE5E7EB)),
                  boxShadow: AppColors.cardShadow,
                ),
                child: GridView.builder(
                  physics: const NeverScrollableScrollPhysics(),
                  gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                    crossAxisCount: 21,
                    mainAxisSpacing: 1,
                    crossAxisSpacing: 1,
                  ),
                  itemCount: 21 * 21,
                  itemBuilder: (context, index) {
                    final r = index ~/ 21;
                    final c = index % 21;
                    return Container(
                      color: _qrDark(r, c) ? AppColors.ink : Colors.white,
                    );
                  },
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
