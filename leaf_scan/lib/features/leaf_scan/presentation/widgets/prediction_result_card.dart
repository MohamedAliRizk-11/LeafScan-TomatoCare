// lib/features/leaf_scan/presentation/widgets/prediction_result_card.dart
import 'package:flutter/material.dart';

import '../../../../app/localization/app_strings.dart';
import '../../../../app/theme/app_colors.dart';
import '../../../../app/theme/app_dimens.dart';
import '../../../../app/theme/app_text_styles.dart';
import '../../../../core/constants/leaf_classes.dart';
import '../../domain/entities/leaf_prediction.dart';
import 'alternatives_list.dart';
import 'confidence_indicator.dart';

/// كارت النتيجة: أقرب تصنيف + حالته + الثقة + البدائل.
/// اللون أخضر لو سليمة وأحمر لو مرض (حسب الـ registry).
class PredictionResultCard extends StatelessWidget {
  const PredictionResultCard({
    super.key,
    required this.prediction,
    required this.leafClass,
  });

  final LeafPrediction prediction;
  final LeafClassInfo leafClass;

  @override
  Widget build(BuildContext context) {
    final isHealthy = leafClass.isHealthy;
    final accent = isHealthy ? AppColors.primary : AppColors.danger;
    final badgeBackground = isHealthy ? AppColors.mint : AppColors.dangerSoft;

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(AppSpacing.lg - 4),
      decoration: BoxDecoration(
        color: AppColors.white,
        borderRadius: BorderRadius.circular(AppRadius.lg),
        border: Border.all(color: AppColors.border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text(AppStrings.resultMostLikely, style: AppTextStyles.label),
          const SizedBox(height: AppSpacing.xs),
          Text(
            leafClass.arabicName,
            style: AppTextStyles.headline.copyWith(color: accent),
          ),
          const SizedBox(height: AppSpacing.sm),
          _StatusBadge(
            label: isHealthy
                ? AppStrings.resultHealthyBadge
                : AppStrings.resultDiseaseBadge,
            color: accent,
            background: badgeBackground,
          ),
          const SizedBox(height: AppSpacing.md),
          ConfidenceIndicator(confidence: prediction.confidence, color: accent),
          if (prediction.alternatives.isNotEmpty) ...[
            const Padding(
              padding: EdgeInsets.symmetric(vertical: AppSpacing.md),
              child: Divider(height: 1, thickness: 1, color: AppColors.border),
            ),
            AlternativesList(alternatives: prediction.alternatives),
          ],
        ],
      ),
    );
  }
}

class _StatusBadge extends StatelessWidget {
  const _StatusBadge({
    required this.label,
    required this.color,
    required this.background,
  });

  final String label;
  final Color color;
  final Color background;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(
        horizontal: AppSpacing.md - 2,
        vertical: AppSpacing.xs + 2,
      ),
      decoration: BoxDecoration(
        color: background,
        borderRadius: BorderRadius.circular(AppRadius.pill),
      ),
      child: Text(
        label,
        style: AppTextStyles.label.copyWith(
          color: color,
          fontSize: 14,
          fontWeight: FontWeight.w700,
        ),
      ),
    );
  }
}
