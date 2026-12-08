// lib/core/constants/leaf_classes.dart

/// معلومات عرض كلاس واحد (الاسم العربي والصورة وهل هو سليم).
///
/// - [id]: معرّف الفئة جوه التطبيق (الواجهة، واسم ملف الصورة).
/// - [apiId]: الاسم اللي بيرجعه المودل/الـ API. لو مش متحدد بيساوي [id].
class LeafClassInfo {
  const LeafClassInfo({
    required this.id,
    required this.arabicName,
    String? apiId,
    this.isHealthy = false,
  }) : apiId = apiId ?? id;

  final String id;
  final String apiId;
  final String arabicName;
  final bool isHealthy;

  /// مسار الصورة: اسم الملف = id (مش apiId)
  String get imageAsset =>
      '${LeafClasses.imageFolder}/$id.${LeafClasses.imageExtension}';
}

/// registry الـ 10 كلاس بنفس ترتيب التصميم.
///
/// الـ apiId لازم يطابق حرفياً الـ label اللي بيرجعه المودل. التلاتة اللي
/// مختلفين عن الـ id الداخلي متحددين صراحةً تحت.
abstract final class LeafClasses {
  static const String imageFolder = 'assets/images/categories';
  static const String imageExtension = 'jpg'; // غيّره لو صورك png

  static const List<LeafClassInfo> all = [
    LeafClassInfo(id: 'bacterial_spot', arabicName: 'التبقع البكتيري'),
    LeafClassInfo(id: 'early_blight', arabicName: 'اللفحة المبكرة'),
    LeafClassInfo(id: 'late_blight', arabicName: 'اللفحة المتأخرة'),
    LeafClassInfo(id: 'leaf_mold', arabicName: 'عفن الأوراق'),
    LeafClassInfo(id: 'septoria_leaf_spot', arabicName: 'تبقع السبتوريا'),
    LeafClassInfo(
      id: 'spider_mites',
      apiId: 'spider_mites_two_spotted_spider_mite',
      arabicName: 'العنكبوت الأحمر',
    ),
    LeafClassInfo(id: 'target_spot', arabicName: 'تبقع الهدف'),
    LeafClassInfo(
      id: 'yellow_leaf_curl_virus',
      apiId: 'tomato_yellow_leaf_curl_virus',
      arabicName: 'فيروس تجعد الأوراق الأصفر',
    ),
    LeafClassInfo(
      id: 'mosaic_virus',
      apiId: 'tomato_mosaic_virus',
      arabicName: 'فيروس الموزاييك',
    ),
    LeafClassInfo(id: 'healthy', arabicName: 'سليمة', isHealthy: true),
  ];

  /// بحث بالـ id الداخلي (للواجهة والصور). بيرجع null لو مش معروف.
  static LeafClassInfo? byId(String id) {
    for (final leafClass in all) {
      if (leafClass.id == id) return leafClass;
    }
    return null;
  }

  /// بحث بالاسم اللي رجّعه الـ API. بيرجع null لو مش معروف (مش بنخمّن اسم).
  static LeafClassInfo? byApiId(String apiId) {
    for (final leafClass in all) {
      if (leafClass.apiId == apiId) return leafClass;
    }
    return null;
  }
}
