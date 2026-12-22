import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../utils/app_launch_helper.dart';

/// طرق دفع عامة متاحة في مصر — فوري وإنستاباي بزرار "فتح" فعلي (يفتح
/// التطبيق المثبت مباشرة، أو صفحته على جوجل بلاي لو لسه مش محمّل)،
/// والباقي (محافظ موبايل، تطبيقات بنوك، مكتب البريد) نص إرشادي بس، مش
/// روابط مباشرة. السبب: معنديش طريقة أتأكد من صحة روابط deep link
/// لتطبيقات المحافظ (Vodafone Cash، Orange Cash، إلخ) من غير بيئة اختبار
/// حقيقية، وزرار "بيفتح حاجة" ومبيشتغلش أسوأ من مفيش زرار خالص.
///
/// لو الفاتورة ليها رقم مرجعي (رقم عداد/كارت/هاتف/واي فاي)، بيتعرض فوق
/// في بطاقة بارزة مع زرار نسخ — ولما المستخدم يضغط "فتح" على فوري أو
/// إنستاباي، بننسخ الرقم تلقائيًا الأول قبل ما نفتح التطبيق، عشان يلزقه
/// هو بنفسه في الخانة المطلوبة جوه التطبيق (التطبيقين مالهمش API عام
/// نقدر نملى بيه الرقم مباشرة من برا).
class PaymentMethodsSheet extends StatelessWidget {
  final String? referenceNumber;
  final String? referenceLabel;

  const PaymentMethodsSheet({
    super.key,
    this.referenceNumber,
    this.referenceLabel,
  });

  static Future<void> show(
    BuildContext context, {
    String? referenceNumber,
    String? referenceLabel,
  }) {
    return showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (_) => PaymentMethodsSheet(
        referenceNumber: referenceNumber,
        referenceLabel: referenceLabel,
      ),
    );
  }

  bool get _hasReference =>
      referenceNumber != null && referenceNumber!.trim().isNotEmpty;

  Future<void> _copyReference(BuildContext context, {bool silent = false}) async {
    if (!_hasReference) return;
    await Clipboard.setData(ClipboardData(text: referenceNumber!.trim()));
    if (!silent && context.mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('تم نسخ الرقم')),
      );
    }
  }

  Future<void> _openPaymentApp(
    BuildContext context, {
    required String androidPackage,
  }) async {
    HapticFeedback.selectionClick();
    if (_hasReference) {
      // بننسخ من غير ما نعرض SnackBar مستقل، وبدل منه رسالة واحدة واضحة
      // بتوضح إن الرقم اتنسخ وهيتفتح التطبيق دلوقتي.
      await Clipboard.setData(ClipboardData(text: referenceNumber!.trim()));
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content:
                Text('تم نسخ ${referenceLabel ?? "الرقم"} — الصقه في التطبيق بعد ما يفتح'),
            duration: const Duration(seconds: 3),
          ),
        );
      }
    }
    await AppLaunchHelper.openAppOrGooglePlay(androidPackage);
  }

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: EdgeInsets.only(
        left: 20,
        right: 20,
        top: 20,
        bottom: MediaQuery.of(context).viewInsets.bottom + 20,
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.end,
        children: [
          Center(
            child: Container(
              width: 40,
              height: 4,
              decoration: BoxDecoration(
                color: Colors.grey.shade300,
                borderRadius: BorderRadius.circular(4),
              ),
            ),
          ),
          const SizedBox(height: 16),
          const Text('طرق الدفع',
              style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold)),
          const SizedBox(height: 4),
          Text(
            'فاتورتي بيفكّرك بس — السداد بيتم من برا التطبيق عن طريق أي من الطرق دي',
            style: TextStyle(color: Colors.grey.shade600, fontSize: 12),
          ),
          if (_hasReference) ...[
            const SizedBox(height: 16),
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(
                color: Theme.of(context).colorScheme.primary.withValues(alpha: 0.08),
                borderRadius: BorderRadius.circular(12),
                border: Border.all(
                  color: Theme.of(context).colorScheme.primary.withValues(alpha: 0.25),
                ),
              ),
              child: Row(
                children: [
                  IconButton(
                    visualDensity: VisualDensity.compact,
                    icon: const Icon(Icons.copy_rounded, size: 20),
                    tooltip: 'نسخ',
                    onPressed: () => _copyReference(context),
                  ),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.end,
                      children: [
                        Text(referenceNumber!,
                            style: const TextStyle(
                                fontWeight: FontWeight.bold, fontSize: 16)),
                        const SizedBox(height: 2),
                        Text(
                          '${referenceLabel ?? "الرقم المرجعي"} — هيتنسخ تلقائي لما تفتح فوري أو إنستاباي',
                          style: TextStyle(color: Colors.grey.shade600, fontSize: 11),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ],
          const SizedBox(height: 20),
          Card(
            child: ListTile(
              // لوجو فوري الرسمي (مش أيقونة عامة) — على خلفية بيضا عشان
              // ألوانه الصفراء/الزرقاء الأصلية تبان زي ما هي من غير ما
              // تتغير بخلفية ملونة تانية تضارب لون اللوجو نفسه.
              leading: Container(
                width: 64,
                height: 44,
                padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 6),
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(color: const Color(0xFFE5E7EB)),
                ),
                child: Image.asset(
                  'assets/payment_logos/fawry.png',
                  fit: BoxFit.contain,
                ),
              ),
              title: const Text('تطبيق myFawry',
                  style: TextStyle(fontWeight: FontWeight.bold)),
              subtitle: const Text('التطبيق الرسمي لفوري — سداد كل أنواع الفواتير'),
              trailing: FilledButton(
                onPressed: () => _openPaymentApp(context,
                    androidPackage: 'com.fawry.myfawry'),
                child: const Text('فتح'),
              ),
            ),
          ),
          const SizedBox(height: 10),
          Card(
            child: ListTile(
              // نفس الفكرة: لوجو إنستاباي الرسمي على خلفية بيضا.
              leading: Container(
                width: 64,
                height: 44,
                padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 6),
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(color: const Color(0xFFE5E7EB)),
                ),
                child: Image.asset(
                  'assets/payment_logos/instapay.png',
                  fit: BoxFit.contain,
                ),
              ),
              title: const Text('إنستاباي (InstaPay)',
                  style: TextStyle(fontWeight: FontWeight.bold)),
              subtitle: const Text('تحويل فوري من حسابك البنكي برقم الموبايل أو IPA'),
              trailing: FilledButton(
                onPressed: () => _openPaymentApp(context,
                    androidPackage: 'com.egyptianbanks.instapay'),
                child: const Text('فتح'),
              ),
            ),
          ),
          const SizedBox(height: 16),
          _InfoTile(
            icon: Icons.phone_android_rounded,
            title: 'محافظ الموبايل',
            text: 'فودافون كاش، أورانج كاش، اتصالات كاش، WE Pay — من تطبيق '
                'المحفظة بتاعتك مباشرة أو بكود USSD.'
                '${_hasReference ? ' انسخ ${referenceLabel ?? "الرقم"} فوق قبل ما تفتح المحفظة.' : ''}',
          ),
          const SizedBox(height: 10),
          const _InfoTile(
            icon: Icons.account_balance_rounded,
            title: 'تطبيق البنك',
            text: 'أغلب البنوك المصرية بتتيح دفع الفواتير من تطبيق الموبايل بانكينج.',
          ),
          const SizedBox(height: 10),
          const _InfoTile(
            icon: Icons.local_post_office_outlined,
            title: 'مكتب البريد',
            text: 'سداد نقدي مباشر من أي فرع بريد مصر.',
          ),
        ],
      ),
    );
  }
}

class _InfoTile extends StatelessWidget {
  final IconData icon;
  final String title;
  final String text;
  const _InfoTile({required this.icon, required this.title, required this.text});

  @override
  Widget build(BuildContext context) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Icon(icon, size: 20, color: Colors.grey.shade600),
        const SizedBox(width: 10),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(title, style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 13)),
              const SizedBox(height: 2),
              Text(text, style: TextStyle(color: Colors.grey.shade600, fontSize: 12)),
            ],
          ),
        ),
      ],
    );
  }
}
