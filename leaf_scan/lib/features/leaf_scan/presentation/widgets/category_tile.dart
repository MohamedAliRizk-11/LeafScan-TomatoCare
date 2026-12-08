// lib/features/categories/presentation/widgets/category_tile.dart
import 'package:flutter/material.dart';

import '../../../../app/theme/app_colors.dart';
import '../../../../app/theme/app_dimens.dart';
import '../../../../app/theme/app_text_styles.dart';
import '../../../../core/constants/leaf_classes.dart';

/// صف تصنيف واحد: صورة + اسم + سهم.
class CategoryTile extends StatelessWidget {
  const CategoryTile({super.key, required this.leafClass});

  final LeafClassInfo leafClass;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(
        horizontal: AppSpacing.md,
        vertical: AppSpacing.sm + 2,
      ),
      child: Row(
        children: [
          _Thumbnail(leafClass: leafClass),
          const SizedBox(width: AppSpacing.md),
          Expanded(
            child: Text(
              leafClass.arabicName,
              style: AppTextStyles.title.copyWith(fontSize: 16),
            ),
          ),
          // matchTextDirection: السهم بيتعكس تلقائياً في RTL
          const Icon(Icons.chevron_right, color: AppColors.muted),
        ],
      ),
    );
  }
}

class _Thumbnail extends StatelessWidget {
  const _Thumbnail({required this.leafClass});

  final LeafClassInfo leafClass;

  static const double _size = 44;

  @override
  Widget build(BuildContext context) {
    final placeholderBackground = leafClass.isHealthy
        ? AppColors.mint
        : AppColors.dangerSoft;
    final placeholderIcon = leafClass.isHealthy
        ? AppColors.primary
        : AppColors.danger;

    return ClipRRect(
      borderRadius: BorderRadius.circular(AppRadius.sm),
      child: SizedBox(
        width: _size,
        height: _size,
        child: Image.asset(
          leafClass.imageAsset,
          fit: BoxFit.cover,
          // بنصغّر الصورة في الذاكرة عشان صور الداتا ست الكبيرة
          cacheWidth: 150,
          // لو الصورة مش موجودة: placeholder بدل ما التطبيق يقع
          errorBuilder: (context, error, stackTrace) => ColoredBox(
            color: placeholderBackground,
            child: Icon(Icons.eco_outlined, color: placeholderIcon, size: 22),
          ),
        ),
      ),
    );
  }
}
