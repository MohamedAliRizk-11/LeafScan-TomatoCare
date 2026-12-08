// test/features/leaf_scan/data/datasources/leaf_scan_remote_data_source_test.dart
import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:leaf_scan/core/errors/exceptions.dart';
import 'package:leaf_scan/features/leaf_scan/data/datasources/leaf_scan_remote_data_source.dart';

/// بديل لـ HttpClientAdapter بيرد بالنتيجة اللي نحددها من غير شبكة،
/// وبيسجّل آخر طلب عشان نفحصه.
class _FakeAdapter implements HttpClientAdapter {
  _FakeAdapter(this._handler);

  final Future<ResponseBody> Function(RequestOptions options) _handler;
  RequestOptions? lastOptions;
  int calls = 0;

  // @override
  // Future<ResponseBody> fetch(
  //   RequestOptions options,
  //   Stream<Uint8List>? requestStream,
  //   Future<void>? cancelFuture,
  // ) {
  //   calls++;
  //   lastOptions = options;
  //   return _handler(options);
  // }
  @override
  Future<ResponseBody> fetch(
    RequestOptions options,
    Stream<Uint8List>? requestStream,
    Future<void>? cancelFuture,
  ) async {
    calls++;
    lastOptions = options;

    // استهلاك Stream الطلب حتى يتم إغلاق ملف الصورة.
    await requestStream?.drain<void>();

    return _handler(options);
  }

  @override
  void close({bool force = false}) {}
}

ResponseBody _jsonResponse(Object body, {int status = 200}) {
  return ResponseBody.fromString(
    jsonEncode(body),
    status,
    headers: {
      Headers.contentTypeHeader: [Headers.jsonContentType],
    },
  );
}

const Map<String, dynamic> _successBody = {
  'success': true,
  'predicted_class': 'late_blight',
  'confidence': 87.0,
  'top_predictions': [
    {'class_name': 'late_blight', 'confidence': 87.0},
    {'class_name': 'early_blight', 'confidence': 8.0},
    {'class_name': 'target_spot', 'confidence': 3.0},
  ],
  'notice': 'AI prediction only.',
};

void main() {
  late Directory tempDir;
  late String jpgPath;

  setUp(() {
    tempDir = Directory.systemTemp.createTempSync('leaf_scan_ds_test');
    jpgPath = (File(
      '${tempDir.path}/leaf.jpg',
    )..writeAsBytesSync([1, 2, 3])).path;
  });

  tearDown(() {
    tempDir.deleteSync(recursive: true);
  });

  _FakeAdapter adapterFor(
    Future<ResponseBody> Function(RequestOptions) handler,
  ) => _FakeAdapter(handler);

  LeafScanRemoteDataSourceImpl dataSourceWith(_FakeAdapter adapter) {
    final dio = Dio(BaseOptions(baseUrl: 'http://test.local'))
      ..httpClientAdapter = adapter;
    return LeafScanRemoteDataSourceImpl(dio);
  }

  group('الطلب', () {
    test('POST على /predict بـ multipart والحقل اسمه file بالظبط', () async {
      final adapter = adapterFor((_) async => _jsonResponse(_successBody));

      await dataSourceWith(adapter).classify(jpgPath);

      final options = adapter.lastOptions!;
      expect(options.method, 'POST');
      expect(options.path, '/predict');
      expect(options.data, isA<FormData>());

      final formData = options.data as FormData;
      expect(formData.fields, isEmpty);
      expect(formData.files.length, 1);
      expect(formData.files.single.key, 'file');
      expect(formData.files.single.value.filename, 'leaf.jpg');
      expect(
        formData.files.single.value.contentType.toString(),
        contains('image/jpeg'),
      );
    });

    test('صورة png بتتبعت بنوع image/png', () async {
      final pngPath = (File(
        '${tempDir.path}/leaf.png',
      )..writeAsBytesSync([1, 2, 3])).path;
      final adapter = adapterFor((_) async => _jsonResponse(_successBody));

      await dataSourceWith(adapter).classify(pngPath);

      final formData = adapter.lastOptions!.data as FormData;
      expect(formData.files.single.key, 'file');
      expect(
        formData.files.single.value.contentType.toString(),
        contains('image/png'),
      );
    });

    test('صيغة مش مدعومة: UnsupportedImageException من غير أي طلب', () async {
      final txtPath = (File(
        '${tempDir.path}/notes.txt',
      )..writeAsBytesSync([1])).path;
      final adapter = adapterFor((_) async => _jsonResponse(_successBody));

      await expectLater(
        dataSourceWith(adapter).classify(txtPath),
        throwsA(isA<UnsupportedImageException>()),
      );
      expect(adapter.calls, 0);
    });

    test('ملف الصورة مش موجود: BadRequestException', () async {
      final adapter = adapterFor((_) async => _jsonResponse(_successBody));

      await expectLater(
        dataSourceWith(adapter).classify('${tempDir.path}/missing.jpg'),
        throwsA(isA<BadRequestException>()),
      );
      expect(adapter.calls, 0);
    });
  });

  group('الرد الناجح', () {
    test('بيتحول لـ PredictionModel بالقيم الصحيحة', () async {
      final adapter = adapterFor((_) async => _jsonResponse(_successBody));

      final model = await dataSourceWith(adapter).classify(jpgPath);

      expect(model.predictedClass, 'late_blight');
      expect(model.confidencePercent, 87.0);
      expect(model.topPredictions.map((s) => s.className), [
        'late_blight',
        'early_blight',
        'target_spot',
      ]);
      expect(model.notice, 'AI prediction only.');
    });
  });

  group('أخطاء HTTP', () {
    for (final status in [400]) {
      test('كود $status = BadRequestException', () async {
        final adapter = adapterFor(
          (_) async => _jsonResponse({'detail': 'bad'}, status: status),
        );

        await expectLater(
          dataSourceWith(adapter).classify(jpgPath),
          throwsA(isA<BadRequestException>()),
        );
      });
    }

    test('413 image_too_large = UploadTooLargeException', () async {
      final adapter = adapterFor((_) async => _jsonResponse({
        'success': false,
        'detail': {'code': 'image_too_large', 'message': 'too large', 'retry': true},
      }, status: 413));
      await expectLater(
        dataSourceWith(adapter).classify(jpgPath),
        throwsA(isA<UploadTooLargeException>()),
      );
    });

    test('415 = UnsupportedImageException', () async {
      final adapter = adapterFor(
        (_) async => _jsonResponse({'detail': 'unsupported'}, status: 415),
      );
      await expectLater(
        dataSourceWith(adapter).classify(jpgPath),
        throwsA(isA<UnsupportedImageException>()),
      );
    });

    test('422 low quality and uncertainty are distinguished', () async {
      final lowQuality = adapterFor((_) async => _jsonResponse({
        'detail': {'code': 'low_quality_image'},
      }, status: 422));
      await expectLater(
        dataSourceWith(lowQuality).classify(jpgPath),
        throwsA(isA<LowQualityImageException>()),
      );
      final uncertain = adapterFor((_) async => _jsonResponse({
        'detail': {'code': 'uncertain_prediction'},
      }, status: 422));
      await expectLater(
        dataSourceWith(uncertain).classify(jpgPath),
        throwsA(isA<UncertainPredictionException>()),
      );
    });

    for (final status in [404, 500, 503]) {
      test('كود $status = ServerException بنفس الكود', () async {
        final adapter = adapterFor(
          (_) async => _jsonResponse({'detail': 'oops'}, status: status),
        );

        await expectLater(
          dataSourceWith(adapter).classify(jpgPath),
          throwsA(
            isA<ServerException>().having(
              (e) => e.statusCode,
              'statusCode',
              status,
            ),
          ),
        );
      });
    }
  });

  group('أخطاء الشبكة', () {
    Future<ResponseBody> throwDio(
      RequestOptions options,
      DioExceptionType type, {
      Object? error,
    }) async {
      throw DioException(requestOptions: options, type: type, error: error);
    }

    test('connectionError = NoConnectionException', () async {
      final adapter = adapterFor(
        (options) => throwDio(
          options,
          DioExceptionType.connectionError,
          error: const SocketException('no route'),
        ),
      );

      await expectLater(
        dataSourceWith(adapter).classify(jpgPath),
        throwsA(isA<NoConnectionException>()),
      );
    });

    for (final type in [
      DioExceptionType.connectionTimeout,
      DioExceptionType.sendTimeout,
      DioExceptionType.receiveTimeout,
    ]) {
      test('$type = RequestTimeoutException', () async {
        final adapter = adapterFor((options) => throwDio(options, type));

        await expectLater(
          dataSourceWith(adapter).classify(jpgPath),
          throwsA(isA<RequestTimeoutException>()),
        );
      });
    }

    test('badCertificate = ServerException (مفيش تجاوز للشهادات)', () async {
      final adapter = adapterFor(
        (options) => throwDio(options, DioExceptionType.badCertificate),
      );

      await expectLater(
        dataSourceWith(adapter).classify(jpgPath),
        throwsA(isA<ServerException>()),
      );
    });

    test('unknown + SocketException = NoConnectionException', () async {
      final adapter = adapterFor(
        (options) => throwDio(
          options,
          DioExceptionType.unknown,
          error: const SocketException('down'),
        ),
      );

      await expectLater(
        dataSourceWith(adapter).classify(jpgPath),
        throwsA(isA<NoConnectionException>()),
      );
    });

    test('unknown + FormatException = InvalidResponseException', () async {
      final adapter = adapterFor(
        (options) => throwDio(
          options,
          DioExceptionType.unknown,
          error: const FormatException('bad json'),
        ),
      );

      await expectLater(
        dataSourceWith(adapter).classify(jpgPath),
        throwsA(isA<InvalidResponseException>()),
      );
    });

    test('unknown بخطأ غريب = UnexpectedException', () async {
      final adapter = adapterFor(
        (options) =>
            throwDio(options, DioExceptionType.unknown, error: StateError('x')),
      );

      await expectLater(
        dataSourceWith(adapter).classify(jpgPath),
        throwsA(isA<UnexpectedException>()),
      );
    });
  });

  group('رد غير صالح', () {
    test('JSON صالح بس مش object = InvalidResponseException', () async {
      final adapter = adapterFor((_) async => _jsonResponse([1, 2, 3]));

      await expectLater(
        dataSourceWith(adapter).classify(jpgPath),
        throwsA(isA<InvalidResponseException>()),
      );
    });

    test('success = false = InvalidResponseException', () async {
      final adapter = adapterFor(
        (_) async => _jsonResponse({..._successBody, 'success': false}),
      );

      await expectLater(
        dataSourceWith(adapter).classify(jpgPath),
        throwsA(isA<InvalidResponseException>()),
      );
    });

    test('حقول ناقصة = InvalidResponseException', () async {
      final adapter = adapterFor((_) async => _jsonResponse({'success': true}));

      await expectLater(
        dataSourceWith(adapter).classify(jpgPath),
        throwsA(isA<InvalidResponseException>()),
      );
    });
  });
}
