import 'package:flutter_test/flutter_test.dart';
import 'package:goroute_fe/features/trip_detail/presentation/shared_trip_screen.dart';
import 'package:goroute_fe/shared/widgets/app_images.dart';

void main() {
  group('photoForStop', () {
    test('sân bay dùng ảnh phương tiện, tuyệt đối không dùng ảnh đồ ăn', () {
      final photo = photoForStop('Cảng hàng không Quốc tế...', 0);
      expect(photo, AppImages.hanoiTrainStreet);
      expect(photo, isNot(AppImages.bunCha));
      expect(photo, isNot(AppImages.pho));
      expect(photo, isNot(AppImages.seafood));
      expect(photo, isNot(AppImages.coffee));
    });

    test('khách sạn Melia Vinpearl dùng ảnh resort', () {
      expect(photoForStop('Meliá Vinpearl Hue', 6), AppImages.resortPool);
    });

    test('di tích: Thiên Mụ Pagoda -> chùa, Lăng vua Tự Đức -> di tích', () {
      expect(photoForStop('Thiên Mụ Pagoda', 7), AppImages.hueTemple);
      expect(
        photoForStop('Lăng vua Tự Đức - ...', 3),
        isIn([AppImages.hueTemple, AppImages.hueCitadel]),
      );
    });

    test('quán ăn dùng ảnh món ăn', () {
      const foodPhotos = [
        AppImages.bunCha,
        AppImages.pho,
        AppImages.seafood,
        AppImages.coffee,
      ];
      expect(photoForStop('Cơm niêu Chạn', 5), isIn(foodPhotos));
      expect(photoForStop('Quán Hương - Bèo ...', 1), isIn(foodPhotos));
    });

    test('stop lạ không khớp từ khóa -> fallback xoay vòng trong _stopPhotos',
        () {
      // _stopPhotos gồm đúng các hằng này (xem shared_trip_screen.dart).
      const stopPhotos = [
        AppImages.hueTemple,
        AppImages.bunCha,
        AppImages.hueCitadel,
        AppImages.hoiAnLanterns,
        AppImages.pho,
        AppImages.resortPool,
        AppImages.seafood,
        AppImages.coffee,
      ];
      expect(photoForStop('Làng hương Thủy Xuân', 4), isIn(stopPhotos));
      // Fallback xoay vòng theo index: index khác nhau cho ảnh khác nhau
      // trong danh sách (trừ khi trùng ảnh trong list).
      expect(photoForStop('Làng hương Thủy Xuân', 0), AppImages.hueTemple);
      expect(photoForStop('Làng hương Thủy Xuân', 1), AppImages.bunCha);
    });

    test('đủ 10 stop ngày 1 thật đều map đúng ngữ nghĩa', () {
      expect(photoForStop('Cảng hàng không Quốc tế...', 0),
          AppImages.hanoiTrainStreet);
      expect(photoForStop('Quán Hương - Bèo ...', 1), AppImages.bunCha);
      expect(photoForStop('Cung An Định', 2), AppImages.hueCitadel);
      expect(photoForStop('Lăng vua Tự Đức - ...', 3), AppImages.hueCitadel);
      expect(photoForStop('Làng hương Thủy Xuân', 4), AppImages.hoiAnLanterns);
      expect(photoForStop('Cơm niêu Chạn', 5), AppImages.bunCha);
      expect(photoForStop('Meliá Vinpearl Hue', 6), AppImages.resortPool);
      expect(photoForStop('Thiên Mụ Pagoda', 7), AppImages.hueTemple);
      expect(photoForStop('Ốc triều thủy', 8), AppImages.seafood);
      expect(photoForStop('Chè Hẻm', 9), AppImages.bunCha);
    });
  });
}
