// lib/features/leaf_scan/presentation/widgets/alternatives_list.dart
import 'package:flutter/material.dart';

import '../../../../app/localization/app_strings.dart';
import '../../../../app/theme/app_dimens.dart';
import '../../../../app/theme/app_text_styles.dart';
import '../../../../core/constants/leaf_classes.dart';
import '../../../../core/utils/format_percent.dart';
import '../../domain/entities/class_score.dart';

/// "تصنيفات أخرى محتملة": اسم عربي + نسبة لكل بديل.
/// الاسم بييجي من الـ registry، ولو id مش موجود فيه (مش المفروض يحصل)
/// بنتخطاه بدل ما نعرض اسم إنجليزي.
class AlternativesList extends StatelessWidget {
  const AlternativesList({super.key, required this.alternatives});

  final List<ClassScore> alternatives;

  @override
  Widget build(BuildContext context) {
    final rows = <MapEntry<String, double>>[];
    for (final score in alternatives) {
      final info = LeafClasses.byId(score.classId);
      if (info != null) rows.add(MapEntry(info.arabicName, score.confidence));
    }
    if (rows.isEmpty) return const SizedBox.shrink();

    final rowStyle = AppTextStyles.body.copyWith(fontSize: 16);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Text(AppStrings.otherMatchesTitle, style: AppTextStyles.label),
        const SizedBox(height: AppSpacing.sm),
        for (final row in rows)
          Padding(
            padding: const EdgeInsets.only(bottom: AppSpacing.xs),
            child: Row(
              children: [
                Expanded(child: Text(row.key, style: rowStyle)),
                Text(
                  formatPercent(row.value),
                  style: rowStyle.copyWith(color: AppTextStyles.subtitle.color),
                ),
              ],
            ),
          ),
      ],
    );
  }
}
