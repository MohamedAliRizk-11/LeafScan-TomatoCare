import 'package:flutter/material.dart';

import '../../core/di/injection_container.dart';
import '../../features/categories/presentation/pages/categories_page.dart';
import '../../features/leaf_scan/presentation/pages/scan_page.dart';
import '../localization/app_strings.dart';
import '../theme/app_colors.dart';
import 'shell_tab_controller.dart';

/// الغلاف اللي فيه الـ Bottom Navigation والتابين.
/// مش شاشة جديدة: هو بس بيعرض ScanPage أو CategoriesPage.
class MainShell extends StatelessWidget {
  const MainShell({super.key});

  @override
  Widget build(BuildContext context) {
    final tabController = sl<ShellTabController>();

    return ValueListenableBuilder<int>(
      valueListenable: tabController,
      builder: (context, currentIndex, _) {
        return Scaffold(
          // IndexedStack بيحافظ على حالة كل تاب لما نبدّل بينهم
          body: IndexedStack(
            index: currentIndex,
            children: const [ScanPage(), CategoriesPage()],
          ),
          bottomNavigationBar: DecoratedBox(
            decoration: const BoxDecoration(
              border: Border(top: BorderSide(color: AppColors.border)),
            ),
            child: NavigationBar(
              selectedIndex: currentIndex,
              onDestinationSelected: tabController.selectTab,
              destinations: const [
                NavigationDestination(
                  icon: Icon(Icons.photo_camera_outlined),
                  selectedIcon: Icon(Icons.photo_camera_outlined),
                  label: AppStrings.scanTab,
                ),
                NavigationDestination(
                  icon: Icon(Icons.grid_view_rounded),
                  selectedIcon: Icon(Icons.grid_view_rounded),
                  label: AppStrings.categoriesTab,
                ),
              ],
            ),
          ),
        );
      },
    );
  }
}
