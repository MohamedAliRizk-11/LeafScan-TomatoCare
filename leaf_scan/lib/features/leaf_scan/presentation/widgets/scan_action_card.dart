// lib/features/leaf_scan/presentation/widgets/scan_action_card.dart
import 'package:flutter/material.dart';

import '../../../../app/localization/app_strings.dart';
import '../../../../app/theme/app_colors.dart';
import '../../../../app/theme/app_dimens.dart';
import '../../../../app/theme/app_text_styles.dart';

/// الكارت الأخضر اللي فيه زرار الكاميرا وزرار المعرض.
/// مفيهوش منطق: الصفحة هي اللي بتقوله إيه يحصل عند الضغط.
/// وقت التحليل (isLoading) الزراير بتتعطل وبيظهر مؤشر تحميل.
class ScanActionCard extends StatelessWidget {
  const ScanActionCard({
    super.key,
    required this.onCameraPressed,
    required this.onGalleryPressed,
    this.isLoading = false,
  });

  final VoidCallback onCameraPressed;
  final VoidCallback onGalleryPressed;
  final bool isLoading;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(AppSpacing.lg - 4),
      decoration: BoxDecoration(
        color: AppColors.primary,
        borderRadius: BorderRadius.circular(AppRadius.lg),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            AppStrings.scanCardTitle,
            style: AppTextStyles.title.copyWith(color: AppColors.white),
          ),
          const SizedBox(height: AppSpacing.sm),
          Text(
            AppStrings.scanCardHint,
            style: AppTextStyles.body.copyWith(color: AppColors.onPrimarySoft),
          ),
          const SizedBox(height: AppSpacing.md),
          FilledButton.icon(
            onPressed: isLoading ? null : onCameraPressed,
            icon: isLoading
                ? const SizedBox(
                    width: 20,
                    height: 20,
                    child: CircularProgressIndicator(
                      strokeWidth: 2.5,
                      color: AppColors.primary,
                    ),
                  )
                : const Icon(Icons.photo_camera_outlined, size: 22),
            label: Text(
              isLoading ? AppStrings.analyzing : AppStrings.openCamera,
            ),
            style: FilledButton.styleFrom(
              backgroundColor: AppColors.white,
              foregroundColor: AppColors.primary,
              disabledBackgroundColor: AppColors.white,
              disabledForegroundColor: AppColors.primary,
              minimumSize: const Size.fromHeight(48),
              shape: const StadiumBorder(),
            ),
          ),
          const SizedBox(height: AppSpacing.sm + 2),
          OutlinedButton.icon(
            onPressed: isLoading ? null : onGalleryPressed,
            icon: const Icon(Icons.image_outlined, size: 22),
            label: const Text(AppStrings.chooseFromGallery),
            style: OutlinedButton.styleFrom(
              foregroundColor: AppColors.white,
              disabledForegroundColor: AppColors.onPrimarySoft,
              minimumSize: const Size.fromHeight(48),
              side: const BorderSide(color: AppColors.white),
              shape: const StadiumBorder(),
            ),
          ),
        ],
      ),
    );
  }
}
