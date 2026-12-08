// lib/features/leaf_scan/presentation/widgets/camera_frame_overlay.dart
import 'package:flutter/material.dart';

import '../../../../app/theme/app_colors.dart';

/// الأركان الأربعة اللي بتحدد مكان الورقة فوق الكاميرا.
class CameraFrameOverlay extends StatelessWidget {
  const CameraFrameOverlay({super.key});

  @override
  Widget build(BuildContext context) {
    return const IgnorePointer(
      child: SizedBox.expand(
        child: CustomPaint(painter: _FramePainter(AppColors.cameraFrame)),
      ),
    );
  }
}

class _FramePainter extends CustomPainter {
  const _FramePainter(this.color);

  final Color color;

  static const double _inset = 18;
  static const double _length = 36;
  static const double _radius = 10;
  static const double _stroke = 3;

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = _stroke
      ..strokeCap = StrokeCap.round;

    final left = _inset;
    final top = _inset;
    final right = size.width - _inset;
    final bottom = size.height - _inset;
    const r = Radius.circular(_radius);

    final path = Path()
      // فوق-شمال
      ..moveTo(left, top + _length)
      ..lineTo(left, top + _radius)
      ..arcToPoint(Offset(left + _radius, top), radius: r)
      ..lineTo(left + _length, top)
      // فوق-يمين
      ..moveTo(right - _length, top)
      ..lineTo(right - _radius, top)
      ..arcToPoint(Offset(right, top + _radius), radius: r)
      ..lineTo(right, top + _length)
      // تحت-يمين
      ..moveTo(right, bottom - _length)
      ..lineTo(right, bottom - _radius)
      ..arcToPoint(Offset(right - _radius, bottom), radius: r)
      ..lineTo(right - _length, bottom)
      // تحت-شمال
      ..moveTo(left + _length, bottom)
      ..lineTo(left + _radius, bottom)
      ..arcToPoint(Offset(left, bottom - _radius), radius: r)
      ..lineTo(left, bottom - _length);

    canvas.drawPath(path, paint);
  }

  @override
  bool shouldRepaint(_FramePainter oldDelegate) => oldDelegate.color != color;
}
