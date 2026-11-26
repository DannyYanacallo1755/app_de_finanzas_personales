import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'dart:math' as math;
import 'package:provider/provider.dart';
import 'package:contador/ui/core/app_provider.dart';
import 'package:contador/ui/core/motion/pressable.dart';
import 'package:contador/domain/models/category.dart';
import 'package:contador/domain/models/expense.dart';
import 'package:contador/domain/models/month_key.dart';
import 'package:contador/domain/models/payment_method.dart';
import 'package:contador/ui/core/theme/app_theme.dart';
import 'package:contador/ui/core/widgets/payment_method_style.dart';
import 'package:contador/ui/core/widgets/section_label.dart';
import 'package:contador/ui/core/motion/motion.dart';
import 'package:contador/ui/features/debts/views/debt_terms_fields.dart';
import 'package:contador/ui/features/debts/views/loan_sheet.dart'
    show debtErrorText;

class AddExpenseScreen extends StatefulWidget {
  final Expense? existing;

  /// Fecha propuesta para un gasto nuevo (p. ej. desde el cierre de un mes).
  final DateTime? initialDate;

  /// Empieza con "Lo debo" elegido (alguien pagó por mí).
  final bool startOnCredit;

  const AddExpenseScreen({
    super.key,
    this.existing,
    this.initialDate,
    this.startOnCredit = false,
  });

  /// Fecha por defecto de un gasto nuevo: ahora si se ve el mes actual; si se
  /// ve un mes pasado, su último día, para que el gasto quede en ese mes.
  static DateTime defaultDateFor(DateTime viewedMonth, DateTime now) {
    if (viewedMonth.year == now.year && viewedMonth.month == now.month) {
      return now;
    }
    final last = MonthKey.lastDay(MonthKey.of(viewedMonth));
    return DateTime(last.year, last.month, last.day, 12);
  }

  @override
  State<AddExpenseScreen> createState() => _AddExpenseScreenState();
}

class _AddExpenseScreenState extends State<AddExpenseScreen>
    with TickerProviderStateMixin {
  final _formKey = GlobalKey<FormState>();
  final _amountController = TextEditingController();
  final _descController = TextEditingController();
  String _selectedCategoryId = 'food';
  late DateTime _selectedDate;
  bool _saving = false;
  PaymentMethod? _paymentMethod;

  /// "Lo debo": alguien pagó por mí; el dinero sale al abonar la deuda.
  bool _onCredit = false;
  DebtTerms _terms = const DebtTerms();
  final _termsKey = GlobalKey<DebtTermsFieldsState>();
  String? _installmentError;

  /// Es un gasto que ya estaba a deber: sus condiciones se editan en Deudas.
  bool get _wasOnCredit => widget.existing?.isOnCredit ?? false;

  /// Son los intereses de un abono: no se cambian desde aquí.
  bool get _isInterest => widget.existing?.debtId != null && !_wasOnCredit;

  // Staggered entrance
  late final AnimationController _entranceCtrl;
  late final List<Animation<double>> _fadeAnims;
  late final List<Animation<Offset>> _slideAnims;

  // Shake on validation error
  late final AnimationController _shakeCtrl;
  late final Animation<double> _shakeAnim;

  @override
  void initState() {
    super.initState();
    final e = widget.existing;
    if (e != null) {
      _amountController.text = e.amount.toString();
      _descController.text = e.description;
      _selectedCategoryId = e.categoryId;
      _paymentMethod = e.paymentMethod;
      _onCredit = e.isOnCredit;
      _selectedDate = e.date;
    } else {
      _onCredit = widget.startOnCredit;
      _selectedDate =
          widget.initialDate ??
          AddExpenseScreen.defaultDateFor(
            context.read<AppProvider>().selectedMonth,
            DateTime.now(),
          );
    }

    // ── Staggered entrance ──
    _entranceCtrl = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 900),
    );
    const delays = [0.0, 0.13, 0.26, 0.39, 0.52];
    _fadeAnims = delays
        .map(
          (d) => Tween<double>(begin: 0, end: 1).animate(
            CurvedAnimation(
              parent: _entranceCtrl,
              curve: Interval(
                d,
                (d + 0.5).clamp(0.0, 1.0),
                curve: Curves.easeOut,
              ),
            ),
          ),
        )
        .toList();
    _slideAnims = delays
        .map(
          (d) => Tween<Offset>(begin: const Offset(0, 0.28), end: Offset.zero)
              .animate(
                CurvedAnimation(
                  parent: _entranceCtrl,
                  curve: Interval(
                    d,
                    (d + 0.5).clamp(0.0, 1.0),
                    curve: Curves.easeOutCubic,
                  ),
                ),
              ),
        )
        .toList();
    _entranceCtrl.forward();

    // ── Shake ──
    _shakeCtrl = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 400),
    );
    _shakeAnim = Tween<double>(
      begin: 0,
      end: 1,
    ).animate(CurvedAnimation(parent: _shakeCtrl, curve: Curves.elasticIn));
  }

  @override
  void dispose() {
    _amountController.dispose();
    _descController.dispose();
    _entranceCtrl.dispose();
    _shakeCtrl.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    final badInstallment =
        _onCredit && (_termsKey.currentState?.hasInvalidInstallment ?? false);
    setState(
      () => _installmentError = badInstallment
          ? 'Introduce un importe válido'
          : null,
    );
    if (!_formKey.currentState!.validate() || badInstallment) {
      _shakeCtrl.forward(from: 0);
      HapticFeedback.heavyImpact();
      return;
    }
    setState(() => _saving = true);
    HapticFeedback.lightImpact();
    final provider = context.read<AppProvider>();
    final amount = double.parse(_amountController.text.replaceAll(',', '.'));

    final method = _onCredit ? null : _paymentMethod;
    try {
      final existing = widget.existing;
      if (existing != null) {
        final updated = Expense(
          id: existing.id,
          amount: amount,
          categoryId: _selectedCategoryId,
          description: _descController.text.trim(),
          date: _selectedDate,
          paymentMethod: method,
          recurringId: existing.recurringId,
          debtId: existing.debtId,
        );
        if (_onCredit && !_wasOnCredit) {
          await provider.convertExpenseToOwed(
            existing,
            updated,
            contact: _terms.contact,
            dueDate: _terms.dueDate,
            installment: _terms.installment,
          );
        } else {
          await provider.updateExpense(existing, updated);
        }
      } else {
        final expense = Expense(
          id: '',
          amount: amount,
          categoryId: _selectedCategoryId,
          description: _descController.text.trim(),
          date: _selectedDate,
          paymentMethod: method,
        );
        if (_onCredit) {
          await provider.addOwedExpense(
            expense,
            contact: _terms.contact,
            dueDate: _terms.dueDate,
            installment: _terms.installment,
          );
        } else {
          await provider.addExpense(expense);
        }
      }
    } catch (e) {
      debugPrint('No se pudo guardar el gasto: $e');
      if (!mounted) return;
      setState(() => _saving = false);
      _showSaveError(context, e);
      return;
    }

    if (mounted) Navigator.pop(context);
  }

  static void _showSaveError(BuildContext context, Object error) {
    ScaffoldMessenger.of(
      context,
    ).showSnackBar(SnackBar(content: Text(debtErrorText(error))));
  }

  Future<void> _pickDate() async {
    final picked = await showDatePicker(
      context: context,
      initialDate: _selectedDate,
      firstDate: DateTime(2020),
      lastDate: DateTime.now(),
      locale: const Locale('es', 'ES'),
      builder: (context, child) => Theme(
        data: Theme.of(context).copyWith(
          colorScheme: const ColorScheme.dark(
            primary: AppTheme.primary,
            surface: AppTheme.cardBg,
            onSurface: AppTheme.textPrimary,
          ),
          dialogTheme: const DialogThemeData(backgroundColor: AppTheme.cardBg),
        ),
        child: child!,
      ),
    );
    if (picked != null) {
      HapticFeedback.selectionClick();
      // Conserva la hora: el detalle del día agrupa por franja horaria.
      setState(
        () => _selectedDate = DateTime(
          picked.year,
          picked.month,
          picked.day,
          _selectedDate.hour,
          _selectedDate.minute,
        ),
      );
    }
  }

  void _selectCategory(String id) {
    HapticFeedback.selectionClick();
    setState(() => _selectedCategoryId = id);
  }

  /// Tocar el método ya elegido lo deja sin especificar.
  void _selectMethod(PaymentMethod method) {
    HapticFeedback.selectionClick();
    setState(() {
      _paymentMethod = _paymentMethod == method && !_onCredit ? null : method;
      _onCredit = false;
    });
  }

  void _toggleCredit() {
    HapticFeedback.selectionClick();
    setState(() {
      _onCredit = !_onCredit;
      if (_onCredit) _paymentMethod = null;
    });
  }

  Widget _entrance(int i, Widget child) => FadeTransition(
    opacity: _fadeAnims[i],
    child: SlideTransition(position: _slideAnims[i], child: child),
  );

  Category get _selectedCategory =>
      Category.defaults.firstWhere((c) => c.id == _selectedCategoryId);

  @override
  Widget build(BuildContext context) {
    final isEditing = widget.existing != null;
    final cat = _selectedCategory;

    return Scaffold(
      backgroundColor: AppTheme.background,
      appBar: AppBar(
        backgroundColor: AppTheme.background,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        leading: IconButton(
          icon: const Icon(
            Icons.arrow_back_ios_new_rounded,
            color: AppTheme.textSecondary,
            size: 18,
          ),
          onPressed: () => Navigator.pop(context),
        ),
        title: Text(
          isEditing ? 'Editar gasto' : 'Nuevo gasto',
          style: const TextStyle(
            color: AppTheme.textPrimary,
            fontWeight: FontWeight.bold,
            fontSize: 17,
          ),
        ),
        actions: [
          if (isEditing)
            IconButton(
              icon: const Icon(
                Icons.delete_outline_rounded,
                color: AppTheme.danger,
                size: 22,
              ),
              onPressed: () async {
                final confirm = await showDialog<bool>(
                  context: context,
                  builder: (dialogContext) => AlertDialog(
                    backgroundColor: AppTheme.cardBg,
                    title: const Text(
                      'Eliminar gasto',
                      style: TextStyle(color: AppTheme.textPrimary),
                    ),
                    content: const Text(
                      '¿Seguro que quieres eliminar este gasto?',
                      style: TextStyle(color: AppTheme.textSecondary),
                    ),
                    actions: [
                      TextButton(
                        onPressed: () => Navigator.pop(dialogContext, false),
                        child: const Text(
                          'Cancelar',
                          style: TextStyle(color: AppTheme.textSecondary),
                        ),
                      ),
                      TextButton(
                        onPressed: () => Navigator.pop(dialogContext, true),
                        child: const Text(
                          'Eliminar',
                          style: TextStyle(color: AppTheme.danger),
                        ),
                      ),
                    ],
                  ),
                );
                if (confirm != true || !context.mounted) return;
                final provider = context.read<AppProvider>();
                final navigator = Navigator.of(context);
                try {
                  await provider.deleteExpense(widget.existing!);
                } catch (e) {
                  debugPrint('No se pudo eliminar el gasto: $e');
                  if (context.mounted) _showSaveError(context, e);
                  return;
                }
                navigator.pop();
              },
            ),
        ],
      ),
      body: Form(
        key: _formKey,
        child: ListView(
          padding: const EdgeInsets.fromLTRB(20, 8, 20, 120),
          children: [
            // ── 0. Importe ────────────────────────────────────────────────
            _entrance(
              0,
              AnimatedBuilder(
                animation: _shakeAnim,
                builder: (_, child) {
                  final dx = math.sin(_shakeAnim.value * math.pi * 7) * 10;
                  return Transform.translate(
                    offset: Offset(dx, 0),
                    child: child,
                  );
                },
                child: AnimatedContainer(
                  duration: const Duration(milliseconds: 300),
                  curve: Curves.easeOut,
                  padding: const EdgeInsets.symmetric(
                    vertical: 32,
                    horizontal: 24,
                  ),
                  decoration: BoxDecoration(
                    color: cat.color.withValues(alpha: 0.08),
                    borderRadius: BorderRadius.circular(24),
                    border: Border.all(
                      color: cat.color.withValues(alpha: 0.2),
                      width: 1,
                    ),
                  ),
                  child: Column(
                    children: [
                      // Icono + nombre animado al cambiar categoría
                      AnimatedSwitcher(
                        duration: const Duration(milliseconds: 280),
                        transitionBuilder: (child, anim) => FadeTransition(
                          opacity: anim,
                          child: SlideTransition(
                            position: Tween<Offset>(
                              begin: const Offset(0, -0.4),
                              end: Offset.zero,
                            ).animate(anim),
                            child: child,
                          ),
                        ),
                        child: Row(
                          key: ValueKey(cat.id),
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            Container(
                              padding: const EdgeInsets.all(6),
                              decoration: BoxDecoration(
                                color: cat.color.withValues(alpha: 0.15),
                                borderRadius: BorderRadius.circular(10),
                              ),
                              child: Icon(cat.icon, color: cat.color, size: 16),
                            ),
                            const SizedBox(width: 8),
                            Text(
                              cat.name,
                              style: TextStyle(
                                color: cat.color.withValues(alpha: 0.9),
                                fontWeight: FontWeight.w600,
                                fontSize: 13,
                              ),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: 20),
                      Row(
                        mainAxisAlignment: MainAxisAlignment.center,
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Padding(
                            padding: const EdgeInsets.only(top: 10),
                            child: AnimatedDefaultTextStyle(
                              duration: const Duration(milliseconds: 300),
                              style: TextStyle(
                                fontSize: 28,
                                fontWeight: FontWeight.bold,
                                color: cat.color,
                              ),
                              child: const Text('\$'),
                            ),
                          ),
                          const SizedBox(width: 4),
                          SizedBox(
                            width: 170,
                            child: TextFormField(
                              controller: _amountController,
                              keyboardType:
                                  const TextInputType.numberWithOptions(
                                    decimal: true,
                                  ),
                              inputFormatters: [
                                FilteringTextInputFormatter.allow(
                                  RegExp(r'^\d*[,.]?\d{0,2}'),
                                ),
                              ],
                              textAlign: TextAlign.center,
                              style: TextStyle(
                                fontSize: 44,
                                fontWeight: FontWeight.bold,
                                color: cat.color,
                                letterSpacing: -1,
                              ),
                              decoration: InputDecoration(
                                border: InputBorder.none,
                                enabledBorder: InputBorder.none,
                                focusedBorder: InputBorder.none,
                                filled: false,
                                hintText: '0.00',
                                hintStyle: TextStyle(
                                  fontSize: 44,
                                  color: cat.color.withValues(alpha: 0.25),
                                  letterSpacing: -1,
                                ),
                              ),
                              validator: (v) {
                                if (v == null || v.isEmpty) {
                                  return 'Introduce un importe';
                                }
                                final n = double.tryParse(
                                  v.replaceAll(',', '.'),
                                );
                                if (n == null || n <= 0) {
                                  return 'Importe inválido';
                                }
                                return null;
                              },
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              ),
            ),

            const SizedBox(height: 28),

            // ── 1. Categoría ──────────────────────────────────────────────
            _entrance(
              1,
              Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const SectionLabel('CATEGORÍA'),
                  const SizedBox(height: 12),
                  GridView.builder(
                    shrinkWrap: true,
                    physics: const NeverScrollableScrollPhysics(),
                    gridDelegate:
                        const SliverGridDelegateWithFixedCrossAxisCount(
                          crossAxisCount: 4,
                          mainAxisSpacing: 10,
                          crossAxisSpacing: 10,
                          childAspectRatio: 1,
                        ),
                    itemCount: Category.defaults.length,
                    itemBuilder: (_, i) {
                      final c = Category.defaults[i];
                      final selected = c.id == _selectedCategoryId;
                      return Pressable(
                        scaleTo: 0.87,
                        haptic: false,
                        onTap: () => _selectCategory(c.id),
                        child: AnimatedContainer(
                          duration: const Duration(milliseconds: 250),
                          curve: Curves.easeOut,
                          decoration: BoxDecoration(
                            color: selected
                                ? c.color.withValues(alpha: 0.18)
                                : AppTheme.cardBg,
                            borderRadius: BorderRadius.circular(16),
                            border: Border.all(
                              color: selected
                                  ? c.color.withValues(alpha: 0.6)
                                  : AppTheme.border,
                              width: selected ? 1.5 : 1,
                            ),
                            boxShadow: selected
                                ? [
                                    BoxShadow(
                                      color: c.color.withValues(alpha: 0.25),
                                      blurRadius: 10,
                                      offset: const Offset(0, 4),
                                    ),
                                  ]
                                : [],
                          ),
                          child: Column(
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: [
                              AnimatedScale(
                                scale: selected ? 1.2 : 1.0,
                                duration: const Duration(milliseconds: 220),
                                curve: Curves.easeOutBack,
                                child: Icon(
                                  c.icon,
                                  color: selected
                                      ? c.color
                                      : AppTheme.textSecondary,
                                  size: 24,
                                ),
                              ),
                              const SizedBox(height: 6),
                              AnimatedDefaultTextStyle(
                                duration: const Duration(milliseconds: 200),
                                style: TextStyle(
                                  fontSize: 10,
                                  color: selected
                                      ? c.color
                                      : AppTheme.textSecondary,
                                  fontWeight: selected
                                      ? FontWeight.bold
                                      : FontWeight.normal,
                                ),
                                child: Text(
                                  c.name,
                                  textAlign: TextAlign.center,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                ),
                              ),
                            ],
                          ),
                        ),
                      );
                    },
                  ),
                ],
              ),
            ),

            const SizedBox(height: 24),

            // ── 2. Descripción ────────────────────────────────────────────
            _entrance(
              2,
              Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const SectionLabel('DESCRIPCIÓN'),
                  const SizedBox(height: 10),
                  Container(
                    decoration: BoxDecoration(
                      color: AppTheme.cardBg,
                      borderRadius: BorderRadius.circular(16),
                      border: Border.all(color: AppTheme.border),
                    ),
                    child: TextFormField(
                      controller: _descController,
                      style: const TextStyle(
                        color: AppTheme.textPrimary,
                        fontSize: 15,
                      ),
                      decoration: InputDecoration(
                        hintText: 'ej. Supermercado, gasolina...',
                        hintStyle: TextStyle(
                          color: AppTheme.textSecondary.withValues(alpha: 0.5),
                          fontSize: 14,
                        ),
                        prefixIcon: Icon(
                          Icons.notes_rounded,
                          color: AppTheme.textSecondary.withValues(alpha: 0.6),
                          size: 20,
                        ),
                        border: InputBorder.none,
                        contentPadding: const EdgeInsets.symmetric(
                          horizontal: 16,
                          vertical: 14,
                        ),
                      ),
                      maxLines: 1,
                    ),
                  ),
                ],
              ),
            ),

            const SizedBox(height: 24),

            // ── Método de pago ────────────────────────────────────────────
            _entrance(
              3,
              Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const SectionLabel('MÉTODO DE PAGO'),
                  const SizedBox(height: 10),
                  Row(
                    children: [
                      for (final method in PaymentMethod.values) ...[
                        Expanded(
                          child: _MethodChip(
                            key: Key('expense-method-${method.name}'),
                            icon: method.icon,
                            label: method.label,
                            color: method.color,
                            selected: !_onCredit && _paymentMethod == method,
                            onTap: _isInterest
                                ? null
                                : () => _selectMethod(method),
                          ),
                        ),
                        const SizedBox(width: 10),
                      ],
                      if (!_isInterest)
                        Expanded(
                          child: _MethodChip(
                            key: const Key('expense-method-credit'),
                            icon: Icons.handshake_rounded,
                            label: 'Lo debo',
                            color: AppTheme.danger,
                            selected: _onCredit,
                            onTap:
                                _wasOnCredit &&
                                    widget.existing!.debtId != null &&
                                    (context
                                            .read<AppProvider>()
                                            .debtById(widget.existing!.debtId!)
                                            ?.payments
                                            .isNotEmpty ??
                                        false)
                                ? null
                                : _toggleCredit,
                          ),
                        ),
                    ],
                  ),
                  if (_isInterest)
                    const Padding(
                      padding: EdgeInsets.only(top: 10),
                      child: Text(
                        'Son intereses de un abono: se cambian deshaciendo '
                        'el abono desde la deuda.',
                        style: TextStyle(
                          color: AppTheme.textSecondary,
                          fontSize: 12,
                        ),
                      ),
                    ),
                  AnimatedSize(
                    duration: Motion.medium,
                    curve: Motion.enter,
                    alignment: Alignment.topCenter,
                    child: !_onCredit
                        ? const SizedBox(width: double.infinity)
                        : _wasOnCredit
                        ? const Padding(
                            padding: EdgeInsets.only(top: 12),
                            child: Text(
                              'Es un gasto que debes. A quién, la fecha '
                              'máxima y los abonos se manejan en Deudas.',
                              style: TextStyle(
                                color: AppTheme.textSecondary,
                                fontSize: 12,
                              ),
                            ),
                          )
                        : Padding(
                            padding: const EdgeInsets.only(top: 18),
                            child: DebtTermsFields(
                              key: _termsKey,
                              value: _terms,
                              installmentError: _installmentError,
                              onChanged: (t) => setState(() => _terms = t),
                            ),
                          ),
                  ),
                ],
              ),
            ),

            const SizedBox(height: 24),

            // ── 3. Fecha ──────────────────────────────────────────────────
            _entrance(
              3,
              Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const SectionLabel('FECHA'),
                  const SizedBox(height: 10),
                  Pressable(
                    haptic: false,
                    scaleTo: 0.97,
                    onTap: _pickDate,
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 16,
                        vertical: 14,
                      ),
                      decoration: BoxDecoration(
                        color: AppTheme.cardBg,
                        borderRadius: BorderRadius.circular(16),
                        border: Border.all(color: AppTheme.border),
                      ),
                      child: Row(
                        children: [
                          Icon(
                            Icons.calendar_today_rounded,
                            color: AppTheme.primary.withValues(alpha: 0.8),
                            size: 18,
                          ),
                          const SizedBox(width: 12),
                          AnimatedSwitcher(
                            duration: const Duration(milliseconds: 250),
                            transitionBuilder: (child, anim) => FadeTransition(
                              opacity: anim,
                              child: SlideTransition(
                                position: Tween<Offset>(
                                  begin: const Offset(0, 0.5),
                                  end: Offset.zero,
                                ).animate(anim),
                                child: child,
                              ),
                            ),
                            child: Text(
                              AppTheme.formatDate(_selectedDate),
                              key: ValueKey(
                                _selectedDate.toIso8601String().substring(
                                  0,
                                  10,
                                ),
                              ),
                              style: const TextStyle(
                                color: AppTheme.textPrimary,
                                fontSize: 15,
                              ),
                            ),
                          ),
                          const Spacer(),
                          Icon(
                            Icons.chevron_right_rounded,
                            color: AppTheme.textSecondary.withValues(
                              alpha: 0.5,
                            ),
                            size: 18,
                          ),
                        ],
                      ),
                    ),
                  ),
                ],
              ),
            ),

            const SizedBox(height: 36),

            // ── 4. Botón guardar ──────────────────────────────────────────
            _entrance(4, const SizedBox.shrink()),
          ],
        ),
      ),
      floatingActionButton: _entrance(
        4,
        FloatingActionButton.extended(
          onPressed: _saving ? null : _save,
          backgroundColor: _saving
              ? cat.color.withValues(alpha: 0.6)
              : cat.color,
          foregroundColor: Colors.white,
          icon: _saving
              ? const SizedBox(
                  width: 20,
                  height: 20,
                  child: CircularProgressIndicator(
                    color: Colors.white,
                    strokeWidth: 2.5,
                  ),
                )
              : Icon(isEditing ? Icons.check_rounded : Icons.add_rounded),
          label: Text(
            isEditing ? 'Guardar cambios' : 'Añadir gasto',
            style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 15),
          ),
        ),
      ),
      floatingActionButtonLocation: FloatingActionButtonLocation.centerFloat,
    );
  }
}

class _MethodChip extends StatelessWidget {
  const _MethodChip({
    super.key,
    required this.icon,
    required this.label,
    required this.color,
    required this.selected,
    required this.onTap,
  });

  final IconData icon;
  final String label;
  final Color color;
  final bool selected;

  /// `null` = no se puede cambiar.
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    return Pressable(
      haptic: false,
      scaleTo: 0.95,
      onTap: onTap,
      child: AnimatedOpacity(
        duration: Motion.fast,
        opacity: onTap == null && !selected ? 0.45 : 1,
        child: AnimatedContainer(
          duration: Motion.medium,
          padding: const EdgeInsets.symmetric(vertical: 14, horizontal: 6),
          decoration: BoxDecoration(
            color: selected ? color.withValues(alpha: 0.15) : AppTheme.cardBg,
            borderRadius: BorderRadius.circular(16),
            border: Border.all(
              color: selected ? color.withValues(alpha: 0.6) : AppTheme.border,
            ),
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(
                icon,
                color: selected ? color : AppTheme.textSecondary,
                size: 18,
              ),
              const SizedBox(height: 4),
              Text(
                label,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  color: selected ? color : AppTheme.textSecondary,
                  fontSize: 13,
                  fontWeight: selected ? FontWeight.bold : FontWeight.normal,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

// ─── Bounce Tap ───────────────────────────────────────────────────────────────
