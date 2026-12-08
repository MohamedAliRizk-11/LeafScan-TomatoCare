// test/helpers/test_leaf_scan_cubit.dart
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:leaf_scan/app/router/app_router.dart';
import 'package:leaf_scan/app/theme/app_theme.dart';
import 'package:leaf_scan/core/errors/failures.dart';
import 'package:leaf_scan/core/errors/result.dart';
import 'package:leaf_scan/features/leaf_scan/domain/entities/image_pick_result.dart';
import 'package:leaf_scan/features/leaf_scan/domain/entities/leaf_prediction.dart';
import 'package:leaf_scan/features/leaf_scan/domain/services/image_source_service.dart';
import 'package:leaf_scan/features/leaf_scan/domain/usecases/classify_leaf_image.dart';
import 'package:leaf_scan/features/leaf_scan/presentation/cubit/leaf_scan_cubit.dart';
import 'package:leaf_scan/features/leaf_scan/presentation/cubit/leaf_scan_state.dart';
import 'package:leaf_scan/features/leaf_scan/presentation/pages/scan_page.dart';

class _NoopImageSourceService implements ImageSourceService {
  @override
  Future<Failure?> requestCameraPermission() async => null;

  @override
  Future<ImagePickResult> pickFromGallery() async => const ImagePickCancelled();

  @override
  Future<ImagePickResult> validateImage(String path) async => ImagePicked(path);

  @override
  Future<void> openSettings() async {}
}

class _NoopClassifyLeafImage implements ClassifyLeafImage {
  @override
  Future<Result<LeafPrediction>> call(String imagePath) async =>
      const Err<LeafPrediction>(UnknownFailure());
}

/// Cubit للاختبار بس: بنبدأ بأي state، وبنغيّرها بـ [setState]، وبنعد
/// استدعاءات الـ UI له. الدوال اللي بتلمس الخدمات (معرض/كاميرا/retry...)
/// متتنفذش فعلياً، بتتعدّ بس. [reset] بتفضل حقيقية.
class TestLeafScanCubit extends LeafScanCubit {
  TestLeafScanCubit([LeafScanState initialState = const LeafScanInitial()])
    : super(_NoopImageSourceService(), _NoopClassifyLeafImage()) {
    if (initialState is! LeafScanInitial) emit(initialState);
  }

  /// نتيجة prepareCamera (false = الإذن مرفوض فمفيش تنقل للكاميرا).
  bool cameraAllowed = false;

  int prepareCameraCalls = 0;
  int pickFromGalleryCalls = 0;
  int retryCalls = 0;
  int resetCalls = 0;
  int openSettingsCalls = 0;

  void setState(LeafScanState newState) => emit(newState);

  @override
  Future<bool> prepareCamera() async {
    prepareCameraCalls++;
    return cameraAllowed;
  }

  @override
  Future<void> pickFromGallery() async {
    pickFromGalleryCalls++;
  }

  @override
  Future<void> retry() async {
    retryCalls++;
  }

  @override
  Future<void> openSettings() async {
    openSettingsCalls++;
  }

  @override
  void reset() {
    resetCalls++;
    super.reset();
  }
}

/// تطبيق اختبار: نفس الـ theme والـ RTL والـ router بتوع التطبيق، والـ Cubit
/// متوفر فوق الـ MaterialApp زي ما في app.dart.
Widget buildLeafScanTestApp(LeafScanCubit cubit, {Widget? home}) {
  return BlocProvider<LeafScanCubit>.value(
    value: cubit,
    child: MaterialApp(
      theme: AppTheme.light,
      locale: const Locale('ar'),
      supportedLocales: const [Locale('ar')],
      localizationsDelegates: const [
        GlobalMaterialLocalizations.delegate,
        GlobalWidgetsLocalizations.delegate,
        GlobalCupertinoLocalizations.delegate,
      ],
      home: home ?? const Scaffold(body: ScanPage()),
      onGenerateRoute: AppRouter.onGenerateRoute,
    ),
  );
}

/// شاشة طويلة عشان كل المحتوى يبان من غير scroll.
void useTallScreen(WidgetTester tester) {
  tester.view.physicalSize = const Size(900, 2400);
  tester.view.devicePixelRatio = 1.0;
  addTearDown(tester.view.resetPhysicalSize);
  addTearDown(tester.view.resetDevicePixelRatio);
}
