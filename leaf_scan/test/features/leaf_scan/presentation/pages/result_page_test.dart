// test/features/leaf_scan/presentation/pages/result_page_test.dart
import 'package:flutter_test/flutter_test.dart';
import 'package:leaf_scan/app/localization/app_strings.dart';
import 'package:leaf_scan/app/shell/shell_tab_controller.dart';
import 'package:leaf_scan/core/di/injection_container.dart';
import 'package:leaf_scan/features/leaf_scan/domain/entities/class_score.dart';
import 'package:leaf_scan/features/leaf_scan/domain/entities/leaf_prediction.dart';
import 'package:leaf_scan/features/leaf_scan/presentation/cubit/leaf_scan_state.dart';
import 'package:leaf_scan/features/leaf_scan/presentation/pages/result_page.dart';

import '../../../../helpers/test_leaf_scan_cubit.dart';

const _diseasePrediction = LeafPrediction(
  classId: 'late_blight',
  confidence: 0.87,
  alternatives: [
    ClassScore(classId: 'early_blight', confidence: 0.08),
    ClassScore(classId: 'target_spot', confidence: 0.03),
  ],
);

const _diseaseSuccess = LeafScanSuccess(
  imagePath: '/leaf.jpg',
  prediction: _diseasePrediction,
);

void main() {
  setUp(() async {
    await sl.reset();
    await initDependencies();
  });

  Future<TestLeafScanCubit> pumpResultPage(
    WidgetTester tester,
    LeafScanState initialState,
  ) async {
    useTallScreen(tester);
    final cubit = TestLeafScanCubit(initialState);
    addTearDown(cubit.close);
    await tester.pumpWidget(
      buildLeafScanTestApp(cubit, home: const ResultPage()),
    );
    return cubit;
  }

  /// بيبدأ من شاشة الفحص ويفتح النتيجة بنفس طريقة التطبيق.
  Future<TestLeafScanCubit> openResultFromScanPage(WidgetTester tester) async {
    useTallScreen(tester);
    final cubit = TestLeafScanCubit();
    addTearDown(cubit.close);
    await tester.pumpWidget(buildLeafScanTestApp(cubit));
    cubit.setState(_diseaseSuccess);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 500));
    expect(find.byType(ResultPage), findsOneWidget);
    return cubit;
  }

  Future<void> settle(WidgetTester tester) async {
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 500));
  }

  group('عرض النتيجة', () {
    testWidgets('مرض: الاسم العربي والبادج والثقة والبدائل والتنبيه', (
      tester,
    ) async {
      await pumpResultPage(tester, _diseaseSuccess);

      expect(find.text(AppStrings.resultTitle), findsOneWidget);
      expect(find.text('اللفحة المتأخرة'), findsOneWidget);
      expect(find.text(AppStrings.resultDiseaseBadge), findsOneWidget);
      expect(find.text(AppStrings.resultHealthyBadge), findsNothing);
      expect(find.text(AppStrings.confidenceLabel), findsOneWidget);
      expect(find.text('87%'), findsOneWidget);
      expect(find.text(AppStrings.otherMatchesTitle), findsOneWidget);
      expect(find.text('اللفحة المبكرة'), findsOneWidget);
      expect(find.text('8%'), findsOneWidget);
      expect(find.text('تبقع الهدف'), findsOneWidget);
      expect(find.text('3%'), findsOneWidget);
      expect(find.text(AppStrings.resultDisclaimer), findsOneWidget);
      expect(find.text(AppStrings.scanAnother), findsOneWidget);
      expect(find.text(AppStrings.viewAllCategories), findsOneWidget);
    });

    testWidgets('ورقة سليمة: بادج سليمة وبدون قسم البدائل', (tester) async {
      await pumpResultPage(
        tester,
        const LeafScanSuccess(
          imagePath: '/leaf.jpg',
          prediction: LeafPrediction(classId: 'healthy', confidence: 0.5),
        ),
      );

      expect(find.text('سليمة'), findsOneWidget);
      expect(find.text(AppStrings.resultHealthyBadge), findsOneWidget);
      expect(find.text(AppStrings.resultDiseaseBadge), findsNothing);
      expect(find.text('50%'), findsOneWidget);
      expect(find.text(AppStrings.otherMatchesTitle), findsNothing);
    });

    testWidgets('الفئات التلاتة بأسماء مختلفة بتتعرض بالعربي', (tester) async {
      const expectedNames = {
        'spider_mites': 'العنكبوت الأحمر',
        'mosaic_virus': 'فيروس الموزاييك',
        'yellow_leaf_curl_virus': 'فيروس تجعد الأوراق الأصفر',
      };

      for (final entry in expectedNames.entries) {
        await pumpResultPage(
          tester,
          LeafScanSuccess(
            imagePath: '/leaf.jpg',
            prediction: LeafPrediction(classId: entry.key, confidence: 0.9),
          ),
        );

        expect(find.text(entry.value), findsOneWidget);
      }
    });

    testWidgets('من غير نتيجة في الـ state: رسالة بدل شاشة فاضية', (
      tester,
    ) async {
      await pumpResultPage(tester, const LeafScanInitial());

      expect(find.text(AppStrings.errorInvalidResponse), findsOneWidget);
      expect(find.text(AppStrings.scanAnother), findsNothing);
    });

    testWidgets('النتيجة بتفضل ظاهرة لما الـ state ترجع Initial (reset)', (
      tester,
    ) async {
      final cubit = await pumpResultPage(tester, _diseaseSuccess);

      cubit.setState(const LeafScanInitial());
      await tester.pump();

      expect(find.text('اللفحة المتأخرة'), findsOneWidget);
      expect(find.text('87%'), findsOneWidget);
    });
  });

  group('الخروج من الشاشة', () {
    testWidgets('افحص ورقة أخرى: بيرجع لشاشة الفحص وبيعمل reset', (
      tester,
    ) async {
      final cubit = await openResultFromScanPage(tester);

      await tester.tap(find.text(AppStrings.scanAnother));
      await settle(tester);

      expect(find.byType(ResultPage), findsNothing);
      expect(cubit.resetCalls, 1);
      expect(cubit.state, const LeafScanInitial());
    });

    testWidgets('زرار الرجوع: بيعمل reset', (tester) async {
      final cubit = await openResultFromScanPage(tester);

      await tester.tap(find.byTooltip(AppStrings.back));
      await settle(tester);

      expect(find.byType(ResultPage), findsNothing);
      expect(cubit.resetCalls, 1);
    });

    testWidgets('عرض كل التصنيفات: بيفتح تاب التصنيفات وبيعمل reset', (
      tester,
    ) async {
      final cubit = await openResultFromScanPage(tester);

      await tester.tap(find.text(AppStrings.viewAllCategories));
      await settle(tester);

      expect(find.byType(ResultPage), findsNothing);
      expect(cubit.resetCalls, 1);
      expect(
        sl<ShellTabController>().value,
        ShellTabController.categoriesTabIndex,
      );
    });
  });
}
