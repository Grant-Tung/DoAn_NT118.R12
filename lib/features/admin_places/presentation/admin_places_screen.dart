import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/theme/app_colors.dart';
import '../../../shared/widgets/animated_widgets.dart';
import '../../../shared/widgets/app_image.dart';
import '../../../shared/widgets/app_ui_widgets.dart';
import '../../auth/application/auth_provider.dart';
import '../application/admin_places_provider.dart';
import '../data/admin_places_repository.dart';

/// Màn admin tối giản: tìm địa điểm rồi chạm để sửa mô tả + ảnh.
///
/// Chỉ tài khoản admin (role == "admin") mới thấy lối vào ở Cài đặt.
/// Vào thẳng bằng deep link mà không phải admin thì chỉ thấy thông báo
/// (server vẫn chặn 403 khi gọi PATCH).
class AdminPlacesScreen extends ConsumerStatefulWidget {
  const AdminPlacesScreen({super.key});

  @override
  ConsumerState<AdminPlacesScreen> createState() => _AdminPlacesScreenState();
}

class _AdminPlacesScreenState extends ConsumerState<AdminPlacesScreen> {
  final _searchController = TextEditingController();
  Timer? _debounce;

  @override
  void initState() {
    super.initState();
    // Nút × chỉ hiện khi ô tìm kiếm có chữ — TextField không tự rebuild
    // khi controller đổi nên phải lắng nghe để cập nhật suffixIcon.
    _searchController.addListener(() {
      if (mounted) setState(() {});
    });
    Future.microtask(() {
      if (mounted && (ref.read(authProvider).user?.isAdmin ?? false)) {
        ref.read(adminPlacesProvider.notifier).search('');
      }
    });
  }

  @override
  void dispose() {
    _debounce?.cancel();
    _searchController.dispose();
    super.dispose();
  }

  void _onQueryChanged(String query) {
    _debounce?.cancel();
    _debounce = Timer(const Duration(milliseconds: 400), () {
      if (mounted) ref.read(adminPlacesProvider.notifier).search(query);
    });
  }

  @override
  Widget build(BuildContext context) {
    final isAdmin = ref.watch(authProvider).user?.isAdmin ?? false;
    final state = ref.watch(adminPlacesProvider);
    return Scaffold(
      backgroundColor: AppColors.settingsScreenBg(context),
      appBar: AppBar(
        backgroundColor: AppColors.settingsScreenBg(context),
        elevation: 0,
        scrolledUnderElevation: 0,
        leading: IconButton(
          icon: Icon(Icons.arrow_back, color: AppColors.textPrimary(context)),
          onPressed: () => context.pop(),
        ),
        title: Text(
          'Quản trị địa điểm',
          style: TextStyle(
            fontSize: 20,
            fontWeight: FontWeight.w800,
            color: AppColors.textPrimary(context),
          ),
        ),
      ),
      body: !isAdmin
          ? const Center(
              child: Padding(
                padding: EdgeInsets.all(24),
                child: Text(
                  'Chỉ tài khoản admin mới xem được mục này.',
                  textAlign: TextAlign.center,
                ),
              ),
            )
          : Column(
              children: [
                Padding(
                  padding: const EdgeInsets.fromLTRB(16, 8, 16, 8),
                  child: TextField(
                    controller: _searchController,
                    onChanged: _onQueryChanged,
                    decoration: InputDecoration(
                      hintText: 'Tìm địa điểm theo tên, thành phố...',
                      prefixIcon: const Icon(Icons.search),
                      suffixIcon: _searchController.text.isEmpty
                          ? null
                          : IconButton(
                              icon: const Icon(Icons.clear),
                              onPressed: () {
                                _searchController.clear();
                                _onQueryChanged('');
                              },
                            ),
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(12),
                      ),
                      filled: true,
                      fillColor: AppColors.cardBg(context),
                    ),
                  ),
                ),
                if (state.error != null)
                  Padding(
                    padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
                    child: Row(
                      children: [
                        Expanded(
                          child: Text(
                            state.error!,
                            style: const TextStyle(
                              color: AppColors.dangerRed,
                            ),
                          ),
                        ),
                        const SizedBox(width: 8),
                        OutlinedButton(
                          onPressed: () => ref
                              .read(adminPlacesProvider.notifier)
                              .search(_searchController.text),
                          child: const Text('Thử lại'),
                        ),
                      ],
                    ),
                  ),
                Expanded(
                  child: state.isLoading && state.results.isEmpty
                      ? ListView.builder(
                          padding: const EdgeInsets.symmetric(horizontal: 16),
                          itemCount: 5,
                          itemBuilder: (context, _) => const Padding(
                            padding: EdgeInsets.only(bottom: 12),
                            child: Row(
                              children: [
                                SkeletonBox(
                                  width: 56,
                                  height: 56,
                                  borderRadius: 8,
                                ),
                                SizedBox(width: 12),
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      SkeletonBox(
                                        width: double.infinity,
                                        height: 14,
                                      ),
                                      SizedBox(height: 8),
                                      SkeletonBox(width: 140, height: 12),
                                    ],
                                  ),
                                ),
                              ],
                            ),
                          ),
                        )
                      : state.results.isEmpty
                      ? AppEmptyState(
                          icon: Icons.search_off_outlined,
                          title: 'Không tìm thấy địa điểm nào',
                          subtitle: _searchController.text.trim().isEmpty
                              ? 'Chưa có địa điểm nào trong hệ thống.'
                              : 'Thử từ khóa khác, ví dụ tên địa điểm hoặc thành phố.',
                          actionLabel:
                              _searchController.text.trim().isEmpty
                              ? null
                              : 'Xóa tìm kiếm',
                          onAction: _searchController.text.trim().isEmpty
                              ? null
                              : () {
                                  _searchController.clear();
                                  _onQueryChanged('');
                                },
                        )
                      : ListView.builder(
                          itemCount: state.results.length,
                          itemBuilder: (context, index) {
                            final place = state.results[index];
                            final thumb = place.gallery.isNotEmpty
                                ? place.gallery.first
                                : place.image;
                            return ListTile(
                              leading: ClipRRect(
                                borderRadius: BorderRadius.circular(8),
                                child: AppImage(
                                  path: resolvePlaceImageUrl(thumb),
                                  width: 56,
                                  height: 56,
                                ),
                              ),
                              title: Text(
                                place.name,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                              ),
                              subtitle: Text(
                                '${place.city} • ${place.category}',
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                              ),
                              trailing: const Icon(Icons.chevron_right),
                              onTap: () async {
                                // Sau khi lưu ở màn sửa thì tải lại danh
                                // sách để thấy dữ liệu mới ngay.
                                final saved = await context.push<bool>(
                                  '/admin/places/${place.id}',
                                  extra: place,
                                );
                                if (saved == true && context.mounted) {
                                  ref
                                      .read(adminPlacesProvider.notifier)
                                      .search(_searchController.text);
                                }
                              },
                            );
                          },
                        ),
                ),
              ],
            ),
    );
  }
}
