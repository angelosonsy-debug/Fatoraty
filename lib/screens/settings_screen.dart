import 'package:flutter/material.dart';
import 'package:package_info_plus/package_info_plus.dart';
import 'package:provider/provider.dart';
import 'package:share_plus/share_plus.dart';
import 'package:url_launcher/url_launcher.dart';
import 'package:in_app_review/in_app_review.dart';

import '../providers/bill_provider.dart';
import '../providers/premium_provider.dart';
import '../providers/settings_provider.dart';
import '../providers/theme_provider.dart';
import '../services/backup_service.dart';
import '../services/notification_service.dart';
import 'archive_screen.dart';
import 'payment_history_screen.dart';

// TODO: استبدل برابط صفحة التطبيق الحقيقي على Google Play بعد النشر
const String kPlayStoreUrl =
    'https://play.google.com/store/apps/details?id=com.angelosonsy.fatorty';

class SettingsScreen extends StatelessWidget {
  const SettingsScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final settings = context.watch<SettingsProvider>();
    final premium = context.watch<PremiumProvider>();
    final billProvider = context.watch<BillProvider>();
    final themeProvider = context.watch<ThemeProvider>();

    final usedCount = billProvider.activeBills.length;

    return Scaffold(
      appBar: AppBar(title: const Text('الإعدادات')),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          // بطاقة حالة النسخة
          Card(
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  Row(
                    children: [
                      if (premium.isPremium)
                        const _Badge(text: 'Pro', color: Color(0xFF16A34A))
                      else
                        _Badge(
                            text: 'مجاني',
                            color: Theme.of(context).colorScheme.primary),
                      const Spacer(),
                      Text(
                        premium.isPremium ? 'نسخة Pro' : 'النسخة المجانية',
                        style: const TextStyle(fontWeight: FontWeight.bold),
                      ),
                    ],
                  ),
                  if (!premium.isPremium) ...[
                    const SizedBox(height: 12),
                    Text('$usedCount / ${premium.currentLimit} فواتير مستخدمة',
                        style: TextStyle(color: Colors.grey.shade600)),
                    const SizedBox(height: 8),
                    ClipRRect(
                      borderRadius: BorderRadius.circular(8),
                      child: LinearProgressIndicator(
                        value: (usedCount / premium.currentLimit).clamp(0, 1),
                        minHeight: 8,
                      ),
                    ),
                  ],
                ],
              ),
            ),
          ),
          const SizedBox(height: 24),

          // المظهر
          const _SectionTitle('المظهر'),
          Card(
            child: RadioGroup<ThemeMode>(
              groupValue: themeProvider.mode,
              onChanged: (m) => themeProvider.setMode(m!),
              child: const Column(
                children: [
                  RadioListTile<ThemeMode>(
                    title: Text('تلقائي (حسب النظام)'),
                    value: ThemeMode.system,
                  ),
                  RadioListTile<ThemeMode>(
                    title: Text('فاتح'),
                    value: ThemeMode.light,
                  ),
                  RadioListTile<ThemeMode>(
                    title: Text('داكن'),
                    value: ThemeMode.dark,
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 24),

          // الإشعارات
          const _SectionTitle('الإشعارات'),
          Card(
            child: Column(
              children: [
                SwitchListTile(
                  secondary: const Icon(Icons.notifications_active_rounded),
                  title: const Text('تفعيل التذكيرات'),
                  value: settings.notificationsEnabled,
                  onChanged: (v) async {
                    await settings.setNotificationsEnabled(v);
                    if (context.mounted) {
                      await context.read<BillProvider>().load();
                    }
                  },
                ),
                const Divider(height: 1),
                ListTile(
                  leading: const Icon(Icons.access_time_rounded),
                  title: const Text('وقت الإشعار'),
                  trailing: TextButton(
                    onPressed: () async {
                      final picked = await showTimePicker(
                        context: context,
                        initialTime: settings.notificationTime,
                      );
                      if (picked != null) {
                        await settings.setNotificationTime(picked);
                        if (context.mounted) {
                          await context.read<BillProvider>().load();
                        }
                      }
                    },
                    child: Text(
                      settings.notificationTime.format(context),
                      style: const TextStyle(fontWeight: FontWeight.bold),
                    ),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 12),
          const _NotificationHealthCard(),
          const SizedBox(height: 24),

          // البيانات
          const _SectionTitle('البيانات'),
          Card(
            child: Column(
              children: [
                ListTile(
                  leading: const Icon(Icons.show_chart_rounded),
                  title: const Text('سجل المصروفات'),
                  trailing: const Icon(Icons.chevron_left_rounded),
                  onTap: () => Navigator.of(context).push(
                    MaterialPageRoute(
                        builder: (_) => const PaymentHistoryScreen()),
                  ),
                ),
                const Divider(height: 1),
                ListTile(
                  leading: const Icon(Icons.archive_outlined),
                  title: const Text('الفواتير المؤرشفة'),
                  trailing: const Icon(Icons.chevron_left_rounded),
                  onTap: () => Navigator.of(context).push(
                    MaterialPageRoute(builder: (_) => const ArchiveScreen()),
                  ),
                ),
                const Divider(height: 1),
                ListTile(
                  leading: const Icon(Icons.backup_outlined),
                  title: const Text('نسخة احتياطية'),
                  subtitle: const Text('يحفظ كل الفواتير كملف يمكن حفظه أو مشاركته',
                      style: TextStyle(fontSize: 11)),
                  trailing: const Icon(Icons.chevron_left_rounded),
                  onTap: () async {
                    try {
                      await BackupService()
                          .shareBackupFile(
                              billProvider.allBills, billProvider.allPayments);
                    } catch (e) {
                      if (context.mounted) {
                        ScaffoldMessenger.of(context).showSnackBar(
                          SnackBar(content: Text('تعذّر إنشاء النسخة الاحتياطية: $e')),
                        );
                      }
                    }
                  },
                ),
                const Divider(height: 1),
                ListTile(
                  leading: const Icon(Icons.restore_page_outlined),
                  title: const Text('استرجاع من نسخة احتياطية'),
                  trailing: const Icon(Icons.chevron_left_rounded),
                  onTap: () => _handleRestore(context),
                ),
                const Divider(height: 1),
                ListTile(
                  leading: const Icon(Icons.table_chart_outlined),
                  title: const Text('تصدير البيانات (CSV)'),
                  trailing: _Badge(
                      text: 'Pro', color: Theme.of(context).colorScheme.primary),
                  onTap: () async {
                    if (!premium.isPremium) {
                      ScaffoldMessenger.of(context).showSnackBar(
                        const SnackBar(
                            content: Text('تصدير البيانات متاح لمشتركي Pro')),
                      );
                      return;
                    }
                    try {
                      await BackupService().shareCsvFile(billProvider.allBills);
                    } catch (e) {
                      if (context.mounted) {
                        ScaffoldMessenger.of(context).showSnackBar(
                          SnackBar(content: Text('تعذّر تصدير البيانات: $e')),
                        );
                      }
                    }
                  },
                ),
              ],
            ),
          ),
          const SizedBox(height: 24),

          // عن التطبيق
          const _SectionTitle('عن التطبيق'),
          Card(
            child: Column(
              children: [
                const _VersionTile(),
                const Divider(height: 1),
                ListTile(
                  leading: const Icon(Icons.star_border_rounded),
                  title: const Text('قيّم التطبيق'),
                  trailing: const Icon(Icons.chevron_left_rounded),
                  onTap: () async {
                    final inAppReview = InAppReview.instance;
                    if (await inAppReview.isAvailable()) {
                      inAppReview.requestReview();
                    } else {
                      launchUrl(Uri.parse(kPlayStoreUrl));
                    }
                  },
                ),
                const Divider(height: 1),
                ListTile(
                  leading: const Icon(Icons.share_outlined),
                  title: const Text('شارك التطبيق'),
                  trailing: const Icon(Icons.chevron_left_rounded),
                  onTap: () => Share.share(
                    'جرّب فاتورتي — تطبيق تذكير بمواعيد سداد الفواتير: $kPlayStoreUrl',
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 24),

          // TODO: فعّل Banner Ad حقيقي هنا بعد توفر AdMob Ad Unit ID
          Container(
            height: 60,
            alignment: Alignment.center,
            decoration: BoxDecoration(
              color: Colors.grey.shade200,
              borderRadius: BorderRadius.circular(12),
            ),
            child: Text('إعلان', style: TextStyle(color: Colors.grey.shade500)),
          ),
          const SizedBox(height: 16),
          Center(
            child: Text(
              'فاتورتي 🇪🇬 — متنساش فاتورة تاني',
              style: TextStyle(color: Colors.grey.shade500, fontSize: 12),
            ),
          ),
          const SizedBox(height: 16),
        ],
      ),
    );
  }
}

class _VersionTile extends StatefulWidget {
  const _VersionTile();

  @override
  State<_VersionTile> createState() => _VersionTileState();
}

class _VersionTileState extends State<_VersionTile> {
  // كان future: PackageInfo.fromPlatform() بينادى جوه build() مباشرة —
  // ده بيعمل platform channel call جديد (اتصال بكود Android الأصلي) في كل
  // مرة الشاشة تعيد البناء، وده بيحصل كتير هنا لأن SettingsScreen بتراقب
  // 4 providers مختلفة. بنخزّن الـ Future مرة واحدة بس بدل ما نكرر النداء.
  late final Future<PackageInfo> _packageInfo = PackageInfo.fromPlatform();

  @override
  Widget build(BuildContext context) {
    return FutureBuilder<PackageInfo>(
      future: _packageInfo,
      builder: (context, snapshot) {
        final version = snapshot.data?.version ?? '...';
        return ListTile(
          leading: const Icon(Icons.info_outline_rounded),
          title: const Text('الإصدار'),
          trailing: Text(version, style: TextStyle(color: Colors.grey.shade600)),
        );
      },
    );
  }
}

/// بطاقة تشخيص حالة الإشعارات الفعلية — مش بس إعداد "تفعيل التذكيرات"
/// المحلي جوه التطبيق، ده بيوضّح هل أندرويد نفسه مديله الصلاحية فعلاً
/// ولا لأ، وهل التطبيق مستثنى من توفير الطاقة (مشكلة شائعة جداً وبتوقف
/// وصول الإشعارات بصمت تام على أجهزة زي Samsung). كل الحالتين ممكن
/// تتغيّر من إعدادات الجهاز في أي وقت من غير ما التطبيق يعرف، فبنتأكد
/// منها بشكل حي كل مرة الشاشة دي تتفتح بدل الاعتماد على نتيجة قديمة.
class _NotificationHealthCard extends StatefulWidget {
  const _NotificationHealthCard();

  @override
  State<_NotificationHealthCard> createState() =>
      _NotificationHealthCardState();
}

class _NotificationHealthCardState extends State<_NotificationHealthCard>
    with WidgetsBindingObserver {
  bool? _hasPermission;
  bool? _hasBatteryExemption;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _refresh();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    // المستخدم ممكن يرجع من شاشة إعدادات أندرويد (بعد ما يفتحها من هنا)
    // ويرجع للتطبيق — نحدّث الحالة وقتها تلقائياً بدل ما تفضل قديمة.
    if (state == AppLifecycleState.resumed) _refresh();
  }

  Future<void> _refresh() async {
    final hasPermission =
        await NotificationService.instance.hasNotificationPermission();
    final hasBattery =
        await NotificationService.instance.hasBatteryOptimizationExemption();
    if (mounted) {
      setState(() {
        _hasPermission = hasPermission;
        _hasBatteryExemption = hasBattery;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    // لسه بيحمّل الحالة الحقيقية — منعرضش حالة غلط مؤقتة
    if (_hasPermission == null || _hasBatteryExemption == null) {
      return const SizedBox.shrink();
    }

    return Card(
      child: Column(
        children: [
          _HealthRow(
            icon: Icons.notifications_active_rounded,
            title: 'صلاحية الإشعارات',
            ok: _hasPermission!,
            okLabel: 'مفعّلة',
            problemLabel: 'معطّلة — التذكيرات لن تصل',
            actionLabel: 'فتح الإعدادات',
            onFix: () async {
              await NotificationService.instance.openAppSettingsScreen();
            },
          ),
          const Divider(height: 1),
          _HealthRow(
            icon: Icons.battery_saver_rounded,
            title: 'استثناء من توفير الطاقة',
            ok: _hasBatteryExemption!,
            okLabel: 'مفعّل',
            problemLabel: 'غير مفعّل — قد تتأخر أو تتوقف الإشعارات',
            actionLabel: 'طلب الاستثناء',
            onFix: () async {
              await NotificationService.instance
                  .requestBatteryOptimizationExemption();
              await _refresh();
            },
          ),
          // تم حذف زرار "إرسال إشعار تجريبي" وعرض "آخر خطأ" بعد ما
          // المستخدم أكّد إن الإشعارات بقت شغّالة فعليًا — كانوا أدوات
          // تشخيص مؤقتة لتتبع مشكلة حقيقية (R8/ProGuard كانت بتكسر حفظ
          // الإشعارات المجدولة)، اتصلحت، فمعادش لازم نوريهم لمستخدم
          // عادي. صفّين الحالة (الصلاحية + استثناء البطارية) فوق لسه
          // موجودين لأنهم مش أدوات تشخيص تقنية — مجرد حالة واضحة ومفيدة
          // باستمرار لأي مستخدم عادي.
        ],
      ),
    );
  }
}

class _HealthRow extends StatelessWidget {
  final IconData icon;
  final String title;
  final bool ok;
  final String okLabel;
  final String problemLabel;
  final String actionLabel;
  final VoidCallback onFix;

  const _HealthRow({
    required this.icon,
    required this.title,
    required this.ok,
    required this.okLabel,
    required this.problemLabel,
    required this.actionLabel,
    required this.onFix,
  });

  @override
  Widget build(BuildContext context) {
    return ListTile(
      leading: Icon(icon, color: ok ? const Color(0xFF16A34A) : Colors.orange),
      title: Text(title),
      subtitle: Text(
        ok ? okLabel : problemLabel,
        style: TextStyle(
          color: ok ? const Color(0xFF16A34A) : Colors.orange.shade800,
          fontWeight: FontWeight.w600,
        ),
      ),
      trailing: ok
          ? const Icon(Icons.check_circle_rounded, color: Color(0xFF16A34A))
          : TextButton(onPressed: onFix, child: Text(actionLabel)),
    );
  }
}

class _SectionTitle extends StatelessWidget {
  final String text;
  const _SectionTitle(this.text);

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 8, right: 4),
      child: Align(
        alignment: Alignment.centerRight,
        child: Text(text,
            style: TextStyle(
                fontWeight: FontWeight.bold, color: Colors.grey.shade600)),
      ),
    );
  }
}

/// بيفتح منتقي ملفات، يقرا نسخة احتياطية، يتأكد من المستخدم (لأن
/// الاسترجاع بيستبدل كل الفواتير الحالية بالكامل)، وبعدين يطبّقها.
Future<void> _handleRestore(BuildContext context) async {
  late final BackupData data;
  try {
    data = await BackupService().pickAndParseBackupFile();
  } catch (e) {
    if (context.mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('$e')),
      );
    }
    return;
  }
  if (!context.mounted) return;

  final confirmed = await showDialog<bool>(
    context: context,
    builder: (ctx) => AlertDialog(
      title: const Text('استرجاع نسخة احتياطية؟'),
      content: Text(
        'هيتم استبدال كل الفواتير الحالية بـ ${data.bills.length} '
        'فاتورة من النسخة الاحتياطية. الفواتير الحالية هتتمسح ولا يمكن '
        'التراجع عن ده.',
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(ctx, false),
          child: const Text('إلغاء'),
        ),
        TextButton(
          onPressed: () => Navigator.pop(ctx, true),
          child: const Text('استرجاع', style: TextStyle(color: Colors.red)),
        ),
      ],
    ),
  );

  if (confirmed != true || !context.mounted) return;

  try {
    await context
        .read<BillProvider>()
        .restoreFromBackup(data.bills, data.payments);
    if (context.mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('تم الاسترجاع بنجاح')),
      );
    }
  } catch (e) {
    if (context.mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('حصل خطأ أثناء الاسترجاع: $e')),
      );
    }
  }
}

class _Badge extends StatelessWidget {
  final String text;
  final Color color;
  const _Badge({required this.text, required this.color});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
      decoration: BoxDecoration(
        color: color,
        borderRadius: BorderRadius.circular(20),
      ),
      child: Text(text,
          style: const TextStyle(
              color: Colors.white, fontSize: 12, fontWeight: FontWeight.bold)),
    );
  }
}
