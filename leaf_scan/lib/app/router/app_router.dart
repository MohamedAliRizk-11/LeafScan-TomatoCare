// lib/app/router/app_router.dart
import 'package:flutter/material.dart';

import '../../features/leaf_scan/presentation/pages/camera_page.dart';
import '../../features/leaf_scan/presentation/pages/result_page.dart';
import '../shell/main_shell.dart';
import 'app_routes.dart';

// export عشان أي ملف كان بيستورد AppRoutes من هنا (زي app.dart) يفضل شغال.
export 'app_routes.dart';

abstract final class AppRouter {
  static Route<dynamic> onGenerateRoute(RouteSettings settings) {
    switch (settings.name) {
      case AppRoutes.camera:
        return MaterialPageRoute<CameraPageResult>(
          settings: settings,
          builder: (_) => const CameraPage(),
        );
      case AppRoutes.result:
        // الشاشة بتقرا النتيجة من LeafScanCubit، فمفيش arguments.
        return MaterialPageRoute<void>(
          settings: settings,
          builder: (_) => const ResultPage(),
        );
      case AppRoutes.shell:
      default:
        return MaterialPageRoute<void>(
          settings: settings,
          builder: (_) => const MainShell(),
        );
    }
  }
}
