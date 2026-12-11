import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/theme/app_colors.dart';
import '../../../shared/widgets/app_image.dart';
import '../../../shared/widgets/app_toast.dart';
import '../../../shared/widgets/app_ui_widgets.dart';
import '../../explore/application/explore_provider.dart';
import '../../explore/data/explore_models.dart';
import '../../explore/data/mock_catalog.dart';
import '../application/saved_items_provider.dart';
import '../data/saved_items_models.dart';

/// Bộ sưu tập đã lưu.
/// Danh mục qua `/saved-categories` (tạo + liệt kê), địa điểm qua
/// `/saved-places/overview` + `/recent` + `POST /saved-places` +
/// `/saved-places/remove`. Đổi tên/xóa danh mục lưu ngay trên máy
/// (`tp_v1_saved_categories`), xóa thì địa điểm trong danh mục
/// chuyển về "Chưa phân loại".
class SavedCollectionsScreen extends ConsumerWidget {
  const SavedCollectionsScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final state = ref.watch(savedItemsProvider);
    final explore = ref.watch(exploreProvider);
    final placesById = {for (final p in explore.places) p.id: p};

    return Scaffold(
      appBar: AppBar(title: const Text('Bộ sưu tập đã lưu')),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () => _openCreateCategoryDialog(context, ref),
        icon: const Icon(Icons.create_new_folder_outlined),
        label: const Text('Danh mục mới'),
      ),
      body: RefreshIndicator(
        onRefresh: () => ref.read(savedItemsProvider.notifier).loadAll(),
        child: ListView(
          padding: const EdgeInsets.all(16),
          children: [
            if (state.isLoading && state.entries.isEmpty)
              const Center(child: CircularProgressIndicator())
            else if (state.error != null && state.entries.isEmpty)
              Center(child: Text(state.error!))
            else ...[
              Text(
                'Tổng ${state.overview?.total ?? state.entries.length} '
                'địa điểm đã lưu · ${state.categories.length} danh mục',
                style: TextStyle(
                  fontSize: 14,
                  color: AppColors.textSecondary(context),
                ),
              ),
              const SizedBox(height: 12),
              ...state.categories.map(
                (c) => _CategorySection(
                  title: c.name,
                  category: c,
                  entries: state.entries
                      .where((e) => e.categoryId == c.id)
                      .toList(),
                  placesById: placesById,
                ),
              ),
              _CategorySection(
                title: 'Chưa phân loại',
                entries: state.entries
                    .where((e) => e.categoryId == null)
                    .toList(),
                placesById: placesById,
              ),
              if (state.entries.isEmpty)
                const Padding(
                  padding: EdgeInsets.symmetric(vertical: 32),
                  child: Center(
                    child: Text(
                      'Chưa lưu địa điểm nào. Mở Chi tiết địa điểm rồi '
                      'chọn "Lưu hoặc thêm" nhé.',
                    ),
                  ),
                ),
            ],
          ],
        ),
      ),
    );
  }

  void _openCreateCategoryDialog(BuildContext context, WidgetRef ref) {
    final ctrl = TextEditingController();
    showDialog<void>(
      context: context,
      builder: (dCtx) => AlertDialog(
        title: const Text('Danh mục mới'),
        content: TextField(
          controller: ctrl,
          autofocus: true,
          decoration: const InputDecoration(
            hintText: 'VD: Muốn đi, Đã đi, Ăn ngon…',
            border: OutlineInputBorder(),
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dCtx).pop(),
            child: const Text('Hủy'),
          ),
          FilledButton(
            onPressed: () async {
              final name = ctrl.text.trim();
              if (name.isEmpty) return;
              Navigator.of(dCtx).pop();
              final err = await ref
                  .read(savedItemsProvider.notifier)
                  .createCategory(name);
              if (!context.mounted) return;
              showTopAppToast(context, err ?? 'Đã tạo danh mục "$name".');
            },
            child: const Text('Tạo'),
          ),
        ],
      ),
    );
  }
}

class _CategorySection extends ConsumerWidget {
  const _CategorySection({
    required this.title,
    required this.entries,
    required this.placesById,
    this.category,
  });

  final String title;

  /// Danh mục thật của mục này; null với mục "Chưa phân loại"
  /// (không đổi tên/xóa được).
  final SavedCategory? category;
  final List<SavedPlaceEntry> entries;
  final Map<String, PlaceSummary> placesById;

  void _showSnackBar(BuildContext context, String message) {
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(message)));
  }

  void _openRenameDialog(
    BuildContext context,
    WidgetRef ref,
    SavedCategory category,
  ) {
    final ctrl = TextEditingController(text: category.name);
    ctrl.selection = TextSelection(
      baseOffset: 0,
      extentOffset: ctrl.text.length,
    );
    showDialog<void>(
      context: context,
      builder: (dCtx) => AlertDialog(
        title: const Text('Đổi tên danh mục'),
        content: TextField(
          controller: ctrl,
          autofocus: true,
          decoration: const InputDecoration(
            hintText: 'Tên danh mục mới',
            border: OutlineInputBorder(),
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dCtx).pop(),
            child: const Text('Hủy'),
          ),
          FilledButton(
            onPressed: () async {
              final name = ctrl.text.trim();
              if (name.isEmpty) return;
              Navigator.of(dCtx).pop();
              if (name == category.name) return;
              final err = await ref
                  .read(savedItemsProvider.notifier)
                  .renameCategory(category.id, name);
              if (!context.mounted) return;
              _showSnackBar(
                context,
                err ?? 'Đã đổi tên danh mục thành "$name".',
              );
            },
            child: const Text('Lưu'),
          ),
        ],
      ),
    );
  }

  void _openDeleteDialog(
    BuildContext context,
    WidgetRef ref,
    SavedCategory category,
  ) {
    showDialog<void>(
      context: context,
      builder: (dCtx) => AlertDialog(
        title: const Text('Xóa danh mục?'),
        content: Text(
          'Danh mục "${category.name}" sẽ bị xóa. Địa điểm trong '
          'danh mục sẽ chuyển sang "Chưa phân loại", không bị bỏ lưu.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dCtx).pop(),
            child: const Text('Hủy'),
          ),
          FilledButton(
            style: FilledButton.styleFrom(
              backgroundColor: Theme.of(dCtx).colorScheme.error,
            ),
            onPressed: () async {
              Navigator.of(dCtx).pop();
              final err = await ref
                  .read(savedItemsProvider.notifier)
                  .deleteCategory(category.id);
              if (!context.mounted) return;
              _showSnackBar(
                context,
                err ?? 'Đã xóa danh mục "${category.name}".',
              );
            },
            child: const Text('Xóa'),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final categories = ref.watch(savedItemsProvider).categories;
    final category = this.category;
    return ExpansionTile(
      title: Text(
        '$title (${entries.length})',
        style: const TextStyle(fontWeight: FontWeight.w700),
      ),
      trailing: category == null
          ? null
          : Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                PopupMenuButton<String>(
                  key: ValueKey('category-menu-${category.id}'),
                  tooltip: 'Tùy chọn danh mục "${category.name}"',
                  icon: const Icon(Icons.more_vert),
                  onSelected: (v) {
                    if (v == 'rename') {
                      _openRenameDialog(context, ref, category);
                    } else if (v == 'delete') {
                      _openDeleteDialog(context, ref, category);
                    }
                  },
                  itemBuilder: (_) => const [
                    PopupMenuItem(
                      value: 'rename',
                      child: ListTile(
                        leading: Icon(Icons.edit_outlined),
                        title: Text('Đổi tên danh mục'),
                        contentPadding: EdgeInsets.zero,
                      ),
                    ),
                    PopupMenuItem(
                      value: 'delete',
                      child: ListTile(
                        leading: Icon(Icons.delete_outline),
                        title: Text('Xóa danh mục'),
                        contentPadding: EdgeInsets.zero,
                      ),
                    ),
                  ],
                ),
                const Icon(Icons.expand_more),
              ],
            ),
      children: [
        if (entries.isEmpty)
          AppEmptyState(
            icon: Icons.bookmark_add_outlined,
            title: 'Chưa có địa điểm nào',
            subtitle: 'Lưu địa điểm từ màn Khám phá để xem lại ở đây.',
            actionLabel: 'Khám phá địa điểm',
            onAction: () => context.push('/map/explore'),
          ),
        ...entries.map((e) {
          final place = placesById[e.placeId];
          // Quán ăn đã lưu (tp_v1_saved) có placeId là foodId: tra
          // MockCatalog để hiện tên/ảnh quán và mở chi tiết quán.
          final food = place == null ? MockCatalog.foodById(e.placeId) : null;
          return ListTile(
            leading: AppImage(
              path: place?.image ?? food?.image ?? '',
              width: 48,
              height: 48,
              borderRadius: 8,
            ),
            title: Text(place?.name ?? food?.name ?? e.placeId),
            subtitle: () {
              final text = [
                if (food != null) 'Quán ăn · ${food.city}',
                if (place != null) place.city,
                if (e.note != null && e.note!.isNotEmpty && food == null)
                  e.note!,
              ].join(' · ');
              return text.isEmpty ? null : Text(text);
            }(),
            trailing: PopupMenuButton<String>(
              onSelected: (v) async {
                final notifier = ref.read(savedItemsProvider.notifier);
                if (v == 'remove') {
                  final err = await notifier.removePlace(e.placeId);
                  if (!context.mounted) return;
                  showTopAppToast(context, err ?? 'Đã bỏ lưu địa điểm.');
                  return;
                }
                if (v.startsWith('move:')) {
                  final target = v.substring(5);
                  final err = await notifier.movePlace(
                    e.placeId,
                    target.isEmpty ? null : target,
                  );
                  if (!context.mounted) return;
                  showTopAppToast(context, err ?? 'Đã chuyển danh mục.');
                }
              },
              itemBuilder: (_) => [
                ...categories.map(
                  (c) => PopupMenuItem(
                    value: 'move:${c.id}',
                    child: Text('Chuyển sang "${c.name}"'),
                  ),
                ),
                const PopupMenuItem(
                  value: 'move:',
                  child: Text('Chuyển sang "Chưa phân loại"'),
                ),
                const PopupMenuItem(value: 'remove', child: Text('Bỏ lưu')),
              ],
            ),
            onTap: () => context.push(
              food != null ? '/food/${e.placeId}' : '/place/${e.placeId}',
            ),
          );
        }),
      ],
    );
  }
}
