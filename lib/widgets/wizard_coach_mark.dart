import 'dart:math' as math;
import 'package:flutter/material.dart';

/// نقطة إرشاد واحدة جوه خطوة معيّنة من معالج إضافة الفاتورة — بتشاور على
/// عنصر واجهة حقيقي (عن طريق GlobalKey ثابت مملوك لـ AddBillWizardScreen
/// نفسها، مش للـ widget المؤقت بتاع الخطوة) وبتوضّح نص عربي قصير ليه.
class CoachMarkSpot {
  final GlobalKey targetKey;
  final String text;
  const CoachMarkSpot({required this.targetKey, required this.text});
}

/// محرّك حالة الدليل التفاعلي (Interactive Tutorial / Coach Marks) لمعالج
/// إضافة الفاتورة. مش مسؤول عن التنقل الفعلي بين خطوات المعالج (ده لسه
/// بيتم بزراري "التالي"/"رجوع" الحقيقيين تحت) — بس مسؤول عن: إيه العنصر
/// المميز دلوقتي، وإيه الشرح اللي بيتعرض عليه، وتتبع تقدّم الشرح جوه
/// الخطوة الحالية.
class WizardCoachMarkController extends ChangeNotifier {
  int currentWizardStep = 1;
  final Map<int, List<CoachMarkSpot>> _spots = {};
  int _subIndex = 0;
  bool _dismissed = false;

  bool get dismissed => _dismissed;

  List<CoachMarkSpot> get _currentSpots => _spots[currentWizardStep] ?? const [];

  CoachMarkSpot? get currentSpot =>
      (_subIndex >= 0 && _subIndex < _currentSpots.length)
          ? _currentSpots[_subIndex]
          : null;

  bool get hasNextSpot => _subIndex < _currentSpots.length - 1;
  bool get hasPreviousSpot => _subIndex > 0;

  /// بيتنادى من كل خطوة في initState بتاعتها بعد ما تتبني — بيحدّد رقم
  /// الخطوة الحالي، ولو أول مرة لسه الخطوة دي ما سجّلتش نقط الإرشاد
  /// بتاعتها، بيسجّلها ويرجّع مؤشر الشرح الفرعي لأول نقطة.
  void enterStep(int step, List<CoachMarkSpot> spots) {
    final isNewStep = currentWizardStep != step;
    final isFirstRegistration = !_spots.containsKey(step);
    currentWizardStep = step;
    if (isFirstRegistration) {
      _spots[step] = spots;
    }
    if (isNewStep) _subIndex = 0;
    // بنتجنّب notifyListeners() من غير داعي — الدالة دي بتتنادى من build()
    // بتاع شاشة المعالج كلها، يعني ممكن تتكرر كتير (كل ضغطة حرف في أي
    // حقل)، ومفيش فايدة من إعادة رسم طبقة الإرشاد لو مفيش حاجة اتغيّرت
    // فعليًا فيها.
    if (isNewStep || isFirstRegistration) notifyListeners();
  }

  void nextSpot() {
    if (hasNextSpot) {
      _subIndex++;
      notifyListeners();
    }
  }

  void previousSpot() {
    if (hasPreviousSpot) {
      _subIndex--;
      notifyListeners();
    }
  }

  /// "تخطي الشرح" — بيوقف الدليل التفاعلي لبقية رحلة الإضافة دي بالكامل
  /// (مش بس الخطوة الحالية)، من غير ما يأثر على البيانات المُدخلة أو
  /// إمكانية إكمال المعالج العادي.
  void skip() {
    _dismissed = true;
    notifyListeners();
  }
}

/// طبقة العرض فوق محتوى المعالج الحقيقي: خلفية معتمة بفتحة حوالين
/// العنصر المميز (العنصر نفسه فاضل شغّال وقابل للمس عادي تحتها لأن
/// الطبقة كلها IgnorePointer ما عدا فقاعة الشرح)، مع فقاعة بتعرض النص
/// وتقدّم الرحلة وأزرار "رجوع/تخطي الشرح/فهمت".
class WizardCoachMarkLayer extends StatefulWidget {
  final WizardCoachMarkController controller;
  final int totalWizardSteps;

  const WizardCoachMarkLayer({
    super.key,
    required this.controller,
    required this.totalWizardSteps,
  });

  @override
  State<WizardCoachMarkLayer> createState() => _WizardCoachMarkLayerState();
}

class _WizardCoachMarkLayerState extends State<WizardCoachMarkLayer> {
  Rect? _targetRect;
  CoachMarkSpot? _lastSpot;

  @override
  void initState() {
    super.initState();
    widget.controller.addListener(_scheduleSync);
    _scheduleSync();
  }

  @override
  void dispose() {
    widget.controller.removeListener(_scheduleSync);
    super.dispose();
  }

  /// كل مرة الخطوة أو النقطة الحالية تتغيّر (أو أول مرة الطبقة دي
  /// تتحط)، بنقيس مكان العنصر مش مرة واحدة بس فورًا، لأن الطبقة دي
  /// بتتحط فوق محتوى بيتغيّر بترانزيشن (انتقال بين خطوات المعالج نفسه
  /// بـ AnimatedSwitcher، أو حتى push الشاشة كلها لأول مرة) — لو قسنا
  /// مرة واحدة بس في الفريم اللي بعد التغيير مباشرة، ممكن نلتقط مكان
  /// العنصر وهو لسه متحرك جوه الترانزيشن (قبل ما يستقر في مكانه
  /// النهائي)، وده بالظبط اللي كان بيسبب ظهور الإطار "مش مطابق" لمكان
  /// البطاقة الحقيقي. فبنعيد القياس كذا مرة على فترات قصيرة لحد ما
  /// الترانزيشن يكون خلص مهما كانت مدته (أطول ترانزيشن مستخدم في
  /// المعالج حاليًا حوالي 300ms لصفحة المعالج نفسها، و200ms للتنقل بين
  /// خطواته الداخلية).
  void _scheduleSync() {
    WidgetsBinding.instance.addPostFrameCallback((_) => _syncTarget());
    for (final delay in const [
      Duration(milliseconds: 80),
      Duration(milliseconds: 180),
      Duration(milliseconds: 360),
    ]) {
      Future.delayed(delay, () {
        if (mounted) _syncTarget();
      });
    }
    // بنعمل setState فوري كمان عشان لو الدليل اتقفل (skip) أو النقطة
    // اتغيّرت، النص والأزرار يتحدّثوا من غير ما ننتظر حساب المكان.
    if (mounted) setState(() {});
  }

  Future<void> _syncTarget() async {
    final spot = widget.controller.currentSpot;
    if (widget.controller.dismissed || spot == null) {
      if (mounted) setState(() => _targetRect = null);
      return;
    }
    final ctx = spot.targetKey.currentContext;
    if (ctx == null) {
      if (mounted) setState(() => _targetRect = null);
      return;
    }
    try {
      await Scrollable.ensureVisible(
        ctx,
        duration: const Duration(milliseconds: 220),
        alignment: 0.2,
      );
    } catch (_) {
      // لو العنصر مش جوه Scrollable (أو أي استثناء تاني)، منكملش تمرير —
      // لسه ممكن نحسب مكانه عادي في الخطوة اللي بعدها.
    }
    if (!mounted || !ctx.mounted) return;
    final renderObject = ctx.findRenderObject();
    if (renderObject is RenderBox && renderObject.attached) {
      final topLeft = renderObject.localToGlobal(Offset.zero);
      setState(() {
        _lastSpot = spot;
        _targetRect = (topLeft & renderObject.size).inflate(6);
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final controller = widget.controller;
    final spot = controller.currentSpot;
    if (controller.dismissed || spot == null) return const SizedBox.shrink();

    final size = MediaQuery.of(context).size;
    // لو العنصر الحالي اتغيّر عن آخر مرة حسبنا فيها المكان، منستخدمش
    // مكان قديم غلط لحد ما _syncTarget يخلص (ممكن ياخد فريم واحد أو اتنين
    // بسبب التمرير التلقائي) — أحسن نخفي الفتحة مؤقتًا من إننا نوريها في
    // مكان غلط.
    final rect = identical(spot, _lastSpot) ? _targetRect : null;

    return Positioned.fill(
      child: NotificationListener<ScrollNotification>(
        onNotification: (n) {
          _scheduleSync();
          return false;
        },
        child: Stack(
          children: [
            IgnorePointer(
              child: CustomPaint(
                size: size,
                painter: _SpotlightPainter(rect: rect),
              ),
            ),
            if (rect != null)
              Positioned(
                left: rect.left,
                top: rect.top,
                width: rect.width,
                height: rect.height,
                child: IgnorePointer(
                  child: Container(
                    decoration: BoxDecoration(
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(
                        color: Theme.of(context).colorScheme.primary,
                        width: 2,
                      ),
                    ),
                  ),
                ),
              ),
            _CoachBubble(
              controller: controller,
              spot: spot,
              targetRect: rect,
              screenSize: size,
              totalWizardSteps: widget.totalWizardSteps,
            ),
          ],
        ),
      ),
    );
  }
}

class _SpotlightPainter extends CustomPainter {
  final Rect? rect;
  const _SpotlightPainter({required this.rect});

  @override
  void paint(Canvas canvas, Size size) {
    final full = Path()..addRect(Offset.zero & size);
    final paint = Paint()..color = Colors.black.withValues(alpha: 0.55);
    if (rect == null) {
      canvas.drawPath(full, paint);
      return;
    }
    final hole = Path()
      ..addRRect(RRect.fromRectAndRadius(rect!, const Radius.circular(12)));
    canvas.drawPath(Path.combine(PathOperation.difference, full, hole), paint);
  }

  @override
  bool shouldRepaint(covariant _SpotlightPainter oldDelegate) =>
      oldDelegate.rect != rect;
}

class _CoachBubble extends StatelessWidget {
  final WizardCoachMarkController controller;
  final CoachMarkSpot spot;
  final Rect? targetRect;
  final Size screenSize;
  final int totalWizardSteps;

  const _CoachBubble({
    required this.controller,
    required this.spot,
    required this.targetRect,
    required this.screenSize,
    required this.totalWizardSteps,
  });

  @override
  Widget build(BuildContext context) {
    const horizontalPadding = 16.0;
    final width = (screenSize.width - horizontalPadding * 2).clamp(0, 340).toDouble();

    // *** إصلاح خطأ جوهري ***: كانت الفقاعة بتتحط بـ "top" ثابت مبني على
    // افتراض إن ارتفاعها حوالي 150px بس (targetRect!.top - 150). النص
    // الفعلي في أكتر من خطوة (خصوصًا النقط اللي بتشاور على زرار "التالي"
    // الحقيقي تحت) أطول من كده بوضوح، فبيتكسّر على أكتر من سطر، والفقاعة
    // الحقيقية بتبقى أطول من 150px — يعني حافتها السفلية كانت بتنزل
    // لتحت وتغطّي بالظبط العنصر المميز (الزرار الحقيقي) اللي المفروض
    // تكون فوقه، فالمستخدم ميشوفوش ولا يقدر يدوس عليه. الإصلاح: لما
    // العنصر يكون في النص السفلي من الشاشة، بنثبّت الفقاعة بالحافة
    // السفلية بتاعتها (bottom) فوق العنصر مباشرة بدل الحافة العلوية
    // (top) — كده أي زيادة في ارتفاع النص بتخلي الفقاعة تكبر لفوق، مش
    // لتحت، فمستحيل تغطّي العنصر المميز تحتها مهما طال النص.
    const minTop = 60.0;
    final bottomSafeArea = MediaQuery.of(context).padding.bottom;

    final bool anchorFromBottom =
        targetRect != null && targetRect!.top > screenSize.height / 2;

    double? top;
    double? bottom;
    if (targetRect == null) {
      final maxTop = math.max(minTop, screenSize.height - 150);
      top = (screenSize.height / 2 - 90).clamp(minTop, maxTop);
    } else if (anchorFromBottom) {
      // العنصر (الزرار الحقيقي تحت) في النص السفلي — الفقاعة بتتثبّت من
      // تحت فوقه بمسافة ثابتة، وتكبر لفوق لوحدها حسب طول النص.
      bottom = math.max(
        16.0,
        screenSize.height - targetRect!.top + 14 - bottomSafeArea,
      );
    } else {
      // العنصر في النص العلوي — الفقاعة تظهر تحته وتكبر لتحت (مفيش
      // عنصر مميز تحتها هي أصلاً تغطّيه في الحالة دي).
      final maxTop = math.max(minTop, screenSize.height - 150);
      top = (targetRect!.bottom + 14).clamp(minTop, maxTop);
    }

    return Positioned(
      top: top,
      bottom: bottom,
      left: horizontalPadding,
      width: width,
      child: Material(
        color: Colors.transparent,
        child: Container(
          padding: const EdgeInsets.all(16),
          constraints: BoxConstraints(
            // صمام أمان: على شاشة صغيرة جدًا مع نص طويل جدًا، منسمحش
            // للفقاعة تاخد ارتفاع أكبر من المساحة المتاحة فعليًا (كانت
            // ممكن تطلع برّه الشاشة من فوق من غير الحد ده).
            maxHeight: screenSize.height - minTop - bottomSafeArea - 16,
          ),
          decoration: BoxDecoration(
            color: Theme.of(context).cardTheme.color ??
                Theme.of(context).colorScheme.surface,
            borderRadius: BorderRadius.circular(16),
            boxShadow: const [
              BoxShadow(color: Colors.black26, blurRadius: 16, offset: Offset(0, 6)),
            ],
          ),
          child: SingleChildScrollView(
            child: Column(
            crossAxisAlignment: CrossAxisAlignment.end,
            mainAxisSize: MainAxisSize.min,
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  TextButton(
                    onPressed: controller.skip,
                    child: const Text('تخطي الشرح'),
                  ),
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                    decoration: BoxDecoration(
                      color: Theme.of(context).colorScheme.primary.withValues(alpha: 0.12),
                      borderRadius: BorderRadius.circular(20),
                    ),
                    child: Text(
                      'الخطوة ${controller.currentWizardStep} من $totalWizardSteps',
                      style: TextStyle(
                        fontSize: 11,
                        fontWeight: FontWeight.bold,
                        color: Theme.of(context).colorScheme.primary,
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 8),
              Text(
                spot.text,
                textAlign: TextAlign.right,
                style: const TextStyle(fontSize: 13.5, height: 1.5),
              ),
              const SizedBox(height: 12),
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  if (controller.hasPreviousSpot)
                    TextButton.icon(
                      onPressed: controller.previousSpot,
                      icon: const Icon(Icons.arrow_forward_rounded, size: 16),
                      label: const Text('السابق'),
                    )
                  else
                    const SizedBox.shrink(),
                  if (controller.hasNextSpot)
                    FilledButton.icon(
                      onPressed: controller.nextSpot,
                      icon: const Icon(Icons.arrow_back_rounded, size: 16),
                      label: const Text('التالي'),
                    )
                  else
                    const SizedBox.shrink(),
                ],
              ),
            ],
            ),
          ),
        ),
      ),
    );
  }
}
