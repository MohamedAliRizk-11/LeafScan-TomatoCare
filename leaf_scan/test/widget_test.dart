// test/widget_test.dart
import 'package:flutter_test/flutter_test.dart';
import 'package:leaf_scan/app/app.dart';
import 'package:leaf_scan/app/localization/app_strings.dart';
import 'package:leaf_scan/core/di/injection_container.dart';

void main() {
  setUp(() async {
    // get_it بيرفض التسجيل مرتين، فبنصفّره قبل كل اختبار
    await sl.reset();
    await initDependencies();
  });

  testWidgets('التطبيق يفتح على تاب الفحص ويبدّل للتصنيفات', (tester) async {
    await tester.pumpWidget(const LeafScanApp());

    expect(find.text(AppStrings.scanHeadline), findsOneWidget);
    expect(find.text(AppStrings.openCamera), findsOneWidget);

    await tester.tap(find.text(AppStrings.categoriesTab));
    await tester.pumpAndSettle();

    expect(find.text(AppStrings.categoriesSubtitle), findsOneWidget);
    expect(find.text('اللفحة المتأخرة'), findsOneWidget);
  });
}
