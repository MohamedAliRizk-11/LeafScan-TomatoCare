// lib/core/utils/file_extension.dart

/// الامتداد (بحروف صغيرة وبدون نقطة) من اسم الملف بس.
/// بنأخده من اسم الملف مش من المسار كله لأن الفولدرات ممكن فيها نقط.
String fileExtensionOf(String path) {
  final name = path.split(RegExp(r'[\\/]')).last;
  final dot = name.lastIndexOf('.');
  return dot == -1 ? '' : name.substring(dot + 1).toLowerCase();
}
