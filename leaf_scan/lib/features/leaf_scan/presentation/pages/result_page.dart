// lib/features/leaf_scan/presentation/pages/result_page.dart
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../../app/localization/app_strings.dart';
import '../../../../app/shell/shell_tab_controller.dart';
import '../../../../app/theme/app_colors.dart';
import '../../../../app/theme/app_dimens.dart';
import '../../../../app/theme/app_text_styles.dart';
import '../../../../core/constants/leaf_classes.dart';
import '../../../../core/di/injection_container.dart';
import '../../../../core/widgets/circle_icon_button.dart';
import '../cubit/leaf_scan_cubit.dart';
import '../cubit/leaf_scan_state.dart';
import '../widgets/image_preview.dart';
import '../widgets/prediction_result_card.dart';

/// شاشة النتيجة. بتقرا LeafScanSuccess من الـ Cubit (مفيش arguments).
///
/// buildWhen بيخلّي الشاشة متتبنيش تاني لما الـ state ترجع Initial بعد
/// الـ reset، فالنتيجة بتفضل ظاهرة لحد ما الأنيميشن يخلص.
class ResultPage extends StatelessWidget {
  const ResultPage({super.key});

  void _onScanAnother(BuildContext context) {
    Navigator.of(context).pop();
  }

  void _onViewCategories(BuildContext context) {
    sl<ShellTabController>().showCategories();
    Navigator.of(context).pop();
  }

  @override
  Widget build(BuildContext context) {
    return PopScope(
      // أي طريقة للخروج (زرار الرجوع، افحص ورقة أخرى، gesture) بترجّع الـ
      // Cubit للحالة الأولى فمتفضلش نتيجة قديمة.
      onPopInvokedWithResult: (didPop, result) {
        if (didPop) context.read<LeafScanCubit>().reset();
      },
      child: Scaffold(
        body: SafeArea(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(
              AppSpacing.lg,
              AppSpacing.md,
              AppSpacing.lg,
              AppSpacing.lg,
            ),
            child: Column(
              children: [
                _ResultHeader(onBack: () => Navigator.of(context).maybePop()),
                const SizedBox(height: AppSpacing.md),
                Expanded(
                  child: BlocBuilder<LeafScanCubit, LeafScanState>(
                    buildWhen: (previous, current) =>
                        current is LeafScanSuccess,
                    builder: (context, state) {
                      if (state is! LeafScanSuccess) {
                        return const _ResultUnavailable();
                      }
                      return _ResultContent(
                        result: state,
                        onScanAnother: () => _onScanAnother(context),
                        onViewCategories: () => _onViewCategories(context),
                      );
                    },
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _ResultContent extends StatelessWidget {
  const _ResultContent({
    required this.result,
    required this.onScanAnother,
    required this.onViewCategories,
  });

  final LeafScanSuccess result;
  final VoidCallback onScanAnother;
  final VoidCallback onViewCategories;

  @override
  Widget build(BuildContext context) {
    final leafClass = LeafClasses.byId(result.prediction.classId);
    if (leafClass == null) return const _ResultUnavailable();

    return Column(
      children: [
        Expanded(
          child: SingleChildScrollView(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                ImagePreview(imagePath: result.imagePath, height: 176),
                const SizedBox(height: AppSpacing.md),
                PredictionResultCard(
                  prediction: result.prediction,
                  leafClass: leafClass,
                ),
                const SizedBox(height: AppSpacing.md),
                Text(
                  AppStrings.resultDisclaimer,
                  style: AppTextStyles.label.copyWith(
                    fontWeight: FontWeight.w400,
                    height: 1.6,
                  ),
                ),
              ],
            ),
          ),
        ),
        const SizedBox(height: AppSpacing.md),
        FilledButton.icon(
          onPressed: onScanAnother,
          icon: const Icon(Icons.photo_camera_outlined, size: 22),
          label: const Text(AppStrings.scanAnother),
        ),
        const SizedBox(height: AppSpacing.sm + 2),
        OutlinedButton(
          onPressed: onViewCategories,
          child: const Text(AppStrings.viewAllCategories),
        ),
      ],
    );
  }
}

class _ResultHeader extends StatelessWidget {
  const _ResultHeader({required this.onBack});

  final VoidCallback onBack;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        CircleIconButton(
          icon: Icons.arrow_back_ios_new_rounded,
          tooltip: AppStrings.back,
          backgroundColor: AppColors.white,
          borderColor: AppColors.border,
          onPressed: onBack,
        ),
        const SizedBox(width: AppSpacing.md - 4),
        const Text(AppStrings.resultTitle, style: AppTextStyles.title),
      ],
    );
  }
}

/// احتياطي: لو مفيش نتيجة صالحة في الـ state (مش المفروض يحصل لأن الشاشة
/// بتتفتح بعد Success).
class _ResultUnavailable extends StatelessWidget {
  const _ResultUnavailable();

  @override
  Widget build(BuildContext context) {
    return const Center(
      child: Text(
        AppStrings.errorInvalidResponse,
        textAlign: TextAlign.center,
        style: AppTextStyles.subtitle,
      ),
    );
  }
}
