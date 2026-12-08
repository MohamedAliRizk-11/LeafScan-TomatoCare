// lib/features/leaf_scan/presentation/widgets/confidence_indicator.dart
import 'package:flutter/material.dart';

import '../../../../app/localization/app_strings.dart';
import '../../../../app/theme/app_colors.dart';
import '../../../../app/theme/app_dimens.dart';
import '../../../../app/theme/app_text_styles.dart';
import '../../../../core/utils/format_percent.dart';

/// سطر "نسبة الثقة 87%" وتحته شريط التقدم.
/// الشريط مرسوم يدوي عشان يطلع زي التصميم (أطراف مدورة من غير نقطة النهاية
/// اللي بيضيفها LinearProgressIndicator في Material 3 الجديد).
class ConfidenceIndicator extends StatelessWidget {
  const ConfidenceIndicator({
    super.key,
    required this.confidence,
    required this.color,
  });

  /// من 0.0 إلى 1.0
  final double confidence;
  final Color color;

  @override
  Widget build(BuildContext context) {
    final labelStyle = AppTextStyles.title.copyWith(fontSize: 16);

    return Column(
      children: [
        Row(
          children: [
            Text(AppStrings.confidenceLabel, style: labelStyle),
            const Spacer(),
            Text(formatPercent(confidence), style: labelStyle),
          ],
        ),
        const SizedBox(height: AppSpacing.sm),
        ClipRRect(
          borderRadius: BorderRadius.circular(AppRadius.pill),
          child: SizedBox(
            height: 8,
            child: Stack(
              fit: StackFit.expand,
              children: [
                const ColoredBox(color: AppColors.border),
                FractionallySizedBox(
                  // centerStart: الشريط بيتملي من اليمين في RTL
                  alignment: AlignmentDirectional.centerStart,
                  widthFactor: confidence.clamp(0.0, 1.0).toDouble(),
                  child: ColoredBox(color: color),
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }
}
