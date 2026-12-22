import 'package:flutter/material.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:permission_handler/permission_handler.dart' as ph;
import 'package:timezone/timezone.dart' as tz;
import 'package:timezone/data/latest_all.dart' as tz_data;

import '../models/bill.dart';
import 'storage_service.dart';
import '../utils/reminder_calculator.dart';

/// مفتاح التنقل العام — يُستخدم لعمل Deep Link من الإشعار لشاشة تفاصيل
/// الفاتورة مباشرة بدل الشاشة الرئيسية.
final GlobalKey<NavigatorState> navigatorKey = GlobalKey<NavigatorState>();

const _snoozeActionId = 'snooze_1day';

/// Entry point منفصل لمعالجة أكشن "تأجيل" من الإشعار لما التطبيق يكون
/// مقفول بالكامل (مش مجرد في الخلفية) — flutter_local_notifications
/// محتاج isolate منفصل للحالة دي، وده مينفعش يكون method جوه كلاس عادي،
/// لازم top-level function بالظبط بالشكل ده.
@pragma('vm:entry-point')
void notificationBackgroundHandler(NotificationResponse response) {
  if (response.notificationResponseType ==
          NotificationResponseType.selectedNotificationAction &&
      response.actionId == _snoozeActionId) {
    final billId = response.payload;
    if (billId != null && billId.isNotEmpty) {
      // fire-and-forget — الـ isolate هيتقفل بعد ما الدالة ترجع، فمفيش
      // داعي (ولا فايدة) من انتظار النتيجة هنا.
      NotificationService.instance.snoozeOneDay(billId);
    }
  }
}

class NotificationService {
  NotificationService._internal();
  static final NotificationService instance = NotificationService._internal();

  final FlutterLocalNotificationsPlugin _plugin =
      FlutterLocalNotificationsPlugin();

  bool _initialized = false;

  /// آخر خطأ حصل فعليًا أثناء init()/جدولة أي إشعار — بيتصفّر مع أي
  /// محاولة جديدة ناجحة. السبب: main.dart بيغلّف init() بـ try/catch
  /// صامت تمامًا (عمداً، عشان فشل تهيئة الإشعارات محايفش يمنع فتح
  /// التطبيق نفسه)، فلو init() فشلت فعليًا على جهاز معيّن (مش مجرد
  /// نظرية)، معندناش غير القيمة دي عشان نعرضها في شاشة الإعدادات
  /// (_NotificationHealthCard) بدل ما تفضل مخفية تمامًا عن المستخدم وعنّي.
  Object? lastError;

  /// بيضمن إن init() نجحت فعلاً قبل أي محاولة جدولة/إرسال — مش بس
  /// معتمدين على نجاح المحاولة الوحيدة في main.dart وقت فتح التطبيق.
  /// لو init() فشلت أو علّقت هناك (موثّق في main.dart: "لو تهيئة
  /// الإشعارات علّقت أو رمت استثناء، زي اللي حصل فعلياً")، كل الجدولة
  /// بعد كده كانت هتفشل صامتة للأبد لأن _initialized بتفضل false طول
  /// عمر التطبيق. الدالة دي بتحاول تاني كل مرة لحد ما تنجح.
  Future<void> ensureInitialized() async {
    if (_initialized) return;
    await init();
  }

  Future<void> init() async {
    if (_initialized) return;
    try {
      tz_data.initializeTimeZones();
      // TODO: استخدم flutter_timezone لتحديد المنطقة الزمنية الفعلية للجهاز
      // بدقة بدل الاعتماد على الإعداد الافتراضي للـ timezone package.
      tz.setLocalLocation(tz.getLocation('Africa/Cairo'));

      const androidInit =
          AndroidInitializationSettings('@drawable/ic_notification');
      const initSettings = InitializationSettings(android: androidInit);

      await _plugin.initialize(
        initSettings,
        onDidReceiveNotificationResponse: _onNotificationTap,
        // بيتنادى بس لما التطبيق يكون مقفول بالكامل وقت الضغط على أكشن
        // "تأجيل" — راجع التعليق فوق notificationBackgroundHandler.
        onDidReceiveBackgroundNotificationResponse:
            notificationBackgroundHandler,
      );
      _initialized = true;
      lastError = null;
    } catch (e) {
      // _initialized بتفضل false عمدًا — أي محاولة جدولة لاحقة (عبر
      // ensureInitialized) هتحاول init() تاني بدل ما تفترض نجاح وهمي.
      lastError = e;
      rethrow;
    }
  }

  /// بيتشاف لو التطبيق اتفتح من الصفر (cold start) بسبب ضغط على إشعار —
  /// الحالة دي مختلفة عن onDidReceiveNotificationResponse اللي بيشتغل بس
  /// لو التطبيق كان شغّال أصلاً (foreground/background). من غير الفحص ده،
  /// فتح التطبيق من إشعار والتطبيق مقفول بالكامل كان هيوديك للشاشة
  /// الرئيسية بدل تفاصيل الفاتورة المقصودة.
  Future<String?> getLaunchBillId() async {
    final details = await _plugin.getNotificationAppLaunchDetails();
    if (details?.didNotificationLaunchApp == true) {
      return details!.notificationResponse?.payload;
    }
    return null;
  }

  void _onNotificationTap(NotificationResponse response) {
    final billId = response.payload;
    if (billId == null || billId.isEmpty) return;

    // الضغط على زرار "ذكرني غداً" داخل الإشعار نفسه — مش المفروض يفتح
    // التطبيق، بس لو كان شغّال أصلاً (foreground) هيوصلّنا نفس الـ
    // callback ده بدل الـ background handler المنفصل.
    if (response.notificationResponseType ==
            NotificationResponseType.selectedNotificationAction &&
        response.actionId == _snoozeActionId) {
      snoozeOneDay(billId);
      return;
    }

    navigatorKey.currentState?.pushNamed('/bill-details', arguments: billId);
  }

  /// بيطلب صلاحية الإشعارات (Android 13+)، وبيرجّع فعلاً استُجيب للطلب
  /// بالموافقة ولا لأ — ده السبب الحقيقي اللي كان بيخلّي الإشعارات "مش
  /// شغالة بصمت": الكود القديم كان بيطلب الصلاحية من غير ما يتأكد من
  /// النتيجة، فلو المستخدم رفض (أو رفضها Android افتراضياً من غير ما
  /// يظهر الـ dialog أصلاً على بعض الأجهزة)، التطبيق كان بيكمّل عادي
  /// وكأن كل حاجة تمام، ويجدول الإشعارات فعلاً، لكن أندرويد بيسقطها
  /// بصمت تام بدون أي خطأ أو استثناء يوصلنا.
  Future<bool> requestPermission() async {
    final androidPlugin = _plugin.resolvePlatformSpecificImplementation<
        AndroidFlutterLocalNotificationsPlugin>();
    final granted = await androidPlugin?.requestNotificationsPermission();
    return granted ?? await hasNotificationPermission();
  }

  /// الحالة الفعلية الحالية لصلاحية الإشعارات على مستوى نظام أندرويد —
  /// مش إعداد محلي جوه التطبيق (زي notificationsEnabled في
  /// SettingsProvider). المستخدم ممكن يسحب الصلاحية من إعدادات الجهاز في
  /// أي وقت بعد الموافقة الأولى، فلازم نتأكد من الحالة الحقيقية كل مرة
  /// بدل الاعتماد على نتيجة الطلب الأول بس.
  Future<bool> hasNotificationPermission() async {
    final androidPlugin = _plugin.resolvePlatformSpecificImplementation<
        AndroidFlutterLocalNotificationsPlugin>();
    final enabled = await androidPlugin?.areNotificationsEnabled();
    return enabled ?? false;
  }

  /// هل التطبيق مستثنى من توفير الطاقة؟ القيود دي (خصوصاً على أجهزة
  /// Samsung وشاومي وهواوي) بتقدر توقف وصول الإشعارات حتى لو الصلاحية
  /// والجدولة سليمين 100%، لأن النظام بيوقف التطبيق تمامًا في الخلفية.
  Future<bool> hasBatteryOptimizationExemption() async {
    final status = await ph.Permission.ignoreBatteryOptimizations.status;
    return status.isGranted;
  }

  /// يفتح الـ dialog الرسمي من أندرويد لطلب استثناء التطبيق من توفير
  /// الطاقة. بيرجع true لو اتوافق عليه فعلاً.
  Future<bool> requestBatteryOptimizationExemption() async {
    final status = await ph.Permission.ignoreBatteryOptimizations.request();
    return status.isGranted;
  }

  /// يفتح شاشة إعدادات التطبيق نفسه (مفيد لما المستخدم يكون رفض صلاحية
  /// الإشعارات نهائيًا — عدم ظهور الـ dialog تاني بعد الرفض الأول على
  /// أندرويد معروف، فالمسار الوحيد المتبقي هو إعدادات التطبيق يدويًا).
  Future<void> openAppSettingsScreen() async {
    await ph.openAppSettings();
  }

  /// كل فاتورة ممكن يكون ليها أكتر من تذكير (reminderLeads)، فكل تذكير
  /// محتاج notification id مستقل — من غير كده كل تذكير جديد كان هيمسح
  /// اللي قبله (نفس الـ id). الـ id بيتكوّن من hash الفاتورة + index
  /// مدة التذكير في enum ReminderLeadTime (ثابت دايماً)، فمفيش تعارض.
  int _notificationIdFor(String billId, [ReminderLeadTime? lead]) {
    final base = billId.hashCode & 0x7fffff;
    final leadOffset = lead == null ? 0 : (lead.index + 1);
    return (base * 10 + leadOffset) & 0x7fffffff;
  }

  /// يجدول إشعار واحد لكل مدة تذكير في bill.reminderLeads. بما أن
  /// flutter_local_notifications لا يدعم تكرار شهري بـ offset متغير (لأن
  /// يوم التذكير = يوم السداد - مدة التذكير قد يختلف شهرياً حسب طول
  /// الشهر)، نجدول أقرب تاريخ تذكير قادم فقط لكل مدة، ثم نعيد الجدولة
  /// تلقائياً عند فتح التطبيق (انظر rescheduleAll).
  ///
  /// TODO: لضمان إعادة الجدولة حتى لو المستخدم ما فتحش التطبيق لفترة طويلة،
  /// فكّر في استخدام WorkManager / AlarmManager دوري بدل الاعتماد فقط على
  /// فتح التطبيق.
  Future<void> scheduleForBill({
    required Bill bill,
    required int hour,
    required int minute,
  }) async {
    // لو init() فشلت أو ما اتعملتش وقت فتح التطبيق (راجع main.dart)، كل
    // محاولة جدولة قبل الإصلاح ده كانت هتفشل صامتة للأبد — هنا بنحاول
    // تاني في كل مرة بدل الاعتماد على محاولة واحدة وقت الإقلاع.
    try {
      await ensureInitialized();
      await cancelForBill(bill.id);

      for (final lead in bill.reminderLeads) {
        await _scheduleOneReminder(
            bill: bill, lead: lead, hour: hour, minute: minute);
      }
      lastError = null;
    } catch (e) {
      // bill_provider.dart بيبلع الاستثناء ده بصمت عمدًا (فشل الجدولة
      // مايمنعش حفظ الفاتورة)، فده المكان الوحيد اللي بيحتفظ فعليًا
      // بتفاصيل آخر خطأ جدولة حصل — وبطاقة التشخيص في شاشة الإعدادات
      // بتعرضه للمستخدم بدل ما يختفي تمامًا.
      lastError = e;
      rethrow;
    }
  }

  Future<void> _scheduleOneReminder({
    required Bill bill,
    required ReminderLeadTime lead,
    required int hour,
    required int minute,
  }) async {
    final now = DateTime.now();
    var reminderDate = ReminderCalculator.nextReminderDate(
      anchorDate: bill.anchorDate,
      cycleValue: bill.cycleValue,
      cycleUnit: bill.cycleUnit,
      leadDays: lead.days,
      from: now,
    );

    var scheduledDateTime = DateTime(
      reminderDate.year,
      reminderDate.month,
      reminderDate.day,
      hour,
      minute,
    );

    // ReminderCalculator بيحسب بدقة "يوم" بس (من غير ساعة/دقيقة). لو
    // التاريخ المحسوب النهاردة بالظبط، لكن وقت الإشعار المختار (hour:minute)
    // يكون فات بالفعل النهاردة، scheduledDateTime هتبقى في الماضي.
    if (!scheduledDateTime.isAfter(now)) {
      final today = DateTime(now.year, now.month, now.day);
      final isSameDay = reminderDate.year == today.year &&
          reminderDate.month == today.month &&
          reminderDate.day == today.day;

      if (isSameDay) {
        // *** إصلاح خطأ جوهري ***: التاريخ المحسوب صحيح فعلاً (النهاردة)،
        // ومعاد الإشعار اليومي المعتاد (hour:minute) هو بس اللي فات —
        // مش ميعاد التذكير نفسه. الكود القديم هنا كان بيعيد حساب التذكير
        // بدايةً من "بكرة" (nextReminderDate(..., from: tomorrow))، وده
        // لفاتورة قريبة الاستحقاق (مثلاً مستحقة النهاردة أو بكرة، أو
        // reminderLeads = 0 يوم) كان بيقفز الاستحقاق كله لأقرب دورة
        // تانية (الشهر الجاي مثلاً) بدل ما يبعت التذكير النهاردة كما هو
        // متوقع — وده بالظبط سبب "عملت فاتورة تجريبية ومجابليش إشعار في
        // الميعاد": لو معاد الإشعار اليومي كان فات وقت إنشاء الفاتورة،
        // التذكير كان بيختفي لشهر كامل بدل ما يوصل النهاردة. الإصلاح:
        // نبعت التذكير بعد دقيقة واحدة بس من دلوقتي (النهاردة برضه)، مش
        // نقفز لدورة تانية.
        scheduledDateTime = now.add(const Duration(minutes: 1));
      } else {
        // التاريخ المحسوب نفسه (مش بس الساعة) في الماضي بالفعل (حالة
        // نادرة) — هنا فعلاً لازم ندفع لأقرب دورة تذكير تانية.
        final tomorrow = today.add(const Duration(days: 1));
        reminderDate = ReminderCalculator.nextReminderDate(
          anchorDate: bill.anchorDate,
          cycleValue: bill.cycleValue,
          cycleUnit: bill.cycleUnit,
          leadDays: lead.days,
          from: tomorrow,
        );
        scheduledDateTime = DateTime(
          reminderDate.year,
          reminderDate.month,
          reminderDate.day,
          hour,
          minute,
        );
      }
    }

    final tzDateTime = tz.TZDateTime.from(scheduledDateTime, tz.local);
    final daysLeft = lead.days;

    await _plugin.zonedSchedule(
      _notificationIdFor(bill.id, lead),
      'فاتورتي',
      'فاتورة ${bill.name} مستحقة بعد $daysLeft أيام',
      tzDateTime,
      const NotificationDetails(
        android: AndroidNotificationDetails(
          'fatorty_reminders',
          'تذكيرات الفواتير',
          channelDescription: 'إشعارات تذكير بمواعيد سداد الفواتير',
          importance: Importance.high,
          priority: Priority.high,
          icon: '@drawable/ic_notification',
          actions: [
            AndroidNotificationAction(
              _snoozeActionId,
              'ذكرني غداً',
              showsUserInterface: false,
              cancelNotification: true,
            ),
          ],
        ),
      ),
      payload: bill.id,
      // عمداً inexact مش exact: تذكير فاتورة مش محتاج دقة لحظية (زي منبه
      // فعلي)، ويصل عادةً خلال دقايق قليلة من الميعاد المجدول حتى في وضع
      // idle. ده بيتجنّب تمامًا الحاجة لصلاحية SCHEDULE_EXACT_ALARM
      // (اللي مرفوضة افتراضياً من Android 13+ ولازم المستخدم يمنحها يدوياً
      // من الإعدادات) وUSE_EXACT_ALARM (صلاحية مقيّدة من Google Play
      // ومخصصة فعلياً لتطبيقات المنبّه/التقويم بس — استخدامها هنا كان
      // ممكن يسبب رفض أو مراجعة إضافية وقت نشر التطبيق على المتجر).
      androidScheduleMode: AndroidScheduleMode.inexactAllowWhileIdle,
      uiLocalNotificationDateInterpretation:
          UILocalNotificationDateInterpretation.absoluteTime,
    );
  }

  /// بيلغي كل الإشعارات المحتملة لفاتورة معينة — بنمسح كل الـ ids
  /// الممكنة (واحد لكل مدة تذكير ممكنة + الـ id الأساسي القديم)، مش بس
  /// اللي الفاتورة حالياً مستخدماه، عشان نضمن مفيش إشعار قديم فاضل معلّق
  /// لو المستخدم غيّر مدد التذكير بعد ما كانت متجدولة.
  Future<void> cancelForBill(String billId) async {
    await _plugin.cancel(_notificationIdFor(billId));
    for (final lead in ReminderLeadTime.values) {
      await _plugin.cancel(_notificationIdFor(billId, lead));
    }
  }

  /// بيأجّل تذكير فاتورة معينة 24 ساعة من دلوقتي — بيتنادى من ضغطة زرار
  /// "ذكرني غداً" جوه الإشعار نفسه (foreground أو background isolate
  /// منفصل تماماً، راجع notificationBackgroundHandler فوق). مُصمَّم
  /// عشان يشتغل من غير أي اعتماد على Provider/widget tree — بس
  /// StorageService و NotificationService نفسهم، عشان يشتغل من جوه
  /// isolate خلفي لما التطبيق يكون مقفول بالكامل.
  Future<void> snoozeOneDay(String billId) async {
    try {
      if (!_initialized) await init();

      final bills = await StorageService().loadBills();
      Bill? bill;
      for (final b in bills) {
        if (b.id == billId) {
          bill = b;
          break;
        }
      }
      if (bill == null) return;

      await cancelForBill(bill.id);

      final snoozeTime = DateTime.now().add(const Duration(days: 1));
      final tzDateTime = tz.TZDateTime.from(snoozeTime, tz.local);

      await _plugin.zonedSchedule(
        _notificationIdFor(bill.id),
        'فاتورتي',
        'تذكير مؤجل: فاتورة ${bill.name}',
        tzDateTime,
        const NotificationDetails(
          android: AndroidNotificationDetails(
            'fatorty_reminders',
            'تذكيرات الفواتير',
            channelDescription: 'إشعارات تذكير بمواعيد سداد الفواتير',
            importance: Importance.high,
            priority: Priority.high,
            icon: '@drawable/ic_notification',
          ),
        ),
        payload: bill.id,
        androidScheduleMode: AndroidScheduleMode.inexactAllowWhileIdle,
        uiLocalNotificationDateInterpretation:
            UILocalNotificationDateInterpretation.absoluteTime,
      );
    } catch (_) {
      // لو فشل التأجيل، معندناش واجهة نعرض بيها خطأ هنا (ممكن نكون جوه
      // background isolate بلا UI خالص) — نسيبه بصمت بدل ما نكسّر حاجة.
    }
  }

  /// إشعار تجريبي فوري (بعد ثوانٍ قليلة) — وسيلة تشخيص داخلية يقدر بيها
  /// المستخدم (أو أي اختبار يدوي على جهاز حقيقي) يتأكد عمليًا إن
  /// الإشعارات فعلاً بتوصل على الجهاز ده، بدل الاعتماد على افتراض إن
  /// نجاح البناء يعني إن الإشعارات شغالة. بيستخدم نفس القناة والإعدادات
  /// الحقيقية المستخدمة لتذكيرات الفواتير بالظبط.
  Future<void> sendTestNotification() async {
    // بدون السطر ده، لو init() فشلت/علّقت وقت فتح التطبيق (main.dart
    // بيبلعها بصمت)، الزرار كان هيحاول يجدول على plugin مش متهيّئ
    // أصلاً — zonedSchedule كانت بترمي استثناء، وشاشة الإعدادات (قبل
    // الإصلاح ده) ما كانتش ملفوفة بـ try/catch أصلاً، فالاستثناء يروح
    // لـ Flutter error zone الافتراضي ومفيش أي SnackBar ولا رسالة تظهر
    // للمستخدم — بالظبط "الزرار مبعتش حاجة" اللي اتبلّغ.
    await ensureInitialized();
    final tzDateTime =
        tz.TZDateTime.from(DateTime.now().add(const Duration(seconds: 5)), tz.local);
    await _plugin.zonedSchedule(
      0x4a455354, // 'TEST' ثابت — إشعار تجريبي واحد بس، كل محاولة بتلغي اللي قبلها
      'فاتورتي (اختبار)',
      'لو شايف الإشعار ده، يبقى الإشعارات شغالة تمام على جهازك 👍',
      tzDateTime,
      const NotificationDetails(
        android: AndroidNotificationDetails(
          'fatorty_reminders',
          'تذكيرات الفواتير',
          channelDescription: 'إشعارات تذكير بمواعيد سداد الفواتير',
          importance: Importance.high,
          priority: Priority.high,
          icon: '@drawable/ic_notification',
        ),
      ),
      androidScheduleMode: AndroidScheduleMode.inexactAllowWhileIdle,
      uiLocalNotificationDateInterpretation:
          UILocalNotificationDateInterpretation.absoluteTime,
    );
  }

  /// يعيد جدولة كل الفواتير النشطة — يُستدعى عند فتح التطبيق وعند تغيير
  /// إعدادات الإشعارات، لضمان أن الجدول دايمًا محدّث حتى بعد مرور دورة.
  Future<void> rescheduleAll({
    required List<Bill> activeBills,
    required bool enabled,
    required int hour,
    required int minute,
  }) async {
    if (!enabled) {
      await _plugin.cancelAll();
      return;
    }
    for (final bill in activeBills) {
      await scheduleForBill(bill: bill, hour: hour, minute: minute);
    }
  }
}
