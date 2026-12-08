// lib/core/widgets/circle_icon_button.dart
import 'package:flutter/material.dart';

import '../../app/theme/app_colors.dart';

/// زرار دائري بأيقونة (رجوع، معرض، فلاش...).
/// بنستخدمه كمان في شاشة النتيجة لاحقاً.
class CircleIconButton extends StatelessWidget {
  const CircleIconButton({
    super.key,
    required this.icon,
    required this.tooltip,
    required this.onPressed,
    this.size = 48,
    this.backgroundColor = AppColors.white,
    this.iconColor = AppColors.ink,
    this.borderColor,
  });

  final IconData icon;
  final String tooltip;

  /// null = الزرار معطّل
  final VoidCallback? onPressed;
  final double size;
  final Color backgroundColor;
  final Color iconColor;
  final Color? borderColor;

  @override
  Widget build(BuildContext context) {
    return Tooltip(
      message: tooltip,
      child: Material(
        color: backgroundColor,
        shape: CircleBorder(
          side: borderColor == null
              ? BorderSide.none
              : BorderSide(color: borderColor!),
        ),
        child: InkWell(
          customBorder: const CircleBorder(),
          onTap: onPressed,
          child: SizedBox(
            width: size,
            height: size,
            child: Icon(icon, color: iconColor, size: size * 0.45),
          ),
        ),
      ),
    );
  }
}
