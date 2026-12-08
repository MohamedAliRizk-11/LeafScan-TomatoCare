//

// lib/app/theme/app_text_styles.dart
import 'package:flutter/material.dart';

import 'app_colors.dart';

/// أنماط النصوص. الأحجام مقدّرة من التصميم (362dp عرض).
/// لو الخط Cairo مش متسجل في pubspec، Flutter بيرجع لخط النظام.
abstract final class AppTextStyles {
  static const String fontFamily = 'Cairo';

  /// عنوان الشاشة الكبير
  static const TextStyle headline = TextStyle(
    fontFamily: fontFamily,
    fontSize: 28,
    fontWeight: FontWeight.w800,
    height: 1.4,
    color: AppColors.ink,
  );

  /// عناوين الأقسام والكروت
  static const TextStyle title = TextStyle(
    fontFamily: fontFamily,
    fontSize: 18,
    fontWeight: FontWeight.w700,
    height: 1.4,
    color: AppColors.ink,
  );

  /// الوصف تحت العنوان (رمادي)
  static const TextStyle subtitle = TextStyle(
    fontFamily: fontFamily,
    fontSize: 15,
    fontWeight: FontWeight.w400,
    height: 1.6,
    color: AppColors.muted,
  );

  /// النص العادي
  static const TextStyle body = TextStyle(
    fontFamily: fontFamily,
    fontSize: 15,
    fontWeight: FontWeight.w400,
    height: 1.6,
    color: AppColors.ink,
  );

  static const TextStyle label = TextStyle(
    fontFamily: fontFamily,
    fontSize: 13,
    fontWeight: FontWeight.w600,
    height: 1.4,
    color: AppColors.muted,
  );

  static const TextStyle button = TextStyle(
    fontFamily: fontFamily,
    fontSize: 16,
    fontWeight: FontWeight.w700,
    height: 1.3,
  );

  /// اسم التطبيق جنب اللوجو
  static const TextStyle logo = TextStyle(
    fontFamily: fontFamily,
    fontSize: 20,
    fontWeight: FontWeight.w800,
    height: 1.2,
    color: AppColors.ink,
  );
}
