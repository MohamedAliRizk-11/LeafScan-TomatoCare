// lib/core/utils/format_percent.dart

/// بيحوّل نسبة (0 إلى 1) لنص: 0.87 -> "87%" و 0.082 -> "8.2%".
/// بنعرض رقم عشري واحد بس لو مش صحيح.
String formatPercent(double fraction) {
  final percent = (fraction * 100).clamp(0.0, 100.0).toDouble();
  final rounded = (percent * 10).round() / 10;
  final text = rounded == rounded.roundToDouble()
      ? rounded.toStringAsFixed(0)
      : rounded.toStringAsFixed(1);
  return '$text%';
}
