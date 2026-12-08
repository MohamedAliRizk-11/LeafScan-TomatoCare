// test/core/di/injection_container_test.dart
import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:leaf_scan/core/constants/api_constants.dart';
import 'package:leaf_scan/core/di/injection_container.dart';
import 'package:leaf_scan/features/leaf_scan/data/datasources/leaf_scan_remote_data_source.dart';
import 'package:leaf_scan/features/leaf_scan/data/repositories/leaf_scan_repository_impl.dart';
import 'package:leaf_scan/features/leaf_scan/domain/repositories/leaf_scan_repository.dart';
import 'package:leaf_scan/features/leaf_scan/domain/usecases/classify_leaf_image.dart';
import 'package:leaf_scan/features/leaf_scan/presentation/cubit/leaf_scan_cubit.dart';

void main() {
  setUp(() async {
    await sl.reset();
    await initDependencies();
  });

  test('طبقة الـ API متسجلة وكل واحدة بتتبني', () {
    expect(sl<Dio>().options.baseUrl, ApiConstants.baseUrl);
    expect(sl<LeafScanRemoteDataSource>(), isA<LeafScanRemoteDataSourceImpl>());
    expect(sl<LeafScanRepository>(), isA<LeafScanRepositoryImpl>());
    expect(sl<ClassifyLeafImage>(), isA<ClassifyLeafImage>());
  });

  test('الـ Cubit لسه بيتبني زي ما كان', () async {
    final cubit = sl<LeafScanCubit>();
    addTearDown(cubit.close);

    expect(cubit, isA<LeafScanCubit>());
  });
}
