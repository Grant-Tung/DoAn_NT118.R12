import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:travelplanner/shared/widgets/photo_viewer.dart';

void main() {
  testWidgets(
    'PhotoViewer: hiện "1 / 2", lướt sang ảnh 2 đổi "2 / 2", đóng không crash',
    (tester) async {
      await tester.pumpWidget(
        const MaterialApp(
          home: PhotoViewerScreen(
            args: PhotoViewerArgs(
              images: [
                'assets/images/places/hanoi_lake.jpg',
                'assets/images/places/hanoi_old.jpg',
              ],
              title: 'Setoka',
              subtitle: '5 thg 12, 2026 13:12',
              placeName: 'Tiệm Ăn Rơm',
              placeAddress: '83 Trạng Trình, Lâm Viên - Đà Lạt, Lâm Đồng',
              placeRating: 4.8,
              placeReviewCount: 744,
            ),
          ),
        ),
      );
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 300));

      expect(find.text('1 / 2'), findsOneWidget);
      expect(find.text('Tiệm Ăn Rơm'), findsOneWidget);
      expect(find.text('4.8 ★ (744)'), findsOneWidget);

      // Vuốt ngang sang ảnh 2.
      await tester.fling(find.byType(PageView), const Offset(-400, 0), 1000);
      await tester.pumpAndSettle();
      expect(find.text('2 / 2'), findsOneWidget);

      // Vuốt ngược về ảnh 1.
      await tester.fling(find.byType(PageView), const Offset(400, 0), 1000);
      await tester.pumpAndSettle();
      expect(find.text('1 / 2'), findsOneWidget);

      // Nút X đóng không crash (pop trên MaterialApp home thì không làm gì).
      await tester.tap(find.byIcon(Icons.close));
      await tester.pump();
    },
  );

  testWidgets('PhotoViewer: không có ảnh thì báo rõ, không crash', (
    tester,
  ) async {
    await tester.pumpWidget(
      const MaterialApp(
        home: PhotoViewerScreen(args: PhotoViewerArgs(images: [])),
      ),
    );
    await tester.pump();
    expect(find.text('Không có ảnh để xem'), findsOneWidget);
  });
}
