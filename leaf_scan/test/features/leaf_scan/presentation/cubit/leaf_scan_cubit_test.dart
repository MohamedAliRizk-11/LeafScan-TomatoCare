// test/features/leaf_scan/presentation/cubit/leaf_scan_cubit_test.dart
import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:leaf_scan/core/errors/failures.dart';
import 'package:leaf_scan/core/errors/result.dart';
import 'package:leaf_scan/features/leaf_scan/domain/entities/class_score.dart';
import 'package:leaf_scan/features/leaf_scan/domain/entities/image_pick_result.dart';
import 'package:leaf_scan/features/leaf_scan/domain/entities/leaf_prediction.dart';
import 'package:leaf_scan/features/leaf_scan/domain/services/image_source_service.dart';
import 'package:leaf_scan/features/leaf_scan/domain/usecases/classify_leaf_image.dart';
import 'package:leaf_scan/features/leaf_scan/presentation/cubit/leaf_scan_cubit.dart';
import 'package:leaf_scan/features/leaf_scan/presentation/cubit/leaf_scan_state.dart';

const _predictionA = LeafPrediction(
  classId: 'late_blight',
  confidence: 0.87,
  alternatives: [
    ClassScore(classId: 'early_blight', confidence: 0.08),
    ClassScore(classId: 'target_spot', confidence: 0.03),
  ],
);

const _predictionB = LeafPrediction(classId: 'healthy', confidence: 0.95);

/// خدمة صور وهمية: بنتحكم في اللي بترجّعه ونسجّل استدعاءاتها.
class _FakeImageSourceService implements ImageSourceService {
  Failure? cameraPermissionFailure;
  Completer<Failure?>? cameraPermissionCompleter;

  Future<ImagePickResult> Function() onPickFromGallery = () async =>
      const ImagePickCancelled();

  Future<ImagePickResult> Function(String path) onValidate = (path) async =>
      ImagePicked(path);

  int galleryCalls = 0;
  int settingsCalls = 0;
  final List<String> validatedPaths = [];

  // @override
  // Future<Failure?> requestCameraPermission() async => cameraPermissionFailure;

  @override
  Future<Failure?> requestCameraPermission() {
    final completer = cameraPermissionCompleter;
    if (completer != null) return completer.future;

    return Future.value(cameraPermissionFailure);
  }

  @override
  Future<ImagePickResult> pickFromGallery() {
    galleryCalls++;
    return onPickFromGallery();
  }

  @override
  Future<ImagePickResult> validateImage(String path) {
    validatedPaths.add(path);
    return onValidate(path);
  }

  @override
  Future<void> openSettings() async {
    settingsCalls++;
  }
}

/// use case وهمي: بنتحكم في اللي بيرجّعه ونسجّل المسارات.
class _FakeClassifyLeafImage implements ClassifyLeafImage {
  Future<Result<LeafPrediction>> Function(String path) handler = (_) async =>
      const Ok<LeafPrediction>(_predictionA);

  final List<String> calls = [];

  @override
  Future<Result<LeafPrediction>> call(String imagePath) {
    calls.add(imagePath);
    return handler(imagePath);
  }
}

/// مطابق لـ state فشل: نوع الـ Failure ومسار الصورة (null = من غير صورة).
Matcher _failureState({required Matcher failure, Object? imagePath}) {
  return isA<LeafScanFailure>()
      .having((s) => s.failure, 'failure', failure)
      .having((s) => s.imagePath, 'imagePath', imagePath);
}

/// بيدّي فرصة للـ stream يوصّل الـ states المتأخرة.
Future<void> _pump() => Future<void>.delayed(Duration.zero);

void main() {
  late _FakeImageSourceService imageService;
  late _FakeClassifyLeafImage classify;
  late LeafScanCubit cubit;
  late List<LeafScanState> states;
  late StreamSubscription<LeafScanState> subscription;

  setUp(() {
    imageService = _FakeImageSourceService();
    classify = _FakeClassifyLeafImage();
    cubit = LeafScanCubit(imageService, classify);
    states = [];
    subscription = cubit.stream.listen(states.add);
  });

  tearDown(() async {
    await subscription.cancel();
    await cubit.close();
  });

  test('الحالة الأولى Initial', () {
    expect(cubit.state, const LeafScanInitial());
  });

  group('classifyImage', () {
    test('Loading بيتبعت قبل Success', () async {
      await cubit.classifyImage('/a.jpg');
      await _pump();

      expect(states, [
        const LeafScanLoading('/a.jpg'),
        const LeafScanSuccess(imagePath: '/a.jpg', prediction: _predictionA),
      ]);
    });

    test('النجاح بيحمل LeafPrediction كاملة (الثقة والبدائل)', () async {
      await cubit.classifyImage('/a.jpg');

      final state = cubit.state as LeafScanSuccess;
      expect(state.imagePath, '/a.jpg');
      expect(state.prediction, _predictionA);
      expect(state.prediction.confidence, 0.87);
      expect(state.prediction.alternatives.map((a) => a.classId), [
        'early_blight',
        'target_spot',
      ]);
    });

    test('Failure من الـ domain بيطلّع Failure ومعاه مسار الصورة', () async {
      classify.handler = (_) async =>
          const Err<LeafPrediction>(ServerFailure());

      await cubit.classifyImage('/a.jpg');
      await _pump();

      expect(states, [
        const LeafScanLoading('/a.jpg'),
        _failureState(failure: isA<ServerFailure>(), imagePath: '/a.jpg'),
      ]);
    });

    test(
      'استثناء غير متوقع بيتحول UnknownFailure من غير ما الـ Cubit يقع',
      () async {
        classify.handler = (_) async => throw StateError('boom');

        await cubit.classifyImage('/a.jpg');
        await _pump();

        expect(states, [
          const LeafScanLoading('/a.jpg'),
          _failureState(failure: isA<UnknownFailure>(), imagePath: '/a.jpg'),
        ]);
      },
    );

    test('ضغطة مكررة على نفس الصورة أثناء التحليل بتتتجاهل', () async {
      final completer = Completer<Result<LeafPrediction>>();
      classify.handler = (_) => completer.future;

      final first = cubit.classifyImage('/a.jpg');
      final second = cubit.classifyImage('/a.jpg');
      completer.complete(const Ok<LeafPrediction>(_predictionA));
      await Future.wait([first, second]);

      expect(classify.calls, ['/a.jpg']);
    });

    test('طلب أحدث بصورة مختلفة مبيتكتبش عليه لو القديم خلص بعده', () async {
      final first = Completer<Result<LeafPrediction>>();
      final second = Completer<Result<LeafPrediction>>();
      classify.handler = (path) =>
          path == '/a.jpg' ? first.future : second.future;

      final firstCall = cubit.classifyImage('/a.jpg');
      final secondCall = cubit.classifyImage('/b.jpg');

      second.complete(const Ok<LeafPrediction>(_predictionB));
      await secondCall;
      const expected = LeafScanSuccess(
        imagePath: '/b.jpg',
        prediction: _predictionB,
      );
      expect(cubit.state, expected);

      // القديم يخلص بعد الأحدث: لازم يتتجاهل
      first.complete(const Ok<LeafPrediction>(_predictionA));
      await firstCall;
      await _pump();

      expect(cubit.state, expected);
      expect(states, [
        const LeafScanLoading('/a.jpg'),
        const LeafScanLoading('/b.jpg'),
        expected,
      ]);
    });

    test('القديم لو خلص قبل الأحدث نتيجته بتتتجاهل برضه', () async {
      final first = Completer<Result<LeafPrediction>>();
      final second = Completer<Result<LeafPrediction>>();
      classify.handler = (path) =>
          path == '/a.jpg' ? first.future : second.future;

      final firstCall = cubit.classifyImage('/a.jpg');
      final secondCall = cubit.classifyImage('/b.jpg');

      first.complete(const Ok<LeafPrediction>(_predictionA));
      await firstCall;
      await _pump();
      expect(cubit.state, const LeafScanLoading('/b.jpg'));

      second.complete(const Ok<LeafPrediction>(_predictionB));
      await secondCall;
      expect(
        cubit.state,
        const LeafScanSuccess(imagePath: '/b.jpg', prediction: _predictionB),
      );
    });

    test('قفل الـ Cubit أثناء التحليل آمن (من غير أي استثناء)', () async {
      final completer = Completer<Result<LeafPrediction>>();
      classify.handler = (_) => completer.future;

      final call = cubit.classifyImage('/a.jpg');
      await _pump();
      await cubit.close();
      completer.complete(const Ok<LeafPrediction>(_predictionA));

      await expectLater(call, completes);
      expect(cubit.isClosed, isTrue);
      expect(states.whereType<LeafScanSuccess>(), isEmpty);
    });

    test('classifyImage بعد قفل الـ Cubit مبيعملش حاجة', () async {
      await cubit.close();

      await expectLater(cubit.classifyImage('/a.jpg'), completes);

      expect(classify.calls, isEmpty);
    });
  });

  test('Reset أثناء فتح المعرض: الصورة القديمة يتم تجاهلها', () async {
    final completer = Completer<ImagePickResult>();
    imageService.onPickFromGallery = () => completer.future;

    final call = cubit.pickFromGallery();
    await _pump();

    cubit.reset();

    completer.complete(const ImagePicked('/old.jpg'));
    await call;
    await _pump();

    expect(cubit.state, const LeafScanInitial());
    expect(classify.calls, isEmpty);
    expect(states.whereType<LeafScanImageSelected>(), isEmpty);
    expect(states.whereType<LeafScanLoading>(), isEmpty);
  });

  test('Reset أثناء انتظار إذن الكاميرا: الرفض القديم يتم تجاهله', () async {
    final completer = Completer<Failure?>();
    imageService.cameraPermissionCompleter = completer;

    final call = cubit.prepareCamera();
    await _pump();

    cubit.reset();

    completer.complete(const PermissionDeniedFailure());

    expect(await call, isFalse);
    await _pump();

    expect(cubit.state, const LeafScanInitial());
    expect(states.whereType<LeafScanFailure>(), isEmpty);
  });

  test('اختيار صورة جديدة بعد Reset يعمل بصورة طبيعية', () async {
    final completer = Completer<ImagePickResult>();
    imageService.onPickFromGallery = () => completer.future;

    final oldCall = cubit.pickFromGallery();
    await _pump();

    cubit.reset();

    imageService.onPickFromGallery = () async => const ImagePicked('/new.jpg');

    classify.handler = (_) async => const Ok<LeafPrediction>(_predictionB);

    await cubit.pickFromGallery();

    completer.complete(const ImagePicked('/old.jpg'));
    await oldCall;
    await _pump();

    expect(
      cubit.state,
      const LeafScanSuccess(imagePath: '/new.jpg', prediction: _predictionB),
    );

    expect(classify.calls, ['/new.jpg']);
  });

  group('retry', () {
    test('بيعيد تحليل نفس الصورة بعد فحصها', () async {
      classify.handler = (_) async =>
          const Err<LeafPrediction>(ServerFailure());
      await cubit.classifyImage('/a.jpg');
      classify.handler = (_) async => const Ok<LeafPrediction>(_predictionA);
      await _pump();
      states.clear();

      await cubit.retry();
      await _pump();

      expect(imageService.validatedPaths, ['/a.jpg']);
      expect(classify.calls, ['/a.jpg', '/a.jpg']);
      expect(states, [
        const LeafScanImageSelected('/a.jpg'),
        const LeafScanLoading('/a.jpg'),
        const LeafScanSuccess(imagePath: '/a.jpg', prediction: _predictionA),
      ]);
    });

    test('من غير صورة سابقة (Initial) مبيعملش حاجة ومفيش crash', () async {
      await expectLater(cubit.retry(), completes);
      await _pump();

      expect(states, isEmpty);
      expect(classify.calls, isEmpty);
      expect(imageService.validatedPaths, isEmpty);
    });

    test('بعد فشل في الحصول على صورة (من غير مسار) مبيعملش حاجة', () async {
      imageService.cameraPermissionFailure = const PermissionDeniedFailure();
      await cubit.prepareCamera();
      await _pump();
      states.clear();

      await cubit.retry();
      await _pump();

      expect(states, isEmpty);
      expect(classify.calls, isEmpty);
    });

    test('من Success مبيعملش حاجة', () async {
      await cubit.classifyImage('/a.jpg');
      await _pump();
      states.clear();

      await cubit.retry();
      await _pump();

      expect(states, isEmpty);
      expect(classify.calls, ['/a.jpg']);
    });

    test(
      'لو الصورة بقت غير صالحة: Failure من غير مسار ومفيش طلب شبكة',
      () async {
        classify.handler = (_) async =>
            const Err<LeafPrediction>(ServerFailure());
        await cubit.classifyImage('/a.jpg');
        imageService.onValidate = (_) async =>
            const ImagePickFailed(InvalidImageFailure());
        await _pump();
        states.clear();

        await cubit.retry();
        await _pump();

        expect(states, [
          _failureState(failure: isA<InvalidImageFailure>(), imagePath: null),
        ]);
        expect(classify.calls, ['/a.jpg']); // مفيش طلب تاني
      },
    );
  });

  group('reset', () {
    test('بيمسح النتيجة السابقة', () async {
      await cubit.classifyImage('/a.jpg');
      expect(cubit.state, isA<LeafScanSuccess>());

      cubit.reset();

      expect(cubit.state, const LeafScanInitial());
    });

    test('بيمسح الخطأ السابق', () async {
      classify.handler = (_) async =>
          const Err<LeafPrediction>(ServerFailure());
      await cubit.classifyImage('/a.jpg');
      expect(cubit.state, isA<LeafScanFailure>());

      cubit.reset();

      expect(cubit.state, const LeafScanInitial());
    });

    test('أثناء التحليل: نتيجة الطلب المتأخرة بتتتجاهل', () async {
      final completer = Completer<Result<LeafPrediction>>();
      classify.handler = (_) => completer.future;

      final call = cubit.classifyImage('/a.jpg');
      await _pump();
      cubit.reset();
      completer.complete(const Ok<LeafPrediction>(_predictionA));
      await call;
      await _pump();

      expect(cubit.state, const LeafScanInitial());
    });
  });

  group('اختيار الصورة', () {
    test('من المعرض: ImageSelected ثم Loading ثم Success', () async {
      imageService.onPickFromGallery = () async =>
          const ImagePicked('/leaf.jpg');

      await cubit.pickFromGallery();
      await _pump();

      expect(states, [
        const LeafScanImageSelected('/leaf.jpg'),
        const LeafScanLoading('/leaf.jpg'),
        const LeafScanSuccess(imagePath: '/leaf.jpg', prediction: _predictionA),
      ]);
    });

    test('من الكاميرا (بعد الفحص): نفس التسلسل', () async {
      await cubit.onImageCaptured('/shot.jpg');
      await _pump();

      expect(imageService.validatedPaths, ['/shot.jpg']);
      expect(states, [
        const LeafScanImageSelected('/shot.jpg'),
        const LeafScanLoading('/shot.jpg'),
        const LeafScanSuccess(imagePath: '/shot.jpg', prediction: _predictionA),
      ]);
    });

    test('إلغاء المعرض مش error: مفيش state ومفيش تحليل', () async {
      imageService.onPickFromGallery = () async => const ImagePickCancelled();

      await cubit.pickFromGallery();
      await _pump();

      expect(states, isEmpty);
      expect(classify.calls, isEmpty);
    });

    test('صورة غير صالحة: Failure من غير مسار ومفيش تحليل', () async {
      imageService.onPickFromGallery = () async =>
          const ImagePickFailed(UnsupportedImageFailure());

      await cubit.pickFromGallery();
      await _pump();

      expect(states, [
        _failureState(failure: isA<UnsupportedImageFailure>(), imagePath: null),
      ]);
      expect(classify.calls, isEmpty);
    });

    test('استثناء غير متوقع من الـ picker بيتحول UnknownFailure', () async {
      imageService.onPickFromGallery = () async => throw StateError('crash');

      await cubit.pickFromGallery();
      await _pump();

      expect(states, [
        _failureState(failure: isA<UnknownFailure>(), imagePath: null),
      ]);
    });

    test('صورة جديدة بعد نتيجة قديمة بتبدأ من جديد', () async {
      imageService.onPickFromGallery = () async =>
          const ImagePicked('/old.jpg');
      await cubit.pickFromGallery();
      await _pump();
      states.clear();

      imageService.onPickFromGallery = () async =>
          const ImagePicked('/new.jpg');
      classify.handler = (_) async => const Ok<LeafPrediction>(_predictionB);
      await cubit.pickFromGallery();
      await _pump();

      expect(states, [
        const LeafScanImageSelected('/new.jpg'),
        const LeafScanLoading('/new.jpg'),
        const LeafScanSuccess(imagePath: '/new.jpg', prediction: _predictionB),
      ]);
    });

    test('الاختيار مقفول أثناء التحليل', () async {
      final completer = Completer<Result<LeafPrediction>>();
      classify.handler = (_) => completer.future;
      imageService.onPickFromGallery = () async =>
          const ImagePicked('/leaf.jpg');

      final first = cubit.pickFromGallery();
      await _pump();
      expect(cubit.state, isA<LeafScanLoading>());

      await cubit.pickFromGallery(); // لازم يتتجاهل
      expect(imageService.galleryCalls, 1);

      completer.complete(const Ok<LeafPrediction>(_predictionA));
      await first;
    });

    test('ضغطة مكررة أثناء فتح المعرض بتتتجاهل', () async {
      final completer = Completer<ImagePickResult>();
      imageService.onPickFromGallery = () => completer.future;

      final first = cubit.pickFromGallery();
      await cubit.pickFromGallery(); // لازم يتتجاهل
      completer.complete(const ImagePickCancelled());
      await first;

      expect(imageService.galleryCalls, 1);
    });

    test('قفل الـ Cubit أثناء فتح المعرض آمن ومفيش تحليل', () async {
      final completer = Completer<ImagePickResult>();
      imageService.onPickFromGallery = () => completer.future;

      final call = cubit.pickFromGallery();
      await _pump();
      await cubit.close();
      completer.complete(const ImagePicked('/leaf.jpg'));

      await expectLater(call, completes);
      expect(classify.calls, isEmpty);
    });
  });

  group('الكاميرا والإعدادات', () {
    test('prepareCamera: الإذن متاح يرجع true من غير state', () async {
      expect(await cubit.prepareCamera(), isTrue);
      await _pump();

      expect(states, isEmpty);
    });

    test(
      'prepareCamera: الرفض يرجع false ويطلّع Failure من غير مسار',
      () async {
        imageService.cameraPermissionFailure = const PermissionDeniedFailure();

        expect(await cubit.prepareCamera(), isFalse);
        await _pump();

        expect(states, [
          _failureState(
            failure: isA<PermissionDeniedFailure>(),
            imagePath: null,
          ),
        ]);
      },
    );

    test('prepareCamera: الرفض النهائي', () async {
      imageService.cameraPermissionFailure =
          const PermissionPermanentlyDeniedFailure();

      expect(await cubit.prepareCamera(), isFalse);
      expect(
        cubit.state,
        _failureState(
          failure: isA<PermissionPermanentlyDeniedFailure>(),
          imagePath: null,
        ),
      );
    });

    test('openSettings بينادي الخدمة', () async {
      await cubit.openSettings();

      expect(imageService.settingsCalls, 1);
    });
  });
}
