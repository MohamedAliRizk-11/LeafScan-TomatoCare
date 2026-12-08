// lib/core/di/injection_container.dart
import 'package:dio/dio.dart';
import 'package:get_it/get_it.dart';

import '../../app/shell/shell_tab_controller.dart';
import '../../features/leaf_scan/data/datasources/leaf_scan_remote_data_source.dart';
import '../../features/leaf_scan/data/repositories/leaf_scan_repository_impl.dart';
import '../../features/leaf_scan/data/services/image_source_service_impl.dart';
import '../../features/leaf_scan/domain/repositories/leaf_scan_repository.dart';
import '../../features/leaf_scan/domain/services/image_source_service.dart';
import '../../features/leaf_scan/domain/usecases/classify_leaf_image.dart';
import '../../features/leaf_scan/presentation/cubit/leaf_scan_cubit.dart';
import '../network/dio_client.dart';

/// service locator واحد للتطبيق كله.
final GetIt sl = GetIt.instance;

/// المكان الوحيد اللي بنسجل فيه الـ dependencies.
Future<void> initDependencies() async {
  sl.registerLazySingleton<ShellTabController>(ShellTabController.new);

  // Network (Group 3)
  sl.registerLazySingleton<Dio>(createDio);

  // Data sources (Group 3)
  sl.registerLazySingleton<LeafScanRemoteDataSource>(
    () => LeafScanRemoteDataSourceImpl(sl<Dio>()),
  );

  // Repositories (Group 3)
  sl.registerLazySingleton<LeafScanRepository>(
    () => LeafScanRepositoryImpl(sl<LeafScanRemoteDataSource>()),
  );

  // Services
  sl.registerLazySingleton<ImageSourceService>(() => ImageSourceServiceImpl());

  // Use cases (Group 3)
  sl.registerLazySingleton<ClassifyLeafImage>(
    () => ClassifyLeafImage(sl<LeafScanRepository>()),
  );

  // Cubits (factory: كل BlocProvider ياخد نسخة جديدة) (Group 4)
  sl.registerFactory<LeafScanCubit>(
    () => LeafScanCubit(sl<ImageSourceService>(), sl<ClassifyLeafImage>()),
  );
}
