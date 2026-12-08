// lib/core/widgets/app_logo.dart
import 'package:flutter/material.dart';

import '../../app/localization/app_strings.dart';
import '../../app/theme/app_colors.dart';
import '../../app/theme/app_dimens.dart';
import '../../app/theme/app_text_styles.dart';

/// مربع أخضر فيه ورقة + اسم التطبيق.
class AppLogo extends StatelessWidget {
  const AppLogo({super.key});

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(
          width: 36,
          height: 36,
          decoration: BoxDecoration(
            color: AppColors.primary,
            borderRadius: BorderRadius.circular(AppRadius.sm),
          ),
          child: const Icon(
            Icons.eco_outlined,
            color: AppColors.white,
            size: 20,
          ),
        ),
        const SizedBox(width: AppSpacing.sm),
        const Text(AppStrings.appName, style: AppTextStyles.logo),
      ],
    );
  }
}
