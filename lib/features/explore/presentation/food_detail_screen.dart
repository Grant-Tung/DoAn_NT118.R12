import 'package:flutter/material.dart';
import 'package:flutter_lucide/flutter_lucide.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/localization/app_strings.dart';
import '../../../core/theme/app_colors.dart';
import '../../../shared/widgets/app_image.dart';
import '../../../shared/widgets/app_toast.dart';
import '../application/explore_provider.dart';
import '../data/explore_models.dart';

class FoodDetailScreen extends ConsumerWidget {
  const FoodDetailScreen({super.key, required this.foodId});

  final String foodId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final foods = ref.watch(exploreProvider).foods;
    final food = foods.cast<FoodItem?>().firstWhere(
      (f) => f?.id == foodId,
      orElse: () => foods.isNotEmpty ? foods.first : null,
    );

    if (food == null) {
      return Scaffold(
        appBar: AppBar(title: Text(AppStrings.of(context, 'foodDetailTitle'))),
        body: Center(child: Text(AppStrings.of(context, 'foodNotFound'))),
      );
    }

    return Scaffold(
      appBar: AppBar(title: Text(food.name)),
      body: ListView(
        padding: const EdgeInsets.all(20),
        children: [
          Stack(
            children: [
              AppImage(path: food.image,
                width: double.infinity,
                height: 240,
                borderRadius: 20,
              ),
              const Positioned.fill(child: HeroGradient(height: 110)),
              Positioned(
                left: 16,
                right: 16,
                bottom: 14,
                child: Text(
                  food.name,
                  style: const TextStyle(
                    fontSize: 20,
                    fontWeight: FontWeight.w800,
                    color: Colors.white,
                    shadows: [
                      Shadow(
                        color: Colors.black45,
                        blurRadius: 6,
                        offset: Offset(0, 1),
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 16),
          Row(
            children: [
              const Icon(Icons.star_rounded, color: Color(0xFFF59E0B)),
              const SizedBox(width: 4),
              Text(
                '${food.rating} (${food.reviewCount}) · ${food.city}',
                style: const TextStyle(fontWeight: FontWeight.w700),
              ),
            ],
          ),
          const SizedBox(height: 16),
          Text(
            AppStrings.of(context, 'mainIngredients'),
            style: TextStyle(fontWeight: FontWeight.w800, fontSize: 15),
          ),
          const SizedBox(height: 8),
          Wrap(
            spacing: 8,
            runSpacing: 6,
            children: food.ingredients
                .map((e) => Chip(label: Text(e)))
                .toList(),
          ),
          const SizedBox(height: 16),
          Text(
            AppStrings.of(context, 'howToEnjoy'),
            style: TextStyle(fontWeight: FontWeight.w800, fontSize: 15),
          ),
          const SizedBox(height: 6),
          Text(food.howToEat, style: const TextStyle(height: 1.45)),
          const SizedBox(height: 16),
          Text(
            AppStrings.of(context, 'regionalVariations'),
            style: TextStyle(fontWeight: FontWeight.w800, fontSize: 15),
          ),
          const SizedBox(height: 6),
          Text(food.regionalVariant, style: const TextStyle(height: 1.45)),
          const SizedBox(height: 16),
          Card(
            child: ListTile(
              leading: const Icon(
                LucideIcons.map_pin,
                color: AppColors.primary,
              ),
              title: Text(AppStrings.of(context, 'suggestedPlaces')),
              subtitle: Text(food.placeName),
              trailing: TextButton(
                onPressed: () =>
                    showTopAppToast(context, 'Đã thêm vào mục lưu'),
                child: Text(AppStrings.of(context, 'save')),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
