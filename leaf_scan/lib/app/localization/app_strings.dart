// lib/app/localization/app_strings.dart

/// كل النصوص اللي بتظهر للمستخدم (عربي).
/// بنضيف نصوص جديدة هنا كل Phase، مش جوه الـ widgets.
abstract final class AppStrings {
  static const String appName = 'TomatoCare';

  // التابات
  static const String scanTab = 'فحص';
  static const String categoriesTab = 'التصنيفات';

  // شاشة الفحص
  static const String scanHeadline = 'هل ورقة الطماطم سليمة؟';
  static const String scanSubtitle =
      'صوّر الورقة أو اختر صورة من المعرض لتعرف أي تصنيف '
      'من 10 تصنيفات تطابقه.';
  static const String scanCardTitle = 'افحص ورقة';
  static const String scanCardHint =
      'استخدم ورقة واحدة وخلفية سادة وإضاءة جيدة.';
  static const String openCamera = 'افتح الكاميرا';
  static const String chooseFromGallery = 'اختر من المعرض';
  static const String analyzing = 'جارٍ التحليل...';
  static const String retry = 'إعادة المحاولة';

  // طريقة العمل
  static const String howItWorksTitle = 'طريقة العمل';
  static const String stepCaptureTitle = 'التقاط';
  static const String stepCaptureDescription =
      'صوّر ورقة الطماطم أو اختر صورة من المعرض.';
  static const String stepAnalyzeTitle = 'التحليل';
  static const String stepAnalyzeDescription =
      'يقارن النموذج الصورة بالتصنيفات المعروفة.';
  static const String stepResultTitle = 'النتيجة';
  static const String stepResultDescription = 'اعرف التصنيف الأقرب لورقتك.';

  // شاشة التصنيفات
  static const String categoriesTitle = 'التصنيفات';
  static const String categoriesSubtitle =
      'تصنيفات ورق الطماطم العشرة التي يستطيع TomatoCare التعرف عليها.';

  // شاشة الكاميرا
  static const String cameraTitle = 'فحص الورقة';
  static const String cameraHint = 'ضع ورقة واحدة داخل الإطار';
  static const String cameraBack = 'رجوع';
  static const String cameraCapture = 'التقاط صورة';
  static const String cameraGallery = 'المعرض';
  static const String cameraFlash = 'الفلاش';
  static const String cameraNoCamera = 'لا توجد كاميرا متاحة على هذا الجهاز.';
  static const String cameraInitFailed = 'تعذّر تشغيل الكاميرا. حاول مرة أخرى.';

  // شاشة النتيجة
  static const String back = 'رجوع';
  static const String resultTitle = 'النتيجة';
  static const String resultMostLikely = 'أقرب تصنيف';
  static const String resultDiseaseBadge = 'تم اكتشاف مرض';
  static const String resultHealthyBadge = 'ورقة سليمة';
  static const String confidenceLabel = 'درجة النموذج (ليست ضماناً)';
  static const String otherMatchesTitle = 'تصنيفات أخرى محتملة';
  static const String resultDisclaimer =
      'النتائج صادرة عن نموذج مدرّب وقد تكون خاطئة. '
      'للحصول على نصائح العلاج استشر مهندساً زراعياً.';
  static const String scanAnother = 'افحص ورقة أخرى';
  static const String viewAllCategories = 'عرض كل التصنيفات';

  // عام
  static const String openSettings = 'الإعدادات';
  static const String imageLoadFailed = 'تعذّر عرض الصورة.';

  // رسائل الأخطاء (بتتربط بالـ Failures في failure_messages.dart)
  static const String errorNoInternet =
      'تعذّر الوصول للخادم. تأكد من اتصالك بالإنترنت وحاول مرة أخرى.\n'
      'Cannot reach the server. Check your internet connection and retry.';
  static const String errorTimeout =
      'استغرق الاتصال وقتاً طويلاً. حاول مرة أخرى.\n'
      'The request timed out. Please retry.';
  static const String errorServer =
      'الخادم غير متاح حالياً. حاول لاحقاً.\n'
      'The server is unavailable. Please try again later.';
  static const String errorInvalidResponse =
      'وصل رد غير مفهوم من الخادم.\n'
      'The server returned an invalid response.';
  static const String errorInvalidImage =
      'تعذّر قراءة الصورة. جرّب صورة أخرى.\n'
      'The image could not be read. Try another image.';
  static const String errorUnsupportedImage =
      'نوع الصورة غير مدعوم. استخدم صورة JPG أو PNG.\n'
      'Unsupported image type. Use a JPG or PNG.';
  static const String errorLowQualityImage =
      'الصورة مظلمة أو فارغة أو غير واضحة. التقط صورة أوضح بإضاءة جيدة.\n'
      'Image is blank, too dark, or blurry. Retake it in good light.';
  static const String errorUploadTooLarge =
      'حجم الصورة أكبر من الحد المسموح. اختر صورة أصغر.\n'
      'Image exceeds the upload limit. Choose a smaller image.';
  static const String errorUncertainPrediction =
      'لم يستطع النموذج التمييز بثبات. جرّب صورة واضحة لورقة طماطم واحدة.\n'
      'The result is uncertain. Try a clear image of one tomato leaf.';
  static const String errorCameraPermissionDenied =
      'نحتاج إذن الكاميرا لالتقاط صورة الورقة.';
  static const String errorCameraPermissionPermanentlyDenied =
      'إذن الكاميرا مرفوض. فعّله من إعدادات الجهاز.';
  static const String errorModelProcessing =
      'تعذّر تحليل الصورة. جرّب صورة أخرى.\n'
      'The image could not be analyzed. Try another image.';
  static const String errorUnknown =
      'حدث خطأ غير متوقع. حاول مرة أخرى.\n'
      'An unexpected error occurred. Please retry.';
}
