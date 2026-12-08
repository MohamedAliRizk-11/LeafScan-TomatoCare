// lib/features/leaf_scan/presentation/widgets/how_it_works_section.dart
import 'package:flutter/material.dart';

import '../../../../app/localization/app_strings.dart';
import '../../../../app/theme/app_colors.dart';
import '../../../../app/theme/app_dimens.dart';
import '../../../../app/theme/app_text_styles.dart';

/// قسم "طريقة العمل": 3 خطوات مرقمة.
class HowItWorksSection extends StatelessWidget {
  const HowItWorksSection({super.key});

  @override
  Widget build(BuildContext context) {
    return const Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(AppStrings.howItWorksTitle, style: AppTextStyles.title),
        SizedBox(height: AppSpacing.md),
        _StepItem(
          number: 1,
          title: AppStrings.stepCaptureTitle,
          description: AppStrings.stepCaptureDescription,
        ),
        _StepItem(
          number: 2,
          title: AppStrings.stepAnalyzeTitle,
          description: AppStrings.stepAnalyzeDescription,
        ),
        _StepItem(
          number: 3,
          title: AppStrings.stepResultTitle,
          description: AppStrings.stepResultDescription,
        ),
      ],
    );
  }
}

class _StepItem extends StatelessWidget {
  const _StepItem({
    required this.number,
    required this.title,
    required this.description,
  });

  final int number;
  final String title;
  final String description;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: AppSpacing.md),
      child: Row(
        children: [
          Container(
            width: 30,
            height: 30,
            alignment: Alignment.center,
            decoration: const BoxDecoration(
              color: AppColors.mintSoft,
              shape: BoxShape.circle,
            ),
            child: Text(
              '$number',
              style: AppTextStyles.body.copyWith(
                fontWeight: FontWeight.w700,
                color: AppColors.primary,
                height: 1.2,
              ),
            ),
          ),
          const SizedBox(width: AppSpacing.md - 4),
          Expanded(
            child: Text.rich(
              TextSpan(
                children: [
                  TextSpan(
                    text: '$title ',
                    style: AppTextStyles.body.copyWith(
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  TextSpan(
                    text: description,
                    style: AppTextStyles.body.copyWith(color: AppColors.muted),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}
