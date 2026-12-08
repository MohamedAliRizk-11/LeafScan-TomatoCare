// lib/app/router/app_routes.dart

/// أسماء الـ routes في ملف لوحده عشان الصفحات تستخدمها من غير ما تعمل import
/// للـ router (وده كان هيعمل dependency cycle).
abstract final class AppRoutes {
  static const String shell = '/';
  static const String camera = '/camera';
  static const String result = '/result';
}
