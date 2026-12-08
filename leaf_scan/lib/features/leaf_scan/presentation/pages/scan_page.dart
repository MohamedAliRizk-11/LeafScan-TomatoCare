// lib/features/leaf_scan/presentation/pages/scan_page.dart
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../../app/localization/app_strings.dart';
import '../../../../app/localization/failure_messages.dart';
import '../../../../app/router/app_routes.dart';
import '../../../../app/theme/app_dimens.dart';
import '../../../../app/theme/app_text_styles.dart';
import '../../../../core/errors/failures.dart';
import '../../../../core/widgets/app_logo.dart';
import '../../../../core/widgets/error_view.dart';
import '../cubit/leaf_scan_cubit.dart';
import '../cubit/leaf_scan_state.dart';
import '../widgets/how_it_works_section.dart';
import '../widgets/image_preview.dart';
import '../widgets/scan_action_card.dart';
import 'camera_page.dart';

/// شاشة الفحص (التاب الأول).
/// الصفحة بتعرض وبتنسّق التنقل بس، والمنطق كله في LeafScanCubit.
class ScanPage extends StatelessWidget {
  const ScanPage({super.key});

  Future<void> _onCameraPressed(BuildContext context) async {
    final cubit = context.read<LeafScanCubit>();
    final canOpenCamera = await cubit.prepareCamera();
    if (!canOpenCamera || !context.mounted) return;

    final result = await Navigator.of(
      context,
    ).pushNamed<CameraPageResult>(AppRoutes.camera);

    switch (result) {
      case CameraCaptured(:final path):
        await cubit.onImageCaptured(path);
      case CameraGalleryRequested():
        await cubit.pickFromGallery();
      case null:
        break; // المستخدم رجع من غير ما يصوّر
    }
  }

  void _onGalleryPressed(BuildContext context) {
    context.read<LeafScanCubit>().pickFromGallery();
  }

  /// أخطاء الحصول على صورة (إذن، ملف غير صالح): رسالة مؤقتة.
  void _showAcquisitionFailure(BuildContext context, LeafScanFailure state) {
    final cubit = context.read<LeafScanCubit>();
    final isPermanentlyDenied =
        state.failure is PermissionPermanentlyDeniedFailure;

    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          content: Text(FailureMessages.of(state.failure)),
          action: isPermanentlyDenied
              ? SnackBarAction(
                  label: AppStrings.openSettings,
                  onPressed: cubit.openSettings,
                )
              : null,
        ),
      );
  }

  @override
  Widget build(BuildContext context) {
    return BlocConsumer<LeafScanCubit, LeafScanState>(
      // side effects بس: فتح شاشة النتيجة، ورسائل أخطاء الاختيار.
      // - النتيجة: بنفتحها لما نجي من أي حالة غير Success لـ Success بس
      //   (عشان متتفتحش مرتين).
      // - فشل التحليل (فيه imagePath) بيتعرض جوه الصفحة في الـ builder.
      listenWhen: (previous, current) =>
          (previous is! LeafScanSuccess && current is LeafScanSuccess) ||
          (current is LeafScanFailure && current.imagePath == null),
      listener: (context, state) {
        switch (state) {
          case LeafScanSuccess():
            Navigator.of(context).pushNamed(AppRoutes.result);
          case final LeafScanFailure failure:
            _showAcquisitionFailure(context, failure);
          case LeafScanInitial() ||
              LeafScanImageSelected() ||
              LeafScanLoading():
            break;
        }
      },
      builder: (context, state) {
        final previewPath = switch (state) {
          LeafScanImageSelected(:final imagePath) => imagePath,
          LeafScanLoading(:final imagePath) => imagePath,
          LeafScanFailure(:final imagePath) => imagePath,
          LeafScanInitial() || LeafScanSuccess() => null,
        };
        final isLoading = state is LeafScanLoading;
        final analysisFailure =
            state is LeafScanFailure && state.imagePath != null ? state : null;

        return SafeArea(
          child: SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(
              AppSpacing.lg,
              AppSpacing.md,
              AppSpacing.lg,
              AppSpacing.lg,
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const AppLogo(),
                const SizedBox(height: AppSpacing.xl),
                const Text(
                  AppStrings.scanHeadline,
                  style: AppTextStyles.headline,
                ),
                const SizedBox(height: AppSpacing.sm),
                const Text(
                  AppStrings.scanSubtitle,
                  style: AppTextStyles.subtitle,
                ),
                const SizedBox(height: AppSpacing.lg),
                ScanActionCard(
                  isLoading: isLoading,
                  onCameraPressed: () => _onCameraPressed(context),
                  onGalleryPressed: () => _onGalleryPressed(context),
                ),
                if (previewPath != null) ...[
                  const SizedBox(height: AppSpacing.lg),
                  ImagePreview(imagePath: previewPath),
                ],
                if (analysisFailure != null) ...[
                  const SizedBox(height: AppSpacing.md),
                  ErrorView(
                    message: FailureMessages.of(analysisFailure.failure),
                    onRetry: context.read<LeafScanCubit>().retry,
                  ),
                ],
                const SizedBox(height: AppSpacing.xl),
                const HowItWorksSection(),
              ],
            ),
          ),
        );
      },
    );
  }
}
