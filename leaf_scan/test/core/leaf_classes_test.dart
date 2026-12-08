// test/core/leaf_classes_test.dart
import 'package:flutter_test/flutter_test.dart';
import 'package:leaf_scan/core/constants/leaf_classes.dart';

/// الـ labels الحقيقية للموديل (حسب زميلك).
const _modelLabels = {
  'bacterial_spot',
  'early_blight',
  'healthy',
  'late_blight',
  'leaf_mold',
  'septoria_leaf_spot',
  'spider_mites_two_spotted_spider_mite',
  'target_spot',
  'tomato_mosaic_virus',
  'tomato_yellow_leaf_curl_virus',
};

/// الـ ids الداخلية وأسماء الصور المتوقعة (من غير الامتداد). لو حد غيّر id
/// هنا هيتكسر الاختبار لأن الصور مبنية على الـ id.
const _expectedImageNames = [
  'bacterial_spot',
  'early_blight',
  'late_blight',
  'leaf_mold',
  'septoria_leaf_spot',
  'spider_mites',
  'target_spot',
  'yellow_leaf_curl_virus',
  'mosaic_virus',
  'healthy',
];

void main() {
  test('الـ registry فيه 10 كلاس بالظبط وواحد منهم سليم', () {
    expect(LeafClasses.all.length, 10);
    expect(LeafClasses.all.where((c) => c.isHealthy).length, 1);
  });

  test('كل الـ ids فريدة', () {
    final ids = LeafClasses.all.map((c) => c.id).toSet();
    expect(ids.length, LeafClasses.all.length);
  });

  test('كل الـ apiIds فريدة', () {
    final apiIds = LeafClasses.all.map((c) => c.apiId).toSet();
    expect(apiIds.length, LeafClasses.all.length);
  });

  test('الـ apiIds مطابقة تماماً لـ labels المودل', () {
    expect(LeafClasses.all.map((c) => c.apiId).toSet(), _modelLabels);
  });

  test('التلاتة المختلفين: الـ id داخلي والـ apiId من الـ API', () {
    final spider = LeafClasses.byApiId('spider_mites_two_spotted_spider_mite');
    final mosaic = LeafClasses.byApiId('tomato_mosaic_virus');
    final curl = LeafClasses.byApiId('tomato_yellow_leaf_curl_virus');

    expect(spider?.id, 'spider_mites');
    expect(mosaic?.id, 'mosaic_virus');
    expect(curl?.id, 'yellow_leaf_curl_virus');
  });

  test('باقي السبعة apiId بتاعهم هو نفس الـ id', () {
    const same = {
      'bacterial_spot',
      'early_blight',
      'late_blight',
      'leaf_mold',
      'septoria_leaf_spot',
      'target_spot',
      'healthy',
    };
    for (final leafClass in LeafClasses.all.where((c) => same.contains(c.id))) {
      expect(leafClass.apiId, leafClass.id);
    }
  });

  test('byId و byApiId بيرجعوا null لأي اسم مش معروف', () {
    expect(LeafClasses.byId('unknown_class'), isNull);
    expect(LeafClasses.byApiId('unknown_class'), isNull);
    // الـ id الداخلي مش اسم API: لازم ميتعاملش كأنه كده
    expect(LeafClasses.byApiId('spider_mites'), isNull);
    // والعكس: اسم الـ API مش id داخلي
    expect(LeafClasses.byId('tomato_mosaic_virus'), isNull);
  });

  test('كل كلاس بيتلاقى بالـ apiId بتاعه ويرجع نفس الكلاس', () {
    for (final leafClass in LeafClasses.all) {
      expect(LeafClasses.byApiId(leafClass.apiId), same(leafClass));
      expect(LeafClasses.byId(leafClass.id), same(leafClass));
    }
  });

  test('مسارات الصور لسه مبنية على الـ id (متغيّرتش)', () {
    expect(LeafClasses.all.map((c) => c.id).toList(), _expectedImageNames);

    for (final name in _expectedImageNames) {
      expect(
        LeafClasses.byId(name)!.imageAsset,
        'assets/images/categories/$name.${LeafClasses.imageExtension}',
      );
    }
  });
}
