import 'package:flutter/material.dart';
import 'package:flutter_lucide/flutter_lucide.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/theme/app_colors.dart';
import '../../../shared/widgets/app_image.dart';
import '../../../shared/widgets/app_toast.dart';
import '../../../shared/widgets/app_ui_widgets.dart';
import '../application/explore_provider.dart';
import '../application/saved_food.dart';
import '../data/explore_models.dart';
import '../data/mock_catalog.dart';

/// Màn danh sách quán ăn (`/foods?tag=Ăn đêm&city=Hà Nội`).
///
/// Lọc theo chip (Tất cả/Ăn đêm/Cà phê/Nhà hàng/Đặc sản/Gần tôi),
/// thành phố và từ khóa tìm kiếm. Dữ liệu lấy từ [MockCatalog.foods]
/// (demo offline), trạng thái tim đọc/ghi `tp_v1_saved` qua
/// [toggleSavedFood] nên tắt/mở lại app vẫn còn.
class FoodListScreen extends ConsumerStatefulWidget {
  const FoodListScreen({super.key, this.initialTag, this.initialCity});

  /// Tag chọn sẵn từ query `?tag=` (vd `Ăn đêm`). Null/không hợp lệ
  /// thì chọn chip `Tất cả`.
  final String? initialTag;

  /// Thành phố chọn sẵn từ query `?city=`. Null thì theo thành phố
  /// đang chọn ở Explore (nếu thuộc 3 thành phố chính), không thì
  /// `Tất cả`.
  final String? initialCity;

  static const filterChips = [
    'Tất cả',
    'Ăn đêm',
    'Cà phê',
    'Nhà hàng',
    'Đặc sản',
    'Gần tôi',
  ];
  static const cityChips = ['Tất cả', 'Hà Nội', 'Huế', 'Đà Lạt'];

  @override
  ConsumerState<FoodListScreen> createState() => _FoodListScreenState();
}

class _FoodListScreenState extends ConsumerState<FoodListScreen> {
  final _searchCtrl = TextEditingController();
  late String _selectedChip;
  late String _selectedCity;
  String _query = '';
  Set<String> _savedIds = const {};

  @override
  void initState() {
    super.initState();
    _selectedChip = FoodListScreen.filterChips.contains(widget.initialTag)
        ? widget.initialTag!
        : 'Tất cả';
    if (FoodListScreen.cityChips.contains(widget.initialCity)) {
      _selectedCity = widget.initialCity!;
    } else {
      final exploreCity = ref.read(exploreProvider).selectedCity;
      _selectedCity = MockCatalog.cities.contains(exploreCity)
          ? exploreCity
          : 'Tất cả';
    }
    _loadSaved();
  }

  @override
  void dispose() {
    _searchCtrl.dispose();
    super.dispose();
  }

  Future<void> _loadSaved() async {
    final ids = await readSavedFoodIds();
    if (mounted) setState(() => _savedIds = ids);
  }

  List<FoodItem> get _filtered {
    final q = _query.trim().toLowerCase();
    final result = MockCatalog.foods.where((f) {
      if (_selectedCity != 'Tất cả' && f.city != _selectedCity) {
        return false;
      }
      if (_selectedChip != 'Tất cả' &&
          _selectedChip != 'Gần tôi' &&
          !f.tags.contains(_selectedChip)) {
        return false;
      }
      if (q.isNotEmpty) {
        final haystack = [
          f.name,
          f.placeName,
          f.address,
          f.city,
          ...f.tags,
        ].join(' ').toLowerCase();
        if (!haystack.contains(q)) return false;
      }
      return true;
    }).toList();
    if (_selectedChip == 'Gần tôi') {
      result.sort((a, b) {
        // Quán chưa có khoảng cách (0) xếp cuối.
        final da = a.distanceKm <= 0 ? double.infinity : a.distanceKm;
        final db = b.distanceKm <= 0 ? double.infinity : b.distanceKm;
        return da.compareTo(db);
      });
    }
    return result;
  }

  Future<void> _toggleSave(FoodItem food) async {
    final nowSaved = await toggleSavedFood(ref, food);
    if (!mounted) return;
    setState(() {
      _savedIds = nowSaved
          ? {..._savedIds, food.id}
          : ({..._savedIds}..remove(food.id));
    });
    showTopAppToast(context, nowSaved ? 'Đã lưu quán' : 'Đã bỏ lưu quán');
  }

  void _clearFilters() {
    setState(() {
      _selectedChip = 'Tất cả';
      _selectedCity = 'Tất cả';
      _query = '';
      _searchCtrl.clear();
    });
  }

  @override
  Widget build(BuildContext context) {
    final foods = _filtered;
    return Scaffold(
      backgroundColor: AppColors.surfaceBg(context),
      appBar: AppBar(
        title: const Text('Ăn uống'),
        backgroundColor: AppColors.surfaceBg(context),
        foregroundColor: AppColors.textPrimary(context),
        elevation: 0,
      ),
      body: SafeArea(
        top: false,
        // SingleChildScrollView + Column (không phải ListView lười):
        // tối đa ~22 quán nên build hết một lượt vẫn nhẹ, lọc/tìm
        // không bị nhảy vị trí cuộn.
        child: SingleChildScrollView(
          // Đệm đáy rộng để thẻ cuối không bị thanh điều hướng nổi
          // (nếu màn nằm trong shell) che mất.
          padding: const EdgeInsets.fromLTRB(16, 4, 16, 100),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Container(
                height: 46,
                decoration: BoxDecoration(
                  color: AppColors.cardBg(context),
                  borderRadius: BorderRadius.circular(23),
                  border: Border.all(color: AppColors.border(context)),
                ),
                child: TextField(
                  controller: _searchCtrl,
                  onChanged: (v) => setState(() => _query = v),
                  decoration: InputDecoration(
                    hintText: 'Tìm quán, món ăn, thành phố…',
                    hintStyle: TextStyle(
                      fontSize: 14,
                      color: AppColors.textSecondary(context),
                    ),
                    prefixIcon: Icon(
                      Icons.search,
                      size: 20,
                      color: AppColors.textSecondary(context),
                    ),
                    filled: false,
                    border: InputBorder.none,
                    enabledBorder: InputBorder.none,
                    focusedBorder: InputBorder.none,
                    contentPadding: const EdgeInsets.symmetric(vertical: 12),
                  ),
                ),
              ),
              const SizedBox(height: 12),
              SingleChildScrollView(
                scrollDirection: Axis.horizontal,
                child: Row(
                  children: [
                    for (final chip in FoodListScreen.filterChips) ...[
                      AppFilterChip(
                        icon: switch (chip) {
                          'Ăn đêm' => LucideIcons.moon,
                          'Cà phê' => LucideIcons.coffee,
                          'Gần tôi' => LucideIcons.map_pin,
                          _ => null,
                        },
                        label: chip,
                        selected: _selectedChip == chip,
                        onTap: () => setState(() => _selectedChip = chip),
                      ),
                      const SizedBox(width: 8),
                    ],
                  ],
                ),
              ),
              const SizedBox(height: 8),
              SingleChildScrollView(
                scrollDirection: Axis.horizontal,
                child: Row(
                  children: [
                    for (final city in FoodListScreen.cityChips) ...[
                      AppFilterChip(
                        label: city,
                        selected: _selectedCity == city,
                        onTap: () => setState(() => _selectedCity = city),
                      ),
                      const SizedBox(width: 8),
                    ],
                  ],
                ),
              ),
              const SizedBox(height: 14),
              Text(
                _selectedChip == 'Gần tôi'
                    ? '${foods.length} quán gần bạn nhất'
                    : '${foods.length} quán'
                          '${_selectedCity == 'Tất cả' ? '' : ' ở $_selectedCity'}',
                style: TextStyle(
                  fontSize: 14,
                  fontWeight: FontWeight.w700,
                  color: AppColors.textSecondary(context),
                ),
              ),
              const SizedBox(height: 10),
              if (foods.isEmpty)
                Padding(
                  padding: const EdgeInsets.symmetric(vertical: 40),
                  child: Column(
                    children: [
                      Icon(
                        LucideIcons.utensils,
                        size: 44,
                        color: AppColors.textSecondary(context),
                      ),
                      const SizedBox(height: 12),
                      Text(
                        'Chưa tìm thấy quán nào khớp bộ lọc.',
                        textAlign: TextAlign.center,
                        style: TextStyle(
                          fontSize: 15,
                          fontWeight: FontWeight.w700,
                          color: AppColors.textPrimary(context),
                        ),
                      ),
                      const SizedBox(height: 6),
                      Text(
                        'Thử đổi từ khóa, chọn thành phố khác hoặc '
                        'xóa bộ lọc để xem tất cả quán.',
                        textAlign: TextAlign.center,
                        style: TextStyle(
                          fontSize: 13.5,
                          height: 1.45,
                          color: AppColors.textSecondary(context),
                        ),
                      ),
                      const SizedBox(height: 16),
                      FilledButton(
                        onPressed: _clearFilters,
                        style: FilledButton.styleFrom(
                          backgroundColor: AppColors.primary,
                        ),
                        child: const Text('Xóa bộ lọc'),
                      ),
                    ],
                  ),
                )
              else
                for (final food in foods) ...[
                  _FoodCard(
                    food: food,
                    isSaved: _savedIds.contains(food.id),
                    onTap: () => context.push('/food/${food.id}'),
                    onToggleSave: () => _toggleSave(food),
                  ),
                  const SizedBox(height: 12),
                ],
            ],
          ),
        ),
      ),
    );
  }
}

class _FoodCard extends StatelessWidget {
  const _FoodCard({
    required this.food,
    required this.isSaved,
    required this.onTap,
    required this.onToggleSave,
  });

  final FoodItem food;
  final bool isSaved;
  final VoidCallback onTap;
  final VoidCallback onToggleSave;

  @override
  Widget build(BuildContext context) {
    final price = formatFoodPriceRange(food);
    final distance = formatDistanceKm(food.distanceKm);
    return Material(
      key: ValueKey('food_card_${food.id}'),
      color: AppColors.cardBg(context),
      borderRadius: BorderRadius.circular(18),
      elevation: AppColors.isDark(context) ? 0 : 1,
      shadowColor: Colors.black12,
      child: InkWell(
        borderRadius: BorderRadius.circular(18),
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.all(12),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              AppImage(
                path: food.image,
                width: 92,
                height: 92,
                borderRadius: 14,
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      food.name,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: 15.5,
                        fontWeight: FontWeight.w800,
                        color: AppColors.textPrimary(context),
                      ),
                    ),
                    const SizedBox(height: 3),
                    Row(
                      children: [
                        const Icon(
                          Icons.star_rounded,
                          size: 16,
                          color: AppColors.starAmber,
                        ),
                        const SizedBox(width: 3),
                        Flexible(
                          child: Text(
                            '${food.rating.toStringAsFixed(1)} '
                            '(${formatDotCount(food.reviewCount)} đánh giá)'
                            ' · ${food.city}',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              fontSize: 12.5,
                              fontWeight: FontWeight.w600,
                              color: AppColors.textSecondary(context),
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 3),
                    Text(
                      [
                        if (distance.isNotEmpty) distance,
                        if (price.isNotEmpty) price,
                        if (food.tags.isNotEmpty) food.tags.join(' · '),
                      ].join(' · '),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: 12.5,
                        color: AppColors.textSecondary(context),
                      ),
                    ),
                    if (food.openLabel.isNotEmpty) ...[
                      const SizedBox(height: 6),
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 8,
                          vertical: 3,
                        ),
                        decoration: BoxDecoration(
                          color: AppColors.isDark(context)
                              ? AppColors.primarySoftDark
                              : AppColors.successSoft,
                          borderRadius: BorderRadius.circular(999),
                        ),
                        child: Text(
                          food.openLabel,
                          style: TextStyle(
                            fontSize: 11.5,
                            fontWeight: FontWeight.w700,
                            color: AppColors.isDark(context)
                                ? AppColors.darkTextPrimary
                                : AppColors.success,
                          ),
                        ),
                      ),
                    ],
                  ],
                ),
              ),
              IconButton(
                key: ValueKey('food_save_${food.id}'),
                tooltip: isSaved ? 'Bỏ lưu quán' : 'Lưu quán',
                onPressed: onToggleSave,
                icon: Icon(
                  isSaved ? Icons.favorite : Icons.favorite_border,
                  color: isSaved
                      ? AppColors.accentPink
                      : AppColors.textSecondary(context),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
