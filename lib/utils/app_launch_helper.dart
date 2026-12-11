import 'package:android_intent_plus/android_intent.dart';
import 'package:android_intent_plus/flag.dart';
import 'package:url_launcher/url_launcher.dart';

/// فتح تطبيق مثبت فعلياً على الجهاز باسم الباكدج بتاعه (Android)، أو —
/// لو مش مثبت (أو حصل أي استثناء غير متوقع أثناء محاولة فتحه) — تحويل
/// المستخدم لصفحة التطبيق على Google Play بدل ما الزرار ميعملش حاجة.
///
/// ملاحظة مهمة: الزرار في الواجهة بيفضل نصه "فتح" دايماً (مش "تحميل")
/// زي ما طُلب — الفرق بين "مثبت" و"مش مثبت" بيتحدد هنا جوه المنطق نفسه،
/// مش من اسم الزرار.
class AppLaunchHelper {
  AppLaunchHelper._();

  static Future<void> openAppOrGooglePlay(String androidPackage) async {
    try {
      // بنستخدم السلاسل الكاملة الرسمية لأندرويد (مش الاختصارات اللي
      // بعض نسخ android_intent_plus بتفهمها زي 'action_main')، عشان
      // تفضل صحيحة مهما كانت نسخة الباكدج المستخدمة.
      final intent = AndroidIntent(
        action: 'android.intent.action.MAIN',
        package: androidPackage,
        category: 'android.intent.category.LAUNCHER',
        flags: [Flag.FLAG_ACTIVITY_NEW_TASK],
      );
      // canResolveActivity() هي الطريقة الموثّقة رسمياً من الباكدج نفسه
      // للتأكد إن في نشاط (activity) قادر يستقبل الـ intent ده فعلاً —
      // أدق من مجرد محاولة الفتح والاعتماد على استثناء ممكن يتصرف بشكل
      // مختلف حسب جهاز المستخدم.
      final canOpen = await intent.canResolveActivity();
      if (canOpen == true) {
        await intent.launch();
        return;
      }
    } catch (_) {
      // غالبًا التطبيق مش مثبت على الجهاز — أو أي سبب تاني منعه من
      // الفتح المباشر. في الحالتين، الخطة البديلة الوحيدة الآمنة هي
      // صفحته على جوجل بلاي (يفتح التطبيق نفسه لو مثبت، أو صفحة
      // التحميل لو مش مثبت).
    }
    final storeUri =
        Uri.parse('https://play.google.com/store/apps/details?id=$androidPackage');
    try {
      await launchUrl(storeUri, mode: LaunchMode.externalApplication);
    } catch (_) {
      // فشل فتح جوجل بلاي نفسه (مثلاً مفيش متصفح ولا متجر على الجهاز) —
      // مفيش حاجة تانية نقدر نعملها من غير بيانات تجريبية أو افتراضات.
    }
  }
}
