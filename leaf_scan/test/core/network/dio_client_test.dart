// test/core/network/dio_client_test.dart
import 'package:flutter_test/flutter_test.dart';
import 'package:leaf_scan/core/constants/api_constants.dart';
import 'package:leaf_scan/core/network/dio_client.dart';

void main() {
  test('createDio بياخد كل الإعدادات من ApiConstants', () {
    final dio = createDio();

    expect(dio.options.baseUrl, ApiConstants.baseUrl);
    expect(dio.options.connectTimeout, ApiConstants.connectTimeout);
    expect(dio.options.sendTimeout, ApiConstants.sendTimeout);
    expect(dio.options.receiveTimeout, ApiConstants.receiveTimeout);
  });

  test('ثوابت الـ API مطابقة للـ contract', () {
    expect(ApiConstants.predictPath, '/predict');
    expect(ApiConstants.imageField, 'file');
  });

  test('العنوان الافتراضي للـ emulator (10.0.2.2) مش 127.0.0.1', () {
    // الاختبار ده بيفترض إنك مش مشغّل الاختبارات بـ --dart-define=API_BASE_URL
    expect(ApiConstants.baseUrl, 'http://10.0.2.2:8000');
  });
}
