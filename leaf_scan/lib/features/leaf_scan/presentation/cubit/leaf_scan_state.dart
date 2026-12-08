// lib/features/leaf_scan/presentation/cubit/leaf_scan_state.dart
import 'package:equatable/equatable.dart';

import '../../../../core/errors/failures.dart';
import '../../domain/entities/leaf_prediction.dart';

/// حالات شاشة الفحص:
/// Initial -> ImageSelected -> Loading -> Success أو Failure.
sealed class LeafScanState extends Equatable {
  const LeafScanState();

  @override
  List<Object?> get props => const [];
}

/// مفيش صورة لسه.
final class LeafScanInitial extends LeafScanState {
  const LeafScanInitial();
}

/// صورة اتاخدت وصالحة (التحليل بيبدأ مباشرة بعدها).
final class LeafScanImageSelected extends LeafScanState {
  const LeafScanImageSelected(this.imagePath);

  final String imagePath;

  @override
  List<Object?> get props => [imagePath];
}

/// الصورة بتتحلل دلوقتي (الطلب راح للـ API).
final class LeafScanLoading extends LeafScanState {
  const LeafScanLoading(this.imagePath);

  final String imagePath;

  @override
  List<Object?> get props => [imagePath];
}

/// وصلت نتيجة صالحة تخص الصورة دي.
final class LeafScanSuccess extends LeafScanState {
  const LeafScanSuccess({required this.imagePath, required this.prediction});

  final String imagePath;
  final LeafPrediction prediction;

  @override
  List<Object?> get props => [imagePath, prediction];
}

/// حصل خطأ.
/// - imagePath != null: فشل تحليل (في صورة نقدر نعيد المحاولة عليها).
/// - imagePath == null: فشل في الحصول على صورة (إذن، ملف غير صالح...).
final class LeafScanFailure extends LeafScanState {
  LeafScanFailure(this.failure, {this.imagePath}) : _token = Object();

  final Failure failure;
  final String? imagePath;

  // كل خطأ جديد لازم يتعامل كحدث جديد حتى لو نفس النوع (مثلاً رفض الإذن
  // مرتين ورا بعض)، وإلا الـ Bloc هيتجاهل الـ emit التاني.
  final Object _token;

  @override
  List<Object?> get props => [failure, imagePath, _token];
}
