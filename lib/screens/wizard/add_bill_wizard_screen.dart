import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';

import '../../models/bill.dart';
import '../../providers/bill_provider.dart';
import '../../services/storage_service.dart';
import '../../widgets/wizard_coach_mark.dart';
import '../../widgets/wizard_step_indicator.dart';
import 'step1_service_type.dart';
import 'step2_bill_kind.dart';
import 'step3_bill_data.dart';
import 'step4_confirmation.dart';

class AddBillWizardScreen extends StatefulWidget {
  const AddBillWizardScreen({super.key});

  @override
  State<AddBillWizardScreen> createState() => _AddBillWizardScreenState();
}

class _AddBillWizardScreenState extends State<AddBillWizardScreen> {
  int _step = 1;
  bool _isSaving = false;

  BillServiceType? serviceType;
  BillKind kind = BillKind.monthlyBill;
  String name = '';

  // دورة السداد — تحل محل dueDayOfMonth القديمة، وبتدعم أي دورة (مش بس
  // شهري): anchorDate هو أول/أقرب تاريخ استحقاق معروف، وcycleValue +
  // cycleUnit بيحددوا كل كام وحدة بتتكرر الفاتورة.
  DateTime anchorDate = DateTime.now();
  int cycleValue = 1;
  BillCycleUnit cycleUnit = BillCycleUnit.month;

  double? approximateAmount;
  String? referenceNumber;
  List<ReminderLeadTime> reminderLeads = [ReminderLeadTime.twoDays];
  bool _cycleFieldValid = true;

  // ===================== الدليل التفاعلي (Coach Marks) =====================
  // بيشتغل بس لمستخدم لسه معندوش أي فاتورة محفوظة ولسه ما شافش الدليل
  // ده قبل كده — نفس شرط الدليل القديم (غير التفاعلي) بالظبط، بس دلوقتي
  // بيوجّه فوق عناصر الواجهة الفعلية نفسها بدل ما يعرض شاشة شرح منفصلة.
  bool _tutorialActive = false;
  late final _coach = WizardCoachMarkController();
  final _electricityTileKey = GlobalKey();
  final _monthlyCardKey = GlobalKey();
  final _nameFieldKey = GlobalKey();
  final _dueDateFieldKey = GlobalKey();
  final _referenceNumberFieldKey = GlobalKey();
  final _amountFieldKey = GlobalKey();
  final _saveButtonKey = GlobalKey();
  // زرار "التالي" الحقيقي أسفل الصفحة (مش زرار "التالي" اللي جوه فقاعة
  // الشرح نفسها — ده بينقّل بين خطوات *الشرح*، ده بينفّذ الانتقال الفعلي
  // بين صفحات المعالج). كان من غير GlobalKey (بس ValueKey للـ
  // AnimatedSwitcher)، فمستحيل كان الدليل التفاعلي يأشّر عليه خالص.
  final _pageNextButtonKey = GlobalKey();

  @override
  void initState() {
    super.initState();
    _maybeEnableTutorial();
  }

  @override
  void dispose() {
    _coach.dispose();
    super.dispose();
  }

  Future<void> _maybeEnableTutorial() async {
    try {
      final storage = StorageService();
      final seen = await storage.wizardTutorialSeen();
      if (seen || !mounted) return;
      final billProvider = context.read<BillProvider>();
      if (billProvider.activeBills.isNotEmpty) return;
      // بنسجّل "اتشاف" فورًا زي الدليل القديم بالظبط — عشان لو المستخدم
      // قفل المعالج أو ضغط "تخطي الشرح"، الدليل مبيرجعش يفتح تاني لوحده
      // في كل مرة يفتح فيها المعالج (مش مزعج).
      await storage.setWizardTutorialSeen();
      if (mounted) setState(() => _tutorialActive = true);
      _syncCoachStep();
    } catch (_) {
      // فشل تفعيل الدليل مش حاجة توقف المستخدم من استخدام المعالج نفسه
    }
  }

  /// بيسجّل نقط الإرشاد بتاعة الخطوة الحالية مع الـ controller — دايمًا
  /// بعد الفريم الحالي (post-frame)، عشان أبدًا منستدعيش notifyListeners()
  /// بتاعة الـ controller في نص build() بتاع الشاشة دي نفسها (ده كان
  /// هيسبب خطأ "setState() called during build" على طبقة الإرشاد).
  void _syncCoachStep() {
    if (!_tutorialActive) return;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) _coach.enterStep(_step, _spotsForStep(_step));
    });
  }

  List<CoachMarkSpot> _spotsForStep(int step) {
    switch (step) {
      case 1:
        return [
          CoachMarkSpot(
            targetKey: _electricityTileKey,
            text: 'هنساعدك تضيف أول فاتورة بمثال فاتورة الكهرباء — اختار '
                '"كهرباء" هنا (وتقدر تختار نوع تاني لو حابب).',
          ),
          CoachMarkSpot(
            targetKey: _pageNextButtonKey,
            text: 'كويس! دلوقتي دوس زرار "التالي" هنا تحت عشان تكمل '
                'لخطوة نوع الفاتورة.',
          ),
        ];
      case 2:
        return [
          CoachMarkSpot(
            targetKey: _monthlyCardKey,
            text: 'فاتورة الكهرباء العادية بتتحاسب شهري — اختار "فاتورة '
                'شهرية" (أو "كارت شحن" لو عندك عداد مسبوق الدفع).',
          ),
          CoachMarkSpot(
            targetKey: _pageNextButtonKey,
            text: 'تمام، دوس "التالي" هنا تحت عشان تكمل لبيانات الفاتورة.',
          ),
        ];
      case 3:
        return [
          CoachMarkSpot(
            targetKey: _nameFieldKey,
            text: 'اكتب اسم يساعدك تميّز الفاتورة، زي "كهرباء البيت".',
          ),
          CoachMarkSpot(
            targetKey: _dueDateFieldKey,
            text: 'حدّد اليوم الصحيح لاستحقاق الفاتورة، علشان نساعدك تتابع موعدها.',
          ),
          CoachMarkSpot(
            targetKey: _referenceNumberFieldKey,
            text: 'لو حابب، اكتب رقم العداد هنا — مش إجباري، بس بيسهّل '
                'عليك نسخ الرقم وقت السداد لاحقًا.',
          ),
          CoachMarkSpot(
            targetKey: _amountFieldKey,
            text: 'اكتب المبلغ لو متاح عندك. ما تكتبش مبلغ افتراضي مش '
                'حقيقي — سيبه فاضي لو مش عارفه دلوقتي.',
          ),
          CoachMarkSpot(
            targetKey: _pageNextButtonKey,
            text: 'كمّلت البيانات؟ دوس "التالي" هنا تحت عشان تراجع '
                'وتحفظ الفاتورة.',
          ),
        ];
      case 4:
        return [
          CoachMarkSpot(
            targetKey: _saveButtonKey,
            text: 'راجع البيانات فوق، وبعدين دوس هنا عشان تحفظ أول فاتورة '
                'ليك فعليًا وتفعّل التذكير.',
          ),
        ];
      default:
        return const [];
    }
  }

  bool get _canGoNext {
    switch (_step) {
      case 1:
        return serviceType != null;
      case 2:
        return true;
      case 3:
        // بنتأكد من حالة الحقل المعروضة فعلياً (_cycleFieldValid)، مش بس
        // آخر قيمة صالحة اتحفظت — عشان لو المستخدم مسح الحقل أو كتب رقم
        // خارج النطاق، منسمحوش نكمل بقيمة قديمة من غير ما هو يلاحظ.
        return name.trim().isNotEmpty && _cycleFieldValid && cycleValue >= 1;
      default:
        return true;
    }
  }

  void _next() {
    if (!_canGoNext) return;
    HapticFeedback.selectionClick();
    if (_step < 4) {
      setState(() => _step++);
      _syncCoachStep();
    }
  }

  void _back() {
    HapticFeedback.selectionClick();
    if (_step > 1) {
      setState(() => _step--);
      _syncCoachStep();
    } else {
      Navigator.of(context).pop();
    }
  }

  Future<void> _save() async {
    // حماية من الضغط المتكرر السريع على الزر — كان ممكن يعمل أكتر من
    // فاتورة مكررة لنفس البيانات لو المستخدم ضغط تاني قبل ما الأول يخلص.
    if (_isSaving) return;
    setState(() => _isSaving = true);
    HapticFeedback.mediumImpact();
    try {
      await context.read<BillProvider>().addBill(
            name: name.trim(),
            serviceType: serviceType!,
            kind: kind,
            anchorDate: anchorDate,
            cycleValue: cycleValue,
            cycleUnit: cycleUnit,
            approximateAmount: approximateAmount,
            referenceNumber: referenceNumber,
            reminderLeads: reminderLeads,
          );
      if (mounted) Navigator.of(context).popUntil((r) => r.isFirst);
    } finally {
      if (mounted) setState(() => _isSaving = false);
    }
  }

  void _onServiceSelected(BillServiceType type) {
    setState(() {
      final wasDefault = serviceType == null;
      serviceType = type;
      if (name.isEmpty) name = type.label;
      // نقترح دورة سداد مناسبة لنوع الخدمة (مثلاً خط أرضي = ربع سنوي
      // افتراضياً في مصر)، بس بس لو المستخدم لسه ما لمسش الدورة بنفسه —
      // عشان لو رجع لخطوة 1 وغيّر النوع بعد ما عدّل الدورة يدوياً في
      // خطوة 3، متغيّرش قيمته من تحته.
      if (wasDefault || _cycleUntouched) {
        final preset = type.defaultCyclePreset;
        cycleValue = preset.value;
        cycleUnit = preset.unit;
        final now = DateTime.now();
        anchorDate = preset.matches(1, BillCycleUnit.month)
            ? DateTime(now.year, now.month, 1) // نفس الافتراضي القديم (يوم 1)
            : DateTime(now.year, now.month, now.day);
      }
    });
  }

  // بيتسجل true بس أول مرة؛ بمجرد ما المستخدم يلمس أي عنصر في اختيار
  // الدورة بنفسه في خطوة 3، بيبقى false ومنغيّرش الاقتراح التلقائي بعد كده.
  bool _cycleUntouched = true;

  @override
  Widget build(BuildContext context) {
    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, _) {
        if (didPop) return;
        _back();
      },
      child: Stack(
        children: [
          Scaffold(
            appBar: AppBar(
              title: const Text('إضافة فاتورة جديدة'),
              leading: const SizedBox.shrink(),
              actions: [
                IconButton(
                  icon: const Icon(Icons.close_rounded),
                  onPressed: () => Navigator.of(context).pop(),
                ),
              ],
            ),
            body: Column(
              children: [
                WizardStepIndicator(currentStep: _step),
                const Divider(height: 1),
                Expanded(
                  child: AnimatedSwitcher(
                    duration: const Duration(milliseconds: 200),
                    child: _buildStep(),
                  ),
                ),
              ],
            ),
            bottomNavigationBar: SafeArea(
              minimum: const EdgeInsets.all(16),
              child: _step == 4
                  ? ElevatedButton.icon(
                      key: _saveButtonKey,
                      style: ElevatedButton.styleFrom(
                        backgroundColor: const Color(0xFF16A34A),
                      ),
                      onPressed: _isSaving ? null : _save,
                      icon: _isSaving
                          ? const SizedBox(
                              width: 18,
                              height: 18,
                              child: CircularProgressIndicator(
                                strokeWidth: 2,
                                valueColor:
                                    AlwaysStoppedAnimation<Color>(Colors.white),
                              ),
                            )
                          : const Icon(Icons.check_rounded),
                      label: const Text(
                        'حفظ وتفعيل التذكير',
                        style:
                            TextStyle(fontWeight: FontWeight.bold, fontSize: 16),
                      ),
                    )
                  : ElevatedButton.icon(
                      key: _pageNextButtonKey,
                      onPressed: _canGoNext ? _next : null,
                      icon: const Icon(Icons.arrow_back_rounded),
                      label: const Text(
                        'التالي',
                        style:
                            TextStyle(fontWeight: FontWeight.bold, fontSize: 16),
                      ),
                    ),
            ),
          ),
          if (_tutorialActive)
            WizardCoachMarkLayer(controller: _coach, totalWizardSteps: 4),
        ],
      ),
    );
  }

  Widget _buildStep() {
    switch (_step) {
      case 1:
        return Step1ServiceType(
          key: const ValueKey('step1'),
          selected: serviceType,
          onSelected: _onServiceSelected,
          electricityTileKey: _tutorialActive ? _electricityTileKey : null,
        );
      case 2:
        return Step2BillKind(
          key: const ValueKey('step2'),
          selected: kind,
          onSelected: (k) => setState(() => kind = k),
          monthlyCardKey: _tutorialActive ? _monthlyCardKey : null,
        );
      case 3:
        return Step3BillData(
          key: const ValueKey('step3'),
          name: name,
          serviceType: serviceType,
          kind: kind,
          anchorDate: anchorDate,
          cycleValue: cycleValue,
          cycleUnit: cycleUnit,
          approximateAmount: approximateAmount,
          referenceNumber: referenceNumber,
          reminderLeads: reminderLeads,
          onNameChanged: (v) => setState(() => name = v),
          onAmountChanged: (v) => setState(() => approximateAmount = v),
          onReferenceNumberChanged: (v) => setState(() => referenceNumber = v),
          onRemindersChanged: (v) => setState(() => reminderLeads = v),
          onCycleChanged: (value, unit, anchor) => setState(() {
            _cycleUntouched = false;
            cycleValue = value;
            cycleUnit = unit;
            anchorDate = anchor;
          }),
          onCycleValidityChanged: (v) =>
              setState(() => _cycleFieldValid = v),
          nameFieldKey: _tutorialActive ? _nameFieldKey : null,
          dueDateFieldKey: _tutorialActive ? _dueDateFieldKey : null,
          referenceNumberFieldKey:
              _tutorialActive ? _referenceNumberFieldKey : null,
          amountFieldKey: _tutorialActive ? _amountFieldKey : null,
        );
      case 4:
        return Step4Confirmation(
          key: const ValueKey('step4'),
          name: name,
          serviceType: serviceType!,
          kind: kind,
          anchorDate: anchorDate,
          cycleValue: cycleValue,
          cycleUnit: cycleUnit,
          approximateAmount: approximateAmount,
          referenceNumber: referenceNumber,
          reminderLeads: reminderLeads,
        );
      default:
        return const SizedBox.shrink();
    }
  }
}
