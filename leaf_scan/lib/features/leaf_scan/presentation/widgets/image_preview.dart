// lib/features/leaf_scan/presentation/widgets/image_preview.dart
import 'dart:io';

import 'package:flutter/material.dart';

import '../../../../app/localization/app_strings.dart';
import '../../../../app/theme/app_colors.dart';
import '../../../../app/theme/app_dimens.dart';
import '../../../../app/theme/app_text_styles.dart';

/// صورة بحواف مدورة من ملف على الجهاز.
/// بنستخدمها دلوقتي للمعاينة المؤقتة، وفي Phase 6 في شاشة النتيجة.
class ImagePreview extends StatelessWidget {
  const ImagePreview({super.key, required this.imagePath, this.height = 220});

  final String imagePath;
  final double height;

  @override
  Widget build(BuildContext context) {
    return ClipRRect(
      borderRadius: BorderRadius.circular(AppRadius.lg),
      child: SizedBox(
        width: double.infinity,
        height: height,
        child: Image.file(
          File(imagePath),
          fit: BoxFit.cover,
          errorBuilder: (context, error, stackTrace) => const ColoredBox(
            color: AppColors.mint,
            child: Center(
              child: Text(
                AppStrings.imageLoadFailed,
                style: AppTextStyles.subtitle,
              ),
            ),
          ),
        ),
      ),
    );
  }
}
