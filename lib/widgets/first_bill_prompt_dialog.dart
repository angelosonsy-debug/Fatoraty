import 'package:flutter/material.dart';

/// بداية واضحة وغير مزعجة لمستخدم جديد لسه معندوش أي فاتورة محفوظة —
/// بتتعرض مرة واحدة بس بعد الـ Onboarding، وبتسيب له اختيار حقيقي
/// (يبدأ دلوقتي، أو لاحقًا من غير أي ضغط أو بيانات وهمية). الشرح التفاعلي
/// الفعلي (Coach Marks) نفسه بيحصل بعد كده جوه معالج الإضافة نفسه —
/// شوف wizard_coach_mark.dart — مش هنا.
class FirstBillPromptDialog extends StatelessWidget {
  const FirstBillPromptDialog({super.key});

  /// بترجّع true لو المستخدم اختار "ابدأ إضافة فاتورة"، وfalse (أو null
  /// لو اتقفلت الشاشة بأي طريقة تانية) لو اختار "لاحقًا".
  static Future<bool> show(BuildContext context) async {
    final result = await showDialog<bool>(
      context: context,
      barrierDismissible: false,
      builder: (_) => const FirstBillPromptDialog(),
    );
    return result ?? false;
  }

  @override
  Widget build(BuildContext context) {
    return Dialog(
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.end,
          children: [
            Center(
              child: Container(
                width: 64,
                height: 64,
                decoration: BoxDecoration(
                  color: Theme.of(context).colorScheme.primary.withValues(alpha: 0.1),
                  borderRadius: BorderRadius.circular(18),
                ),
                child: Icon(Icons.auto_awesome_rounded,
                    size: 32, color: Theme.of(context).colorScheme.primary),
              ),
            ),
            const SizedBox(height: 16),
            const Text(
              'خلّينا نضيف أول فاتورة!',
              textAlign: TextAlign.center,
              style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
            ),
            const SizedBox(height: 10),
            Text(
              'هنساعدك تسجل أول فاتورة ليك خطوة بخطوة، علشان تعرف تستخدم '
              'فاتورتي في متابعة فواتيرك ومواعيد استحقاقها.',
              textAlign: TextAlign.center,
              style: TextStyle(color: Colors.grey.shade600, height: 1.5),
            ),
            const SizedBox(height: 24),
            SizedBox(
              width: double.infinity,
              child: ElevatedButton(
                onPressed: () => Navigator.of(context).pop(true),
                child: const Text('ابدأ إضافة فاتورة',
                    style: TextStyle(fontWeight: FontWeight.bold)),
              ),
            ),
            const SizedBox(height: 8),
            SizedBox(
              width: double.infinity,
              child: TextButton(
                onPressed: () => Navigator.of(context).pop(false),
                child: const Text('لاحقًا'),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
