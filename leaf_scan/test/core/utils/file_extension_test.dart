// test/core/utils/file_extension_test.dart
import 'package:flutter_test/flutter_test.dart';
import 'package:leaf_scan/core/utils/file_extension.dart';

void main() {
  test('بيطلّع الامتداد بحروف صغيرة', () {
    expect(fileExtensionOf('/a/b/leaf.JPG'), 'jpg');
    expect(fileExtensionOf(r'C:\photos\leaf.png'), 'png');
  });

  test('ملف من غير امتداد يرجّع نص فاضي', () {
    expect(fileExtensionOf('/a/b/leaf'), '');
  });

  test('نقطة في اسم الفولدر مش بتتحسب امتداد', () {
    expect(fileExtensionOf('/user.name/photos/leaf'), '');
    expect(fileExtensionOf('/user.name/photos/leaf.jpeg'), 'jpeg');
  });
}
