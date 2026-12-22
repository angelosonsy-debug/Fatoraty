# flutter_local_notifications
#
# السبب الحقيقي وراء انهيار "إرسال إشعار تجريبي" (ولازم كمان يكون سبب
# فشل جدولة تذكيرات الفواتير فعليًا): الباكدج بيحفظ قائمة الإشعارات
# المجدولة بصيغة JSON (عبر Gson) في SharedPreferences، عشان يقدر يرجّع
# يجدولها تاني بعد إعادة تشغيل الجهاز — ده بالظبط اللي بيحصل جوه
# loadScheduledNotifications()/saveScheduledNotification() (ظاهرين حرفيًا
# في الـ stack trace اللي بعتهولي). عشان Gson يعرف نوع الـ List اللي
# بيحفظه/يرجّعه، بيستخدم حيلة قياسية اسمها TypeToken (كلاس فرعي anonymous
# بيعتمد بالكامل على معلومة "Signature" (الـ generics) الموجودة في ملف
# الكلاس وقت الـ compile).
#
# -keep class com.dexterous.** { *; } (اللي كان موجود من الأول) كافي
# بس عشان الكلاس نفسه يفضل موجود بالاسم، لكنه مش كافي عشان يحافظ على
# الـ "Signature" الخاص بيه ولا على كلاسات Gson الداخلية نفسها — ومن
# غيرهم، R8 (مفعّل هنا عن طريق minifyEnabled true) بيمسح معلومة الـ
# generics دي، فإنشاء الـ TypeToken بيرمي استثناء فورًا (ده بالظبط
# "wd0.<init>" اللي ظهر في الصورة)، فأي محاولة جدولة أو حتى مجرد تحميل
# القائمة المحفوظة بتطلع crash بدل ما تكمل عادي. ده مش تخمين — ده متطلب
# موثّق رسميًا لمكتبة Gson نفسها مع أي أداة تصغير كود (R8/ProGuard).
-keep class com.dexterous.** { *; }
-keepattributes Signature
-keepattributes *Annotation*
-keepattributes EnclosingMethod
-keepattributes InnerClasses
-keep class com.google.gson.** { *; }
-keep class * extends com.google.gson.reflect.TypeToken
-keep class * implements com.google.gson.TypeAdapterFactory
-keep class * implements com.google.gson.JsonSerializer
-keep class * implements com.google.gson.JsonDeserializer
-dontwarn com.google.gson.**

-keep class com.google.android.gms.ads.** { *; }
