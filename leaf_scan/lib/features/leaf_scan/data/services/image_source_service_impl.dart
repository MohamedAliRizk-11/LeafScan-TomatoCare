// lib/features/leaf_scan/data/services/image_source_service_impl.dart
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:image_picker/image_picker.dart';
import 'package:permission_handler/permission_handler.dart';

import '../../../../core/constants/app_constants.dart';
import '../../../../core/errors/failures.dart';
import '../../domain/entities/image_pick_result.dart';
import '../../domain/services/image_source_service.dart';

class ImageSourceServiceImpl implements ImageSourceService {
  ImageSourceServiceImpl({ImagePicker? picker})
    : _picker = picker ?? ImagePicker();

  final ImagePicker _picker;

  @override
  Future<Failure?> requestCameraPermission() async {
    try {
      final status = await Permission.camera.request();
      if (status.isGranted) return null;
      if (status.isPermanentlyDenied) {
        return const PermissionPermanentlyDeniedFailure();
      }
      return const PermissionDeniedFailure();
    } catch (error) {
      debugPrint('requestCameraPermission failed: $error');
      return const UnknownFailure();
    }
  }

  @override
  Future<ImagePickResult> pickFromGallery() async {
    try {
      final picked = await _picker.pickImage(
        source: ImageSource.gallery,
        maxWidth: AppConstants.maxImageDimension,
        maxHeight: AppConstants.maxImageDimension,
        imageQuality: AppConstants.imageQuality,
      );
      // null = المستخدم رجع من غير ما يختار: ده مش error
      if (picked == null) return const ImagePickCancelled();
      return validateImage(picked.path);
    } catch (error) {
      debugPrint('pickFromGallery failed: $error');
      return const ImagePickFailed(UnknownFailure());
    }
  }

  @override
  Future<ImagePickResult> validateImage(String path) async {
    try {
      final file = File(path);
      if (!await file.exists()) {
        return const ImagePickFailed(InvalidImageFailure());
      }
      if (!AppConstants.allowedImageExtensions.contains(_extensionOf(path))) {
        return const ImagePickFailed(UnsupportedImageFailure());
      }
      if (await file.length() == 0) {
        return const ImagePickFailed(InvalidImageFailure());
      }
      return ImagePicked(path);
    } on FileSystemException catch (error) {
      debugPrint('validateImage failed: ${error.message}');
      return const ImagePickFailed(InvalidImageFailure());
    }
  }

  @override
  Future<void> openSettings() async {
    await openAppSettings();
  }

  /// الامتداد من اسم الملف بس (مش من المسار كله، لأن الفولدرات ممكن فيها نقط)
  String _extensionOf(String path) {
    final name = path.split(RegExp(r'[\\/]')).last;
    final dot = name.lastIndexOf('.');
    return dot == -1 ? '' : name.substring(dot + 1).toLowerCase();
  }
}
