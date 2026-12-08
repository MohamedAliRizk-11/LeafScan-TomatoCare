// lib/app/app.dart
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_localizations/flutter_localizations.dart';

import '../core/di/injection_container.dart';
import '../features/leaf_scan/presentation/cubit/leaf_scan_cubit.dart';
import 'localization/app_strings.dart';
import 'router/app_router.dart';
import 'theme/app_theme.dart';

class LeafScanApp extends StatelessWidget {
  const LeafScanApp({super.key});

  @override
  Widget build(BuildContext context) {
    // الـ Cubit فوق MaterialApp عشان كل الشاشات (الفحص، الكاميرا،
    // والنتيجة لاحقاً) تشوف نفس النسخة.
    return BlocProvider<LeafScanCubit>(
      create: (_) => sl<LeafScanCubit>(),
      child: MaterialApp(
        title: AppStrings.appName,
        debugShowCheckedModeBanner: false,
        theme: AppTheme.light,
        // locale عربي => Flutter بيعكس الـ layout لـ RTL تلقائياً
        locale: const Locale('ar'),
        supportedLocales: const [Locale('ar')],
        localizationsDelegates: const [
          GlobalMaterialLocalizations.delegate,
          GlobalWidgetsLocalizations.delegate,
          GlobalCupertinoLocalizations.delegate,
        ],
        initialRoute: AppRoutes.shell,
        onGenerateRoute: AppRouter.onGenerateRoute,
      ),
    );
  }
}
