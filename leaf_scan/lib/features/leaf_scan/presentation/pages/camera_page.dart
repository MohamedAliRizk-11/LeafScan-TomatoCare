// lib/features/leaf_scan/presentation/pages/camera_page.dart
import 'package:camera/camera.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../../../app/localization/app_strings.dart';
import '../../../../app/theme/app_colors.dart';
import '../../../../app/theme/app_dimens.dart';
import '../../../../app/theme/app_text_styles.dart';
import '../../../../core/widgets/circle_icon_button.dart';
import '../widgets/camera_frame_overlay.dart';

/// اللي شاشة الكاميرا بترجّعه لشاشة الفحص.
/// null (لو رجع بالـ back) معناها إن المستخدم لغى.
sealed class CameraPageResult {
  const CameraPageResult();
}

final class CameraCaptured extends CameraPageResult {
  const CameraCaptured(this.path);

  final String path;
}

final class CameraGalleryRequested extends CameraPageResult {
  const CameraGalleryRequested();
}

enum _CameraStatus { initializing, ready, noCamera, permissionDenied, error }

/// شاشة الكاميرا. الـ CameraController جواها لأنه مرتبط بدورة حياتها
/// (فتح/قفل الكاميرا مع الشاشة)، ومفيش منطق أعمال هنا.
class CameraPage extends StatefulWidget {
  const CameraPage({super.key});

  @override
  State<CameraPage> createState() => _CameraPageState();
}

class _CameraPageState extends State<CameraPage> with WidgetsBindingObserver {
  CameraController? _controller;
  _CameraStatus _status = _CameraStatus.initializing;
  bool _isInitializing = false;
  bool _isCapturing = false;
  bool _isTorchOn = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _initializeCamera();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _controller?.dispose();
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    // لما التطبيق يروح background لازم نقفل الكاميرا ونفتحها لما يرجع
    if (state == AppLifecycleState.inactive) {
      _releaseController();
    } else if (state == AppLifecycleState.resumed && _controller == null) {
      _initializeCamera();
    }
  }

  void _setStatus(_CameraStatus status) {
    if (mounted) setState(() => _status = status);
  }

  Future<void> _initializeCamera() async {
    if (_isInitializing) return;
    _isInitializing = true;
    try {
      final cameras = await availableCameras();
      if (cameras.isEmpty) {
        _setStatus(_CameraStatus.noCamera);
        return;
      }
      final description = cameras.firstWhere(
        (camera) => camera.lensDirection == CameraLensDirection.back,
        orElse: () => cameras.first,
      );
      final controller = CameraController(
        description,
        ResolutionPreset.high,
        enableAudio: false,
        imageFormatGroup: ImageFormatGroup.jpeg,
      );
      await controller.initialize();
      if (!mounted) {
        await controller.dispose();
        return;
      }
      _controller = controller;
      _isTorchOn = false;
      _setStatus(_CameraStatus.ready);
    } on CameraException catch (error) {
      debugPrint('Camera init failed: ${error.code}');
      _setStatus(
        _isPermissionError(error.code)
            ? _CameraStatus.permissionDenied
            : _CameraStatus.error,
      );
    } catch (error) {
      debugPrint('Camera init failed: $error');
      _setStatus(_CameraStatus.error);
    } finally {
      _isInitializing = false;
    }
  }

  bool _isPermissionError(String code) => const {
    'CameraAccessDenied',
    'CameraAccessDeniedWithoutPrompt',
    'CameraAccessRestricted',
  }.contains(code);

  Future<void> _releaseController() async {
    final controller = _controller;
    if (controller == null) return;
    _controller = null;
    _isTorchOn = false;
    _setStatus(_CameraStatus.initializing);
    await controller.dispose();
  }

  Future<void> _toggleFlash() async {
    final controller = _controller;
    if (controller == null) return;
    final next = !_isTorchOn;
    try {
      await controller.setFlashMode(next ? FlashMode.torch : FlashMode.off);
      if (mounted) setState(() => _isTorchOn = next);
    } on CameraException catch (error) {
      // بعض الأجهزة مفيهاش فلاش: بنتجاهل بدون ما نكسر الشاشة
      debugPrint('Flash toggle failed: ${error.code}');
    }
  }

  Future<void> _capture() async {
    final controller = _controller;
    if (controller == null || !controller.value.isInitialized || _isCapturing) {
      return;
    }
    setState(() => _isCapturing = true);
    try {
      final photo = await controller.takePicture();
      if (!mounted) return;
      Navigator.of(context).pop<CameraPageResult>(CameraCaptured(photo.path));
    } on CameraException catch (error) {
      debugPrint('Capture failed: ${error.code}');
      if (!mounted) return;
      setState(() => _isCapturing = false);
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(const SnackBar(content: Text(AppStrings.errorUnknown)));
    }
  }

  void _openGallery() {
    Navigator.of(context).pop<CameraPageResult>(const CameraGalleryRequested());
  }

  @override
  Widget build(BuildContext context) {
    final isReady = _status == _CameraStatus.ready;

    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: SystemUiOverlayStyle.light,
      child: Scaffold(
        backgroundColor: AppColors.cameraBackground,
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
                const _CameraHeader(),
                const SizedBox(height: AppSpacing.lg),
                Expanded(child: _buildPreviewCard(isReady)),
                const SizedBox(height: AppSpacing.md),
                Text(
                  AppStrings.cameraHint,
                  textAlign: TextAlign.center,
                  style: AppTextStyles.body.copyWith(color: AppColors.mint),
                ),
                const SizedBox(height: AppSpacing.lg),
                _buildControls(isReady),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildPreviewCard(bool isReady) {
    return ClipRRect(
      borderRadius: BorderRadius.circular(AppRadius.lg),
      child: ColoredBox(
        color: AppColors.cameraSurface,
        child: SizedBox.expand(
          child: Stack(
            fit: StackFit.expand,
            children: [
              _buildPreviewContent(),
              if (isReady) const CameraFrameOverlay(),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildPreviewContent() => switch (_status) {
    _CameraStatus.initializing => const Center(
      child: CircularProgressIndicator(color: AppColors.cameraFrame),
    ),
    _CameraStatus.ready => _buildPreview(),
    _CameraStatus.noCamera => const _CameraMessage(AppStrings.cameraNoCamera),
    _CameraStatus.permissionDenied => const _CameraMessage(
      AppStrings.errorCameraPermissionDenied,
    ),
    _CameraStatus.error => const _CameraMessage(AppStrings.cameraInitFailed),
  };

  Widget _buildPreview() {
    final controller = _controller;
    final size = controller?.value.previewSize;
    if (controller == null || size == null) return const SizedBox.shrink();

    // previewSize بيجي landscape، فبنبدّل العرض والارتفاع عشان portrait،
    // و cover بيملّي الكارت من غير ما الصورة تتمطط.
    return FittedBox(
      fit: BoxFit.cover,
      clipBehavior: Clip.hardEdge,
      child: SizedBox(
        width: size.height,
        height: size.width,
        child: CameraPreview(controller),
      ),
    );
  }

  Widget _buildControls(bool isReady) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: AppSpacing.sm),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          CircleIconButton(
            icon: Icons.image_outlined,
            tooltip: AppStrings.cameraGallery,
            size: 52,
            backgroundColor: AppColors.cameraSurface,
            iconColor: AppColors.white,
            onPressed: _isCapturing ? null : _openGallery,
          ),
          _ShutterButton(
            onPressed: isReady ? _capture : null,
            isBusy: _isCapturing,
          ),
          CircleIconButton(
            icon: _isTorchOn ? Icons.flash_on_rounded : Icons.flash_off_rounded,
            tooltip: AppStrings.cameraFlash,
            size: 52,
            backgroundColor: AppColors.cameraSurface,
            iconColor: _isTorchOn ? AppColors.cameraFrame : AppColors.white,
            onPressed: isReady && !_isCapturing ? _toggleFlash : null,
          ),
        ],
      ),
    );
  }
}

class _CameraHeader extends StatelessWidget {
  const _CameraHeader();

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        CircleIconButton(
          icon: Icons.arrow_back_ios_new_rounded,
          tooltip: AppStrings.cameraBack,
          backgroundColor: AppColors.cameraSurface,
          iconColor: AppColors.white,
          onPressed: () => Navigator.of(context).maybePop(),
        ),
        const SizedBox(width: AppSpacing.md - 4),
        Text(
          AppStrings.cameraTitle,
          style: AppTextStyles.title.copyWith(color: AppColors.white),
        ),
      ],
    );
  }
}

class _ShutterButton extends StatelessWidget {
  const _ShutterButton({required this.onPressed, required this.isBusy});

  final VoidCallback? onPressed;
  final bool isBusy;

  @override
  Widget build(BuildContext context) {
    final isDisabled = isBusy || onPressed == null;

    return Semantics(
      button: true,
      enabled: !isDisabled,
      label: AppStrings.cameraCapture,
      child: GestureDetector(
        onTap: isDisabled ? null : onPressed,
        child: Container(
          width: 72,
          height: 72,
          padding: const EdgeInsets.all(5),
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            border: Border.all(color: AppColors.white, width: 4),
          ),
          child: AnimatedContainer(
            duration: const Duration(milliseconds: 150),
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: isDisabled ? AppColors.muted : AppColors.white,
            ),
          ),
        ),
      ),
    );
  }
}

class _CameraMessage extends StatelessWidget {
  const _CameraMessage(this.message);

  final String message;

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(AppSpacing.lg),
        child: Text(
          message,
          textAlign: TextAlign.center,
          style: AppTextStyles.body.copyWith(color: AppColors.mint),
        ),
      ),
    );
  }
}
