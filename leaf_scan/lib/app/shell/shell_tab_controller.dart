import 'package:flutter/foundation.dart';

/// بيحتفظ بالتاب الحالي (0 = فحص، 1 = التصنيفات).
/// ليه ملف منفصل؟ عشان أي شاشة (زي Result) تقدر تبدّل التاب
/// من غير ما تعرف حاجة عن شكل الـ Shell.
class ShellTabController extends ValueNotifier<int> {
  ShellTabController() : super(scanTabIndex);

  static const int scanTabIndex = 0;
  static const int categoriesTabIndex = 1;

  void selectTab(int index) => value = index;
  void showScan() => value = scanTabIndex;
  void showCategories() => value = categoriesTabIndex;
}
