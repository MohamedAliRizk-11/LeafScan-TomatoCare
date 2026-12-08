// lib/features/categories/presentation/pages/categories_page.dart
import 'package:flutter/material.dart';
import 'package:leaf_scan/features/leaf_scan/presentation/widgets/category_tile.dart';

import '../../../../app/localization/app_strings.dart';
import '../../../../app/theme/app_colors.dart';
import '../../../../app/theme/app_dimens.dart';
import '../../../../app/theme/app_text_styles.dart';
import '../../../../core/constants/leaf_classes.dart';

/// شاشة التصنيفات (التاب التاني): قائمة الـ 10 كلاس من الـ registry.
class CategoriesPage extends StatelessWidget {
  const CategoriesPage({super.key});

  @override
  Widget build(BuildContext context) {
    return SafeArea(
      child: ListView(
        padding: const EdgeInsets.fromLTRB(
          AppSpacing.lg,
          AppSpacing.md,
          AppSpacing.lg,
          AppSpacing.lg,
        ),
        children: const [
          Text(AppStrings.categoriesTitle, style: AppTextStyles.headline),
          SizedBox(height: AppSpacing.sm),
          Text(AppStrings.categoriesSubtitle, style: AppTextStyles.subtitle),
          SizedBox(height: AppSpacing.lg),
          _CategoriesCard(),
        ],
      ),
    );
  }
}

class _CategoriesCard extends StatelessWidget {
  const _CategoriesCard();

  @override
  Widget build(BuildContext context) {
    const classes = LeafClasses.all;

    return DecoratedBox(
      decoration: BoxDecoration(
        color: AppColors.white,
        borderRadius: BorderRadius.circular(AppRadius.lg),
        border: Border.all(color: AppColors.border),
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(AppRadius.lg),
        child: Column(
          children: [
            for (var i = 0; i < classes.length; i++) ...[
              if (i > 0)
                const Divider(height: 1, thickness: 1, color: AppColors.border),
              CategoryTile(leafClass: classes[i]),
            ],
          ],
        ),
      ),
    );
  }
}
