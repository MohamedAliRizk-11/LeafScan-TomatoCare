// lib/features/leaf_scan/presentation/cubit/leaf_scan_cubit.dart
import 'package:flutter/foundation.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../../core/errors/failures.dart';
import '../../../../core/errors/result.dart';
import '../../domain/entities/image_pick_result.dart';
import '../../domain/services/image_source_service.dart';
import '../../domain/usecases/classify_leaf_image.dart';
import 'leaf_scan_state.dart';

class LeafScanCubit extends Cubit<LeafScanState> {
  LeafScanCubit(this._imageSourceService, this._classifyLeafImage)
    : super(const LeafScanInitial());

  final ImageSourceService _imageSourceService;
  final ClassifyLeafImage _classifyLeafImage;

  /// بيمنع فتح المعرض أو طلب الإذن مرتين لو المستخدم ضغط بسرعة.
  bool _isAcquiring = false;

  /// كل طلب تحليل (أو reset) بياخد رقم جديد. لو طلب قديم خلص متأخر والرقم
  /// اتغيّر، بنتجاهل نتيجته بدل ما نعرضها على صورة مش بتاعتها.
  int _requestToken = 0;
  int _acquisitionToken = 0;

  bool get _isAnalyzing => state is LeafScanLoading;

  // ---------------------------------------------------------------------------
  // الحصول على صورة
  // ---------------------------------------------------------------------------

  /// قبل فتح الكاميرا: true لو الإذن متاح.
  /// لو لأ بيعمل emit لـ Failure (من غير صورة) وبيرجع false.
  // Future<bool> prepareCamera() async {
  //   if (_isAcquiring || _isAnalyzing) return false;
  //   _isAcquiring = true;
  //   try {
  //     final failure = await _imageSourceService.requestCameraPermission();
  //     if (failure == null) return true;
  //     _emitIfOpen(LeafScanFailure(failure));
  //     return false;
  //   } catch (error) {
  //     debugPrint('prepareCamera failed unexpectedly: ${error.runtimeType}');
  //     _emitIfOpen(LeafScanFailure(const UnknownFailure()));
  //     return false;
  //   } finally {
  //     _isAcquiring = false;
  //   }
  // }

  Future<bool> prepareCamera() async {
    if (_isAcquiring || _isAnalyzing) return false;

    final token = ++_acquisitionToken;
    _isAcquiring = true;

    try {
      final failure = await _imageSourceService.requestCameraPermission();

      if (isClosed || token != _acquisitionToken) return false;

      if (failure == null) return true;

      _emitIfOpen(LeafScanFailure(failure));
      return false;
    } catch (error) {
      if (isClosed || token != _acquisitionToken) return false;

      debugPrint('prepareCamera failed unexpectedly: ${error.runtimeType}');
      _emitIfOpen(LeafScanFailure(const UnknownFailure()));
      return false;
    } finally {
      if (token == _acquisitionToken) {
        _isAcquiring = false;
      }
    }
  }

  Future<void> pickFromGallery() =>
      _acquire(() => _imageSourceService.pickFromGallery());

  /// بعد ما شاشة الكاميرا ترجّع مسار الصورة.
  Future<void> onImageCaptured(String path) =>
      _acquire(() => _imageSourceService.validateImage(path));

  Future<void> openSettings() => _imageSourceService.openSettings();

  // ---------------------------------------------------------------------------
  // التحليل
  // ---------------------------------------------------------------------------

  /// بيحلل الصورة [imagePath] (المفروض اتفحصت قبل كده).
  ///
  /// - نفس الصورة وهي بتتحلل: الضغطة بتتتجاهل.
  /// - صورة مختلفة: الطلب الجديد بيتغلب على القديم، ونتيجة القديم بتتجاهل.
  Future<void> classifyImage(String imagePath) async {
    if (isClosed) return;

    final current = state;
    if (current is LeafScanLoading && current.imagePath == imagePath) return;

    final token = ++_requestToken;
    emit(LeafScanLoading(imagePath));
    debugPrint(
      '[TomatoCare] scan_state=loading timestamp=${DateTime.now().toUtc().toIso8601String()}',
    );

    LeafScanState next;
    try {
      final result = await _classifyLeafImage(imagePath);
      next = switch (result) {
        Ok(:final value) => LeafScanSuccess(
          imagePath: imagePath,
          prediction: value,
        ),
        Err(:final failure) => LeafScanFailure(failure, imagePath: imagePath),
      };
    } catch (error) {
      // الـ use case المفروض مبيرميش، بس لو حصل مش بنعرض الخطأ الخام.
      debugPrint('classifyImage failed unexpectedly: ${error.runtimeType}');
      next = LeafScanFailure(const UnknownFailure(), imagePath: imagePath);
    }

    // طلب أحدث أو reset حصل وإحنا مستنيين: النتيجة دي قديمة
    if (token != _requestToken) return;
    debugPrint(
      '[TomatoCare] scan_state=${next is LeafScanSuccess ? "success" : "failure"} '
      '${next is LeafScanFailure ? "failure_type=${next.failure.runtimeType} " : ""}'
      'timestamp=${DateTime.now().toUtc().toIso8601String()}',
    );
    _emitIfOpen(next);
  }

  /// إعادة تحليل آخر صورة فشل تحليلها. من غير صورة سابقة مبيعملش حاجة.
  /// بتتفحص الصورة الأول (ممكن تكون اتمسحت)، ولو بقت غير صالحة بيطلع Failure
  /// من غير imagePath ومفيش طلب شبكة.
  Future<void> retry() {
    final current = state;
    final path = current is LeafScanFailure ? current.imagePath : null;
    if (path == null) return Future<void>.value();
    return _acquire(() => _imageSourceService.validateImage(path));
  }

  /// رجوع للحالة الأولى. بيمسح أي نتيجة أو خطأ، وأي طلب شغال نتيجته
  /// هتتجاهل لما يخلص.
  // void reset() {
  //   _requestToken++;
  //   _emitIfOpen(const LeafScanInitial());
  // }

  void reset() {
    _requestToken++;
    _acquisitionToken++;
    _isAcquiring = false;

    _emitIfOpen(const LeafScanInitial());
  }

  // ---------------------------------------------------------------------------
  // داخلي
  // ---------------------------------------------------------------------------

  // Future<void> _acquire(Future<ImagePickResult> Function() action) async {
  //   if (_isAcquiring || _isAnalyzing) return;
  //   _isAcquiring = true;

  //   String? pickedPath;
  //   try {
  //     final result = await action();
  //     if (isClosed) return;
  //     pickedPath = _applyPickResult(result);
  //   } catch (error) {
  //     debugPrint('image acquisition failed unexpectedly: ${error.runtimeType}');
  //     _emitIfOpen(LeafScanFailure(const UnknownFailure()));
  //   } finally {
  //     _isAcquiring = false;
  //   }

  //   // التحليل برا الـ guard بتاع الاختيار، فـ reset أثناء التحليل
  //   // مبيسيبش الاختيار مقفول لحد ما الطلب القديم يخلص.
  //   if (pickedPath != null) await classifyImage(pickedPath);
  // }

  Future<void> _acquire(Future<ImagePickResult> Function() action) async {
    if (_isAcquiring || _isAnalyzing) return;

    final token = ++_acquisitionToken;
    _isAcquiring = true;

    String? pickedPath;

    try {
      final result = await action();

      if (isClosed || token != _acquisitionToken) return;

      pickedPath = _applyPickResult(result);
    } catch (error) {
      if (isClosed || token != _acquisitionToken) return;

      debugPrint('image acquisition failed unexpectedly: ${error.runtimeType}');
      _emitIfOpen(LeafScanFailure(const UnknownFailure()));
    } finally {
      if (token == _acquisitionToken) {
        _isAcquiring = false;
      }
    }

    if (pickedPath != null && !isClosed && token == _acquisitionToken) {
      await classifyImage(pickedPath);
    }
  }

  /// بيطبّق نتيجة الاختيار على الـ state، وبيرجّع مسار الصورة لو اتاخدت.
  String? _applyPickResult(ImagePickResult result) {
    switch (result) {
      case ImagePicked(:final path):
        _emitIfOpen(LeafScanImageSelected(path));
        return path;
      case ImagePickCancelled():
        return null; // الإلغاء مش error: مفيش emit
      case ImagePickFailed(:final failure):
        _emitIfOpen(LeafScanFailure(failure));
        return null;
    }
  }

  void _emitIfOpen(LeafScanState newState) {
    if (!isClosed) emit(newState);
  }
}
