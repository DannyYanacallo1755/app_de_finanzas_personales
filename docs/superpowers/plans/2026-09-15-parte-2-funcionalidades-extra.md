# Parte 2 — Funcionalidades extra: plan de implementación

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** Añadir método de pago (efectivo/banco), búsqueda y filtros en el historial, gastos fijos que se registran solos y una comparativa entre meses.

**Architecture:** Igual que la Parte 1: modelos y casos de uso puros en `domain/`, repositorios con interfaz en `data/`, un ViewModel (`ChangeNotifier`) por pantalla nueva y tests con repositorios en memoria. Los gastos fijos viven en una colección nueva de Firestore y un `RecurringExpenseGenerator` los convierte en gastos cuando llega su día.

**Tech Stack:** Flutter 3.41.2 (Dart SDK ^3.11), provider 6, cloud_firestore 5, intl, flutter_test.

**Spec:** `docs/superpowers/specs/2026-09-15-finanzas-mejoras-design.md`

**Requisito previo:** la Parte 1 (`docs/superpowers/plans/2026-09-15-parte-1-saldo-y-cierre-de-mes.md`) completa, con `flutter analyze` limpio y `flutter test` en verde.

## Global Constraints

- No añadir dependencias nuevas en `pubspec.yaml`.
- Mantener `provider` + `ChangeNotifier`.
- Colección nueva: `users/local_user/recurring/{id}`. Campos nuevos de `expenses`: `paymentMethod` (`"cash"`/`"bank"`/null) y `recurringId` (string/null), ambos opcionales.
- Textos visibles en español. Importes con `AppTheme.formatCurrency`.
- Imports con `package:contador/...` (salvo imports relativos dentro de `domain/models`).
- Cada tarea termina con `flutter analyze` → `No issues found!`, `flutter test` → `All tests passed!` y un commit.
- Todos los comandos se ejecutan desde la raíz del repo.
- Los tests de widget que muestran pantallas completas fijan un tamaño de teléfono: `tester.view.physicalSize = const Size(1236, 2745); tester.view.devicePixelRatio = 3;` con `addTearDown(tester.view.reset)`.

## Mapa de archivos

```text
lib/
├── main.dart                                              (modificar: repositorio y generador de fijos)
├── data/
│   ├── services/firestore_service.dart                    (modificar: colección recurring)
│   └── repositories/
│       ├── recurring_expense_repository.dart              (crear)
│       └── firestore_recurring_expense_repository.dart    (crear)
├── domain/
│   ├── models/
│   │   ├── expense.dart                                   (modificar: paymentMethod, recurringId, fromMap)
│   │   ├── expense_filter.dart                            (crear)
│   │   ├── month_comparison.dart                          (crear)
│   │   ├── month_summary.dart                             (modificar: spentByMethod)
│   │   ├── payment_method.dart                            (crear)
│   │   └── recurring_expense.dart                         (crear)
│   └── use_cases/
│       ├── month_comparison_service.dart                  (crear)
│       └── recurring_expense_generator.dart               (crear)
└── ui/
    ├── core/
    │   ├── app_provider.dart                              (modificar)
    │   └── widgets/{expense_tile.dart (modificar), payment_method_style.dart (crear)}
    └── features/
        ├── comparison/{view_models,views}/                (crear)
        ├── expenses/views/add_expense_screen.dart         (modificar: método de pago)
        ├── home/views/
        │   ├── home_screen.dart                           (modificar: imports, menú)
        │   └── widgets/
        │       ├── app_drawer.dart                        (modificar: entradas nuevas)
        │       ├── daily_activity.dart, dashboard_tab.dart (modificar: títulos sin desbordar)
        │       ├── expense_filter_sheet.dart              (crear)
        │       ├── hero_section.dart                      (modificar: efectivo/banco, fijos por venir)
        │       └── history_tab.dart                       (reemplazar: búsqueda y filtros)
        ├── month_close/                                   (modificar: fijos del mes siguiente)
        └── recurring/{view_models,views}/                 (crear)
test/  (un archivo de test por unidad; ver cada tarea)
```

---

### Task 1: Método de pago y origen del gasto en el dominio

**Files:**
- Create: `lib/domain/models/payment_method.dart`
- Modify: `lib/domain/models/expense.dart` (reemplazo completo), `lib/domain/models/month_summary.dart` (reemplazo completo), `lib/ui/core/app_provider.dart`
- Test: `test/domain/models/expense_test.dart` (crear), `test/domain/models/month_summary_test.dart`, `test/ui/core/app_provider_test.dart`

**Interfaces:**
- Consumes: `MonthSummary`, `AppProvider` (Parte 1).
- Produces:
  - `enum PaymentMethod { cash, bank }` con `String label` (`'Efectivo'`, `'Banco'`) y `static PaymentMethod? fromName(String?)`
  - `Expense({..., PaymentMethod? paymentMethod, String? recurringId})`, `factory Expense.fromMap(String id, Map<String, dynamic> data)`. `copyWith` conserva ambos campos.
  - `MonthSummary.spentByMethod` (`Map<PaymentMethod, double>`, nuevo parámetro `required` del constructor)
  - `AppProvider.spentByMethod(PaymentMethod) → double`, `AppProvider.remainingByMethod(PaymentMethod) → double` (= `incomeCash`/`incomeBank` − gastado con ese método)

- [ ] **Step 1: Escribir los tests que fallan**

`test/domain/models/expense_test.dart`:

```dart
import 'package:contador/domain/models/expense.dart';
import 'package:contador/domain/models/payment_method.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('Expense', () {
    test('toMap/fromMap keeps payment method and recurring id', () {
      final original = Expense(
        id: 'x',
        amount: 12.5,
        categoryId: 'food',
        description: 'Café',
        date: DateTime(2026, 9, 3, 8, 30),
        paymentMethod: PaymentMethod.cash,
        recurringId: 'r1',
      );

      final restored = Expense.fromMap('x', original.toMap());

      expect(restored.paymentMethod, PaymentMethod.cash);
      expect(restored.recurringId, 'r1');
      expect(restored.date, DateTime(2026, 9, 3, 8, 30));
    });

    test('fromMap reads expenses saved before these fields existed', () {
      final legacy = Expense.fromMap('y', {
        'amount': 3,
        'categoryId': 'food',
        'description': '',
        'date': Expense(
          id: '',
          amount: 0,
          categoryId: '',
          description: '',
          date: DateTime(2026, 1, 1),
        ).toMap()['date'],
      });

      expect(legacy.paymentMethod, isNull);
      expect(legacy.recurringId, isNull);
    });

    test('unknown payment method names are ignored', () {
      expect(PaymentMethod.fromName('crypto'), isNull);
      expect(PaymentMethod.fromName('bank'), PaymentMethod.bank);
    });

    test('copyWith keeps payment method and recurring id', () {
      final expense = Expense(
        id: 'x',
        amount: 10,
        categoryId: 'home',
        description: '',
        date: DateTime(2026, 9, 1),
        paymentMethod: PaymentMethod.bank,
        recurringId: 'r2',
      );

      final copy = expense.copyWith(amount: 20);

      expect(copy.amount, 20);
      expect(copy.paymentMethod, PaymentMethod.bank);
      expect(copy.recurringId, 'r2');
    });
  });
}
```

En `test/domain/models/month_summary_test.dart`, después de `import 'package:contador/domain/models/monthly_budget.dart';` añade:

```dart
import 'package:contador/domain/models/payment_method.dart';
```

y justo después del bloque que termina en `      expect(summary.expenseCount, 3);\n    });`, añade:

```dart

    test('spentByMethod only counts expenses with a method', () {
      Expense paid(String id, double amount, PaymentMethod? method) => Expense(
            id: id,
            amount: amount,
            categoryId: 'food',
            description: '',
            date: DateTime(2026, 8, 1),
            paymentMethod: method,
          );

      final summary = MonthSummary.from(
        monthKey: '2026-08',
        budget: null,
        expenses: [
          paid('a', 10, PaymentMethod.cash),
          paid('b', 5.5, PaymentMethod.cash),
          paid('c', 20, PaymentMethod.bank),
          paid('d', 99, null),
        ],
      );

      expect(summary.spentByMethod,
          {PaymentMethod.cash: 15.5, PaymentMethod.bank: 20});
    });
```

En `test/ui/core/app_provider_test.dart`, después de `import 'package:contador/domain/models/monthly_budget.dart';` añade `import 'package:contador/domain/models/payment_method.dart';`, y al final del archivo reemplaza:

```dart
    expect(app.carryOver, 450);
  });
}
```

por:

```dart
    expect(app.carryOver, 450);
  });

  test('remainingByMethod subtracts what was paid with each method', () async {
    budgets.budgets['2026-09'] = MonthlyBudget(
      monthKey: '2026-09',
      income: 1000,
      incomeCash: 300,
      incomeBank: 700,
      splitIncome: true,
      totalBudget: 0,
    );
    await expenses.add(Expense(
      id: '',
      amount: 50,
      categoryId: 'food',
      description: '',
      date: DateTime(2026, 9, 2),
      paymentMethod: PaymentMethod.cash,
    ));
    await expenses.add(Expense(
      id: '',
      amount: 200,
      categoryId: 'home',
      description: '',
      date: DateTime(2026, 9, 3),
      paymentMethod: PaymentMethod.bank,
    ));

    await start();

    expect(app.remainingByMethod(PaymentMethod.cash), 250);
    expect(app.remainingByMethod(PaymentMethod.bank), 500);
  });
}
```

- [ ] **Step 2: Ejecutar y ver que fallan**

Run: `flutter test test/domain/models test/ui/core/app_provider_test.dart`
Expected: FAIL de compilación (`Target of URI doesn't exist: '.../payment_method.dart'`).

- [ ] **Step 3: Implementar**

`lib/domain/models/payment_method.dart`:

```dart
/// Cómo se pagó un gasto.
enum PaymentMethod {
  cash('Efectivo'),
  bank('Banco');

  const PaymentMethod(this.label);

  final String label;

  static PaymentMethod? fromName(String? name) =>
      name == null ? null : values.asNameMap()[name];
}
```

`lib/domain/models/expense.dart`:

```dart
import 'package:cloud_firestore/cloud_firestore.dart';

import 'payment_method.dart';

class Expense {
  final String id;
  final double amount;
  final String categoryId;
  final String description;
  final DateTime date;
  final PaymentMethod? paymentMethod; // null = sin especificar
  final String? recurringId; // gasto fijo que lo generó

  Expense({
    required this.id,
    required this.amount,
    required this.categoryId,
    required this.description,
    required this.date,
    this.paymentMethod,
    this.recurringId,
  });

  String get monthKey =>
      '${date.year}-${date.month.toString().padLeft(2, '0')}';

  Map<String, dynamic> toMap() => {
        'amount': amount,
        'categoryId': categoryId,
        'description': description,
        'date': Timestamp.fromDate(date),
        'paymentMethod': paymentMethod?.name,
        'recurringId': recurringId,
      };

  factory Expense.fromDoc(DocumentSnapshot doc) =>
      Expense.fromMap(doc.id, doc.data() as Map<String, dynamic>);

  factory Expense.fromMap(String id, Map<String, dynamic> data) {
    return Expense(
      id: id,
      amount: (data['amount'] as num).toDouble(),
      categoryId: data['categoryId'] as String? ?? 'other',
      description: data['description'] as String? ?? '',
      date: (data['date'] as Timestamp).toDate(),
      paymentMethod: PaymentMethod.fromName(data['paymentMethod'] as String?),
      recurringId: data['recurringId'] as String?,
    );
  }

  Expense copyWith({
    String? id,
    double? amount,
    String? categoryId,
    String? description,
    DateTime? date,
  }) {
    return Expense(
      id: id ?? this.id,
      amount: amount ?? this.amount,
      categoryId: categoryId ?? this.categoryId,
      description: description ?? this.description,
      date: date ?? this.date,
      paymentMethod: paymentMethod,
      recurringId: recurringId,
    );
  }
}
```

`lib/domain/models/month_summary.dart`:

```dart
import 'package:contador/domain/models/expense.dart';
import 'package:contador/domain/models/money.dart';
import 'package:contador/domain/models/monthly_budget.dart';
import 'package:contador/domain/models/payment_method.dart';

/// Foto de un mes: saldo arrastrado, ingresos y gastos. Sin I/O.
class MonthSummary {
  const MonthSummary({
    required this.monthKey,
    required this.carryOver,
    required this.baseIncome,
    required this.additionalIncome,
    required this.totalBudget,
    required this.totalSpent,
    required this.spentByCategory,
    required this.spentByMethod,
    required this.expenseCount,
  });

  factory MonthSummary.from({
    required String monthKey,
    required MonthlyBudget? budget,
    required List<Expense> expenses,
  }) {
    final byCategory = <String, double>{};
    final byMethod = <PaymentMethod, double>{};
    var spent = 0.0;
    for (final e in expenses) {
      spent += e.amount;
      byCategory[e.categoryId] = (byCategory[e.categoryId] ?? 0) + e.amount;
      final method = e.paymentMethod;
      if (method != null) {
        byMethod[method] = (byMethod[method] ?? 0) + e.amount;
      }
    }
    return MonthSummary(
      monthKey: monthKey,
      carryOver: budget?.carryOver ?? 0,
      baseIncome: budget?.income ?? 0,
      additionalIncome: budget?.totalAdditionalIncome ?? 0,
      totalBudget: budget?.totalBudget ?? 0,
      totalSpent: Money.round(spent),
      spentByCategory: byCategory.map((k, v) => MapEntry(k, Money.round(v))),
      spentByMethod: byMethod.map((k, v) => MapEntry(k, Money.round(v))),
      expenseCount: expenses.length,
    );
  }

  final String monthKey;
  final double carryOver;
  final double baseIncome;
  final double additionalIncome;
  final double totalBudget;
  final double totalSpent;
  final Map<String, double> spentByCategory;

  /// Gastado por método de pago (solo gastos con método indicado).
  final Map<PaymentMethod, double> spentByMethod;
  final int expenseCount;

  double get totalIncome => baseIncome + additionalIncome;

  /// Dinero con el que se contó en el mes: saldo anterior + ingresos.
  double get available => Money.round(carryOver + totalIncome);

  /// Lo que queda (o falta, si es negativo). Es lo que pasa al mes siguiente.
  double get balance => Money.round(available - totalSpent);

  bool get isOverBudget => totalBudget > 0 && totalSpent > totalBudget;

  /// Categorías de mayor a menor gasto.
  List<MapEntry<String, double>> get topCategories =>
      spentByCategory.entries.toList()
        ..sort((a, b) => b.value.compareTo(a.value));
}
```

En `lib/ui/core/app_provider.dart`, después de `import 'package:contador/domain/models/monthly_budget.dart';` añade `import 'package:contador/domain/models/payment_method.dart';`, y reemplaza `  double get balance => summary.balance;` por:

```dart
  double get balance => summary.balance;

  double spentByMethod(PaymentMethod method) =>
      summary.spentByMethod[method] ?? 0.0;

  /// Lo que queda del ingreso asignado a efectivo o a banco.
  double remainingByMethod(PaymentMethod method) =>
      (method == PaymentMethod.cash ? incomeCash : incomeBank) -
      spentByMethod(method);
```

- [ ] **Step 4: Ejecutar y ver que pasan**

Run: `flutter test`
Expected: `All tests passed!`

Run: `flutter analyze`
Expected: `No issues found!`

- [ ] **Step 5: Commit**

```bash
git add -A lib test
git commit -m "feat: track payment method and recurring origin on expenses"
```

---

### Task 2: Método de pago en el formulario, la lista y el inicio

**Files:**
- Create: `lib/ui/core/widgets/payment_method_style.dart`
- Modify: `lib/ui/features/expenses/views/add_expense_screen.dart`, `lib/ui/core/widgets/expense_tile.dart`, `lib/ui/features/home/views/home_screen.dart`, `lib/ui/features/home/views/widgets/hero_section.dart`
- Test: `test/ui/features/expenses/add_expense_screen_test.dart` (reemplazo completo)

**Interfaces:**
- Consumes: `PaymentMethod`, `Expense.paymentMethod/recurringId`, `AppProvider.remainingByMethod` (Tarea 1).
- Produces: `extension PaymentMethodStyle on PaymentMethod { IconData get icon; Color get color; }` (lo usan las Tareas 4 y 8).

- [ ] **Step 1: Escribir el test de widget que falla**

`test/ui/features/expenses/add_expense_screen_test.dart`:

```dart
import 'package:contador/domain/models/payment_method.dart';
import 'package:contador/domain/use_cases/month_closing_service.dart';
import 'package:contador/ui/core/app_provider.dart';
import 'package:contador/ui/features/expenses/views/add_expense_screen.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:provider/provider.dart';

import '../../../fakes/in_memory_repositories.dart';

void main() {
  group('AddExpenseScreen.defaultDateFor', () {
    test('uses now when viewing the current month', () {
      final now = DateTime(2026, 9, 15, 18, 30);

      expect(AddExpenseScreen.defaultDateFor(DateTime(2026, 9), now), now);
    });

    test('uses the last day of a past month at noon', () {
      expect(
        AddExpenseScreen.defaultDateFor(
            DateTime(2026, 2), DateTime(2026, 9, 15)),
        DateTime(2026, 2, 28, 12),
      );
    });
  });

  testWidgets('saves the selected payment method', (tester) async {
    await initializeDateFormatting('es_ES');
    final budgets = InMemoryBudgetRepository();
    final expenses = InMemoryExpenseRepository();
    final app = AppProvider(
      budgets: budgets,
      expenses: expenses,
      closing: MonthClosingService(budgets: budgets, expenses: expenses),
    );
    addTearDown(app.dispose);

    await tester.pumpWidget(ChangeNotifierProvider<AppProvider>.value(
      value: app,
      child: MaterialApp(
        home: Builder(
          builder: (context) => Scaffold(
            body: TextButton(
              onPressed: () => Navigator.of(context).push(MaterialPageRoute<void>(
                  builder: (_) => const AddExpenseScreen())),
              child: const Text('nuevo'),
            ),
          ),
        ),
      ),
    ));
    await tester.tap(find.text('nuevo'));
    await tester.pumpAndSettle();

    await tester.enterText(find.byType(TextFormField).first, '12.5');
    await tester.scrollUntilVisible(
      find.text('Banco'),
      200,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.tap(find.text('Banco'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Añadir gasto'));
    await tester.pumpAndSettle();

    final saved = expenses.all.single;
    expect(saved.amount, 12.5);
    expect(saved.paymentMethod, PaymentMethod.bank);
  });
}
```

- [ ] **Step 2: Ejecutar y ver que falla**

Run: `flutter test test/ui/features/expenses/add_expense_screen_test.dart`
Expected: FAIL en `saves the selected payment method` (`The finder "Found 0 widgets with text "Banco"` durante `scrollUntilVisible`).

- [ ] **Step 3: Crear el estilo compartido**

`lib/ui/core/widgets/payment_method_style.dart`:

```dart
import 'package:contador/domain/models/payment_method.dart';
import 'package:contador/ui/core/theme/app_theme.dart';
import 'package:flutter/material.dart';

/// Icono y color de cada método de pago en la interfaz.
extension PaymentMethodStyle on PaymentMethod {
  IconData get icon => switch (this) {
        PaymentMethod.cash => Icons.payments_rounded,
        PaymentMethod.bank => Icons.account_balance_rounded,
      };

  Color get color => switch (this) {
        PaymentMethod.cash => AppTheme.cash,
        PaymentMethod.bank => AppTheme.bank,
      };
}
```

- [ ] **Step 4: Selector en `AddExpenseScreen`**

En `lib/ui/features/expenses/views/add_expense_screen.dart`:

Después de `import 'package:contador/domain/models/month_key.dart';` añade `import 'package:contador/domain/models/payment_method.dart';`.
Después de `import 'package:contador/ui/core/theme/app_theme.dart';` añade `import 'package:contador/ui/core/widgets/payment_method_style.dart';`.

Reemplaza `  bool _saving = false;` por:

```dart
  bool _saving = false;
  PaymentMethod? _paymentMethod;
```

Reemplaza `      _selectedCategoryId = e.categoryId;` por:

```dart
      _selectedCategoryId = e.categoryId;
      _paymentMethod = e.paymentMethod;
```

En `_save`, reemplaza:

```dart
      await provider.updateExpense(
        widget.existing!,
        widget.existing!.copyWith(
          amount: amount,
          categoryId: _selectedCategoryId,
          description: _descController.text.trim(),
          date: _selectedDate,
        ),
      );
    } else {
      await provider.addExpense(
        Expense(
          id: '',
          amount: amount,
          categoryId: _selectedCategoryId,
          description: _descController.text.trim(),
          date: _selectedDate,
        ),
      );
```

por (se construye el gasto completo porque `copyWith` no puede dejar el método en `null`):

```dart
      final existing = widget.existing!;
      await provider.updateExpense(
        existing,
        Expense(
          id: existing.id,
          amount: amount,
          categoryId: _selectedCategoryId,
          description: _descController.text.trim(),
          date: _selectedDate,
          paymentMethod: _paymentMethod,
          recurringId: existing.recurringId,
        ),
      );
    } else {
      await provider.addExpense(
        Expense(
          id: '',
          amount: amount,
          categoryId: _selectedCategoryId,
          description: _descController.text.trim(),
          date: _selectedDate,
          paymentMethod: _paymentMethod,
        ),
      );
```

Reemplaza:

```dart
  void _selectCategory(String id) {
    HapticFeedback.selectionClick();
    setState(() => _selectedCategoryId = id);
  }
```

por:

```dart
  void _selectCategory(String id) {
    HapticFeedback.selectionClick();
    setState(() => _selectedCategoryId = id);
  }

  /// Tocar el método ya elegido lo deja sin especificar.
  void _selectMethod(PaymentMethod method) {
    HapticFeedback.selectionClick();
    setState(() =>
        _paymentMethod = _paymentMethod == method ? null : method);
  }
```

Reemplaza `            // ── 3. Fecha` por:

```dart
            // ── Método de pago ────────────────────────────────────────────
            _entrance(
              3,
              Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const _SectionLabel('MÉTODO DE PAGO'),
                  const SizedBox(height: 10),
                  Row(
                    children: [
                      for (final method in PaymentMethod.values) ...[
                        Expanded(
                          child: _MethodChip(
                            method: method,
                            selected: _paymentMethod == method,
                            onTap: () => _selectMethod(method),
                          ),
                        ),
                        if (method != PaymentMethod.values.last)
                          const SizedBox(width: 10),
                      ],
                    ],
                  ),
                ],
              ),
            ),

            const SizedBox(height: 24),

            // ── 3. Fecha
```

Reemplaza `class _SectionLabel extends StatelessWidget {` por:

```dart
class _MethodChip extends StatelessWidget {
  const _MethodChip({
    required this.method,
    required this.selected,
    required this.onTap,
  });

  final PaymentMethod method;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final color = method.color;
    return _BounceTap(
      scaleTo: 0.95,
      onTap: onTap,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 200),
        padding: const EdgeInsets.symmetric(vertical: 14),
        decoration: BoxDecoration(
          color: selected ? color.withValues(alpha: 0.15) : AppTheme.cardBg,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(
              color: selected ? color.withValues(alpha: 0.6) : AppTheme.border),
        ),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(method.icon,
                color: selected ? color : AppTheme.textSecondary, size: 18),
            const SizedBox(width: 8),
            Text(
              method.label,
              style: TextStyle(
                color: selected ? color : AppTheme.textSecondary,
                fontWeight: selected ? FontWeight.bold : FontWeight.normal,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _SectionLabel extends StatelessWidget {
```

- [ ] **Step 5: Mostrar método y "Fijo" en la lista de gastos**

En `lib/ui/core/widgets/expense_tile.dart`, reemplaza la línea:

```dart
                      '${category.name} · ${AppTheme.formatDate(expense.date)}',
```

por:

```dart
                      [
                        category.name,
                        AppTheme.formatDate(expense.date),
                        if (expense.paymentMethod != null)
                          expense.paymentMethod!.label,
                        if (expense.recurringId != null) 'Fijo',
                      ].join(' · '),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
```

- [ ] **Step 6: Mostrar lo que queda de efectivo y banco en el inicio**

En `lib/ui/features/home/views/home_screen.dart`, después de `import 'package:contador/domain/models/expense.dart';` añade:

```dart
import 'package:contador/domain/models/payment_method.dart';
import 'package:contador/ui/core/widgets/payment_method_style.dart';
```

En `lib/ui/features/home/views/widgets/hero_section.dart`, reemplaza `          // ── Sección presupuesto` por:

```dart
          // ── Efectivo / banco ──────────────────────────────────────────
          if (provider.splitIncome) ...[
            const SizedBox(height: 12),
            Row(
              children: [
                for (final method in PaymentMethod.values) ...[
                  Expanded(
                    child: _InfoPill(
                      icon: method.icon,
                      label: '${method.label} · queda',
                      value: AppTheme.formatCurrency(
                          provider.remainingByMethod(method)),
                      color: method.color,
                    ),
                  ),
                  if (method != PaymentMethod.values.last)
                    const SizedBox(width: 8),
                ],
              ],
            ),
          ],

          // ── Sección presupuesto
```

- [ ] **Step 7: Verificar**

Run: `flutter test`
Expected: `All tests passed!`

Run: `flutter analyze`
Expected: `No issues found!`

- [ ] **Step 8: Commit**

```bash
git add -A lib test
git commit -m "feat: choose payment method on expenses and show cash/bank remaining"
```

---

### Task 3: `ExpenseFilter`

**Files:**
- Create: `lib/domain/models/expense_filter.dart`
- Test: `test/domain/models/expense_filter_test.dart`

**Interfaces:**
- Consumes: `Expense`, `Category.findById`, `PaymentMethod`.
- Produces: `const ExpenseFilter({String query = '', Set<String> categoryIds = const {}, double? minAmount, double? maxAmount, PaymentMethod? paymentMethod})`, `static const ExpenseFilter.empty`, `bool isActive`, `int extraCount`, `ExpenseFilter withQuery(String)`, `bool matches(Expense)`, `List<Expense> apply(List<Expense>)`.

- [ ] **Step 1: Escribir el test que falla**

`test/domain/models/expense_filter_test.dart`:

```dart
import 'package:contador/domain/models/expense.dart';
import 'package:contador/domain/models/expense_filter.dart';
import 'package:contador/domain/models/payment_method.dart';
import 'package:flutter_test/flutter_test.dart';

Expense _expense(
  String id,
  double amount, {
  String category = 'food',
  String description = '',
  PaymentMethod? method,
}) =>
    Expense(
      id: id,
      amount: amount,
      categoryId: category,
      description: description,
      date: DateTime(2026, 9, 1),
      paymentMethod: method,
    );

void main() {
  final coffee = _expense('coffee', 3.5,
      description: 'Café', method: PaymentMethod.cash);
  final fuel = _expense('fuel', 40,
      category: 'transport', description: 'Gasolina', method: PaymentMethod.bank);
  final rent = _expense('rent', 500, category: 'home', description: 'Arriendo');
  final all = [coffee, fuel, rent];

  List<String> ids(ExpenseFilter filter) =>
      filter.apply(all).map((e) => e.id).toList();

  test('empty filter keeps everything and is not active', () {
    expect(ids(ExpenseFilter.empty), ['coffee', 'fuel', 'rent']);
    expect(ExpenseFilter.empty.isActive, isFalse);
  });

  test('query ignores case and accents', () {
    expect(ids(const ExpenseFilter(query: 'CAFE')), ['coffee']);
  });

  test('query also matches the category name', () {
    expect(ids(const ExpenseFilter(query: 'hogar')), ['rent']);
  });

  test('filters by categories', () {
    expect(ids(const ExpenseFilter(categoryIds: {'transport', 'home'})),
        ['fuel', 'rent']);
  });

  test('amount range is inclusive', () {
    expect(ids(const ExpenseFilter(minAmount: 3.5, maxAmount: 40)),
        ['coffee', 'fuel']);
  });

  test('filters by payment method', () {
    expect(ids(const ExpenseFilter(paymentMethod: PaymentMethod.bank)),
        ['fuel']);
  });

  test('extraCount counts non-text filters and withQuery keeps them', () {
    const filter = ExpenseFilter(
      categoryIds: {'food'},
      minAmount: 1,
      maxAmount: 10,
      paymentMethod: PaymentMethod.cash,
    );

    final searched = filter.withQuery('café');

    expect(filter.extraCount, 3);
    expect(searched.extraCount, 3);
    expect(searched.isActive, isTrue);
    expect(searched.apply(all).single.id, 'coffee');
  });
}
```

- [ ] **Step 2: Ejecutar y ver que falla**

Run: `flutter test test/domain/models/expense_filter_test.dart`
Expected: FAIL de compilación (`Target of URI doesn't exist`).

- [ ] **Step 3: Implementar**

`lib/domain/models/expense_filter.dart`:

```dart
import 'package:contador/domain/models/category.dart';
import 'package:contador/domain/models/expense.dart';
import 'package:contador/domain/models/payment_method.dart';

/// Criterios de búsqueda del historial. Inmutable.
class ExpenseFilter {
  const ExpenseFilter({
    this.query = '',
    this.categoryIds = const {},
    this.minAmount,
    this.maxAmount,
    this.paymentMethod,
  });

  static const empty = ExpenseFilter();

  /// Texto a buscar en la descripción o el nombre de la categoría.
  final String query;
  final Set<String> categoryIds;
  final double? minAmount;
  final double? maxAmount;
  final PaymentMethod? paymentMethod;

  bool get isActive => query.trim().isNotEmpty || extraCount > 0;

  /// Filtros aplicados además del texto (para el indicador del botón).
  int get extraCount =>
      (categoryIds.isNotEmpty ? 1 : 0) +
      (minAmount != null || maxAmount != null ? 1 : 0) +
      (paymentMethod != null ? 1 : 0);

  ExpenseFilter withQuery(String query) => ExpenseFilter(
        query: query,
        categoryIds: categoryIds,
        minAmount: minAmount,
        maxAmount: maxAmount,
        paymentMethod: paymentMethod,
      );

  bool matches(Expense expense) {
    final text = _normalize(query.trim());
    if (text.isNotEmpty) {
      final category = Category.findById(expense.categoryId);
      if (!_normalize('${expense.description} ${category.name}')
          .contains(text)) {
        return false;
      }
    }
    if (categoryIds.isNotEmpty && !categoryIds.contains(expense.categoryId)) {
      return false;
    }
    if (minAmount != null && expense.amount < minAmount!) return false;
    if (maxAmount != null && expense.amount > maxAmount!) return false;
    if (paymentMethod != null && expense.paymentMethod != paymentMethod) {
      return false;
    }
    return true;
  }

  List<Expense> apply(List<Expense> expenses) =>
      expenses.where(matches).toList();

  static const _accents = {
    'á': 'a',
    'é': 'e',
    'í': 'i',
    'ó': 'o',
    'ú': 'u',
    'ü': 'u',
    'ñ': 'n',
  };

  /// Minúsculas y sin tildes, para que "cafe" encuentre "Café".
  static String _normalize(String text) {
    final buffer = StringBuffer();
    for (final char in text.toLowerCase().split('')) {
      buffer.write(_accents[char] ?? char);
    }
    return buffer.toString();
  }
}
```

- [ ] **Step 4: Ejecutar y ver que pasa**

Run: `flutter test test/domain/models/expense_filter_test.dart`
Expected: `All tests passed!` (7 tests).

- [ ] **Step 5: Commit**

```bash
git add lib/domain/models/expense_filter.dart test/domain/models/expense_filter_test.dart
git commit -m "feat: add expense filter"
```

---

### Task 4: Búsqueda y filtros en el historial (y títulos del inicio que se desbordaban)

El test de esta tarea monta la pantalla de inicio completa en tamaño de teléfono y destapa dos bugs que ya existían, que se corrigen aquí:
- Tres filas de título se desbordan (no tienen `Expanded`) con textos largos o letra grande.
- `_BounceCellState` (celdas del calendario de actividad) crea su `AnimationController` de forma perezosa. Si una celda nunca se toca, `dispose()` lo crea con el widget ya desactivado y lanza `Looking up a deactivated widget's ancestor is unsafe` cada vez que el calendario se desmonta (por ejemplo, al cambiar de mes).

**Files:**
- Modify: `lib/ui/features/home/views/widgets/history_tab.dart` (reemplazo completo), `lib/ui/features/home/views/home_screen.dart`, `lib/ui/features/home/views/widgets/dashboard_tab.dart`, `lib/ui/features/home/views/widgets/daily_activity.dart`
- Create: `lib/ui/features/home/views/widgets/expense_filter_sheet.dart`
- Test: `test/ui/features/home/history_search_test.dart`

**Interfaces:**
- Consumes: `ExpenseFilter` (Tarea 3), `PaymentMethodStyle` (Tarea 2).
- Produces: clave `Key('history-filters')` (botón de filtros) y `Key('filters-apply')` (aplicar).

- [ ] **Step 1: Escribir el test de widget que falla**

`test/ui/features/home/history_search_test.dart`:

```dart
import 'package:contador/data/repositories/budget_repository.dart';
import 'package:contador/data/repositories/expense_repository.dart';
import 'package:contador/domain/models/expense.dart';
import 'package:contador/domain/models/month_key.dart';
import 'package:contador/domain/models/monthly_budget.dart';
import 'package:contador/domain/use_cases/month_closing_service.dart';
import 'package:contador/ui/core/app_provider.dart';
import 'package:contador/ui/features/home/views/home_screen.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:provider/provider.dart';

import '../../../fakes/in_memory_repositories.dart';

void main() {
  setUpAll(() => initializeDateFormatting('es_ES'));

  testWidgets('history search and filters narrow the list', (tester) async {
    tester.view.physicalSize = const Size(1236, 2745);
    tester.view.devicePixelRatio = 3;
    addTearDown(tester.view.reset);

    final now = DateTime.now();
    final budgets = InMemoryBudgetRepository();
    final expenses = InMemoryExpenseRepository();
    budgets.budgets[MonthKey.of(now)] = MonthlyBudget(
        monthKey: MonthKey.of(now), income: 1000, totalBudget: 0);
    await expenses.add(Expense(
      id: '',
      amount: 3.5,
      categoryId: 'food',
      description: 'Café',
      date: DateTime(now.year, now.month, 1, 9),
    ));
    await expenses.add(Expense(
      id: '',
      amount: 40,
      categoryId: 'transport',
      description: 'Gasolina',
      date: DateTime(now.year, now.month, 1, 18),
    ));
    final app = AppProvider(
      budgets: budgets,
      expenses: expenses,
      closing: MonthClosingService(budgets: budgets, expenses: expenses),
    );
    addTearDown(app.dispose);
    await app.init();

    await tester.pumpWidget(MultiProvider(
      providers: [
        Provider<BudgetRepository>.value(value: budgets),
        Provider<ExpenseRepository>.value(value: expenses),
        ChangeNotifierProvider<AppProvider>.value(value: app),
      ],
      child: const MaterialApp(home: HomeScreen()),
    ));
    await tester.pumpAndSettle();

    await tester.tap(find.byIcon(Icons.menu_rounded));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Historial'));
    await tester.pumpAndSettle();

    await tester.enterText(find.byType(TextField), 'cafe');
    await tester.pumpAndSettle();
    expect(find.text('Café'), findsOneWidget);
    expect(find.text('Gasolina'), findsNothing);
    expect(find.textContaining('1 de 2 gastos'), findsOneWidget);

    await tester.tap(find.byKey(const Key('history-filters')));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Transporte'));
    await tester.tap(find.byKey(const Key('filters-apply')));
    await tester.pumpAndSettle();
    expect(find.text('Ningún gasto coincide'), findsOneWidget);

    await tester.tap(find.text('Limpiar filtros'));
    await tester.pumpAndSettle();
    expect(find.text('Café'), findsOneWidget);
    expect(find.text('Gasolina'), findsOneWidget);
  });
}
```

- [ ] **Step 2: Ejecutar y ver que falla**

Run: `flutter test test/ui/features/home/history_search_test.dart`
Expected: FAIL: `A RenderFlex overflowed` en `dashboard_tab.dart` y `daily_activity.dart`, y `Found 0 widgets with type "TextField"`.

- [ ] **Step 3: Arreglar los títulos que se desbordan**

En `lib/ui/features/home/views/widgets/dashboard_tab.dart`, reemplaza:

```dart
                      const Text('Gastos del mes',
                          style: TextStyle(color: AppTheme.textPrimary, fontSize: 17, fontWeight: FontWeight.bold)),
```

por:

```dart
                      const Expanded(
                        child: Text('Gastos del mes',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(color: AppTheme.textPrimary, fontSize: 17, fontWeight: FontWeight.bold)),
                      ),
```

y:

```dart
                    const Text('Gastos recientes',
                        style: TextStyle(
                            color: AppTheme.textPrimary,
                            fontSize: 17,
                            fontWeight: FontWeight.bold)),
```

por:

```dart
                    const Expanded(
                      child: Text('Gastos recientes',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                              color: AppTheme.textPrimary,
                              fontSize: 17,
                              fontWeight: FontWeight.bold)),
                    ),
```

En `lib/ui/features/home/views/widgets/daily_activity.dart`, reemplaza:

```dart
              const Text('Actividad del mes',
                  style: TextStyle(
                      color: AppTheme.textPrimary,
                      fontSize: 17,
                      fontWeight: FontWeight.bold)),
```

por:

```dart
              const Expanded(
                child: Text('Actividad del mes',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                        color: AppTheme.textPrimary,
                        fontSize: 17,
                        fontWeight: FontWeight.bold)),
              ),
```

En el mismo archivo (`daily_activity.dart`), dentro de `_BounceCellState`, reemplaza:

```dart
  late final AnimationController _ctrl = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 110),
  );
  late final Animation<double> _scale = Tween<double>(begin: 1.0, end: 0.72)
      .chain(CurveTween(curve: Curves.easeOut))
      .animate(_ctrl);
```

por:

```dart
  late final AnimationController _ctrl;
  late final Animation<double> _scale;

  @override
  void initState() {
    super.initState();
    // Se crea aquí y no de forma perezosa: si la celda nunca se toca,
    // dispose() crearía el controlador con el widget ya desactivado.
    _ctrl = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 110),
    );
    _scale = Tween<double>(begin: 1.0, end: 0.72)
        .chain(CurveTween(curve: Curves.easeOut))
        .animate(_ctrl);
  }
```

- [ ] **Step 4: Registrar imports y la parte nueva**

En `lib/ui/features/home/views/home_screen.dart`, después de `import 'package:contador/domain/models/expense.dart';` añade `import 'package:contador/domain/models/expense_filter.dart';`, y después de `part 'widgets/dashboard_tab.dart';` añade `part 'widgets/expense_filter_sheet.dart';`.

- [ ] **Step 5: Crear la hoja de filtros**

`lib/ui/features/home/views/widgets/expense_filter_sheet.dart`:

```dart
part of '../home_screen.dart';

/// Filtros avanzados del historial: categorías, rango de monto y método de pago.
class _ExpenseFilterSheet extends StatefulWidget {
  const _ExpenseFilterSheet({required this.initial});

  final ExpenseFilter initial;

  static Future<ExpenseFilter?> show(
      BuildContext context, ExpenseFilter initial) {
    return showModalBottomSheet<ExpenseFilter>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      backgroundColor: AppTheme.cardBg,
      shape: const RoundedRectangleBorder(
          borderRadius: BorderRadius.vertical(top: Radius.circular(28))),
      builder: (_) => _ExpenseFilterSheet(initial: initial),
    );
  }

  @override
  State<_ExpenseFilterSheet> createState() => _ExpenseFilterSheetState();
}

class _ExpenseFilterSheetState extends State<_ExpenseFilterSheet> {
  late final Set<String> _categories = {...widget.initial.categoryIds};
  late final TextEditingController _min =
      TextEditingController(text: _format(widget.initial.minAmount));
  late final TextEditingController _max =
      TextEditingController(text: _format(widget.initial.maxAmount));
  late PaymentMethod? _method = widget.initial.paymentMethod;

  static String _format(double? value) =>
      value == null ? '' : value.toStringAsFixed(2);

  static double? _parse(String text) =>
      double.tryParse(text.trim().replaceAll(',', '.'));

  @override
  void dispose() {
    _min.dispose();
    _max.dispose();
    super.dispose();
  }

  void _toggleCategory(String id, bool selected) {
    setState(() {
      if (selected) {
        _categories.add(id);
      } else {
        _categories.remove(id);
      }
    });
  }

  void _apply() {
    Navigator.of(context).pop(ExpenseFilter(
      query: widget.initial.query,
      categoryIds: {..._categories},
      minAmount: _parse(_min.text),
      maxAmount: _parse(_max.text),
      paymentMethod: _method,
    ));
  }

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding:
          EdgeInsets.only(bottom: MediaQuery.viewInsetsOf(context).bottom),
      child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(24, 20, 24, 20),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text('Filtrar gastos',
                style: TextStyle(
                    color: AppTheme.textPrimary,
                    fontSize: 18,
                    fontWeight: FontWeight.bold)),
            const SizedBox(height: 20),
            const _FilterLabel('CATEGORÍAS'),
            const SizedBox(height: 10),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                for (final cat in Category.defaults)
                  FilterChip(
                    avatar: Icon(cat.icon, size: 16, color: cat.color),
                    label: Text(cat.name),
                    selected: _categories.contains(cat.id),
                    onSelected: (selected) => _toggleCategory(cat.id, selected),
                    showCheckmark: false,
                    selectedColor: cat.color.withValues(alpha: 0.25),
                    backgroundColor: AppTheme.background,
                    labelStyle: const TextStyle(
                        color: AppTheme.textPrimary, fontSize: 12),
                  ),
              ],
            ),
            const SizedBox(height: 20),
            const _FilterLabel('MONTO'),
            const SizedBox(height: 10),
            Row(
              children: [
                Expanded(
                  child: TextField(
                    controller: _min,
                    keyboardType:
                        const TextInputType.numberWithOptions(decimal: true),
                    decoration: const InputDecoration(
                        labelText: 'Mínimo', prefixText: r'$ '),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: TextField(
                    controller: _max,
                    keyboardType:
                        const TextInputType.numberWithOptions(decimal: true),
                    decoration: const InputDecoration(
                        labelText: 'Máximo', prefixText: r'$ '),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 20),
            const _FilterLabel('MÉTODO DE PAGO'),
            const SizedBox(height: 10),
            Wrap(
              spacing: 8,
              children: [
                ChoiceChip(
                  label: const Text('Todos'),
                  selected: _method == null,
                  onSelected: (_) => setState(() => _method = null),
                ),
                for (final method in PaymentMethod.values)
                  ChoiceChip(
                    avatar: Icon(method.icon, size: 16, color: method.color),
                    label: Text(method.label),
                    selected: _method == method,
                    onSelected: (_) => setState(() => _method = method),
                  ),
              ],
            ),
            const SizedBox(height: 24),
            Row(
              children: [
                TextButton(
                  onPressed: () => Navigator.of(context)
                      .pop(ExpenseFilter(query: widget.initial.query)),
                  child: const Text('Limpiar',
                      style: TextStyle(color: AppTheme.textSecondary)),
                ),
                const Spacer(),
                ElevatedButton(
                  key: const Key('filters-apply'),
                  onPressed: _apply,
                  style: ElevatedButton.styleFrom(
                      padding: const EdgeInsets.symmetric(
                          horizontal: 28, vertical: 14)),
                  child: const Text('Aplicar'),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

class _FilterLabel extends StatelessWidget {
  const _FilterLabel(this.text);

  final String text;

  @override
  Widget build(BuildContext context) {
    return Text(
      text,
      style: const TextStyle(
        color: AppTheme.textSecondary,
        fontSize: 11,
        fontWeight: FontWeight.w700,
        letterSpacing: 1.4,
      ),
    );
  }
}
```

- [ ] **Step 6: Reemplazar la pestaña de historial**

`lib/ui/features/home/views/widgets/history_tab.dart`:

```dart
part of '../home_screen.dart';

// ─── History Tab ──────────────────────────────────────────────────────────────

class _HistoryTab extends StatefulWidget {
  final VoidCallback onBack;
  const _HistoryTab({required this.onBack});

  @override
  State<_HistoryTab> createState() => _HistoryTabState();
}

class _HistoryTabState extends State<_HistoryTab> {
  final _searchController = TextEditingController();
  ExpenseFilter _filter = ExpenseFilter.empty;

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  void _setQuery(String query) =>
      setState(() => _filter = _filter.withQuery(query));

  Future<void> _openFilters() async {
    final result = await _ExpenseFilterSheet.show(context, _filter);
    if (result != null) setState(() => _filter = result);
  }

  void _clearFilters() {
    _searchController.clear();
    setState(() => _filter = ExpenseFilter.empty);
  }

  @override
  Widget build(BuildContext context) {
    final p = context.watch<AppProvider>();
    final visible = _filter.apply(p.expenses);
    final visibleTotal = visible.fold(0.0, (s, e) => s + e.amount);

    final Map<String, List<Expense>> grouped = {};
    for (final e in visible) {
      grouped.putIfAbsent(AppTheme.formatDate(e.date), () => []).add(e);
    }
    final entries = grouped.entries.toList();

    return CustomScrollView(
      slivers: [
        SliverAppBar(
          pinned: true,
          backgroundColor: AppTheme.background,
          leading: IconButton(
            icon: const Icon(Icons.arrow_back_ios_new_rounded,
                color: AppTheme.textSecondary, size: 18),
            onPressed: widget.onBack,
          ),
          title: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text('Historial',
                  style: TextStyle(
                      color: AppTheme.textPrimary,
                      fontWeight: FontWeight.bold)),
              Text(AppTheme.formatMonth(p.selectedMonth),
                  style: const TextStyle(
                      color: AppTheme.textSecondary, fontSize: 12)),
            ],
          ),
        ),
        SliverToBoxAdapter(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(16, 4, 16, 8),
            child: Row(
              children: [
                Expanded(
                  child: TextField(
                    controller: _searchController,
                    onChanged: _setQuery,
                    style: const TextStyle(color: AppTheme.textPrimary),
                    decoration: InputDecoration(
                      hintText: 'Buscar gasto o categoría',
                      prefixIcon: const Icon(Icons.search_rounded,
                          color: AppTheme.textSecondary),
                      suffixIcon: _filter.query.isEmpty
                          ? null
                          : IconButton(
                              icon: const Icon(Icons.close_rounded,
                                  color: AppTheme.textSecondary),
                              onPressed: () {
                                _searchController.clear();
                                _setQuery('');
                              },
                            ),
                      isDense: true,
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                Badge(
                  isLabelVisible: _filter.extraCount > 0,
                  label: Text('${_filter.extraCount}'),
                  backgroundColor: AppTheme.primary,
                  child: IconButton.filledTonal(
                    key: const Key('history-filters'),
                    tooltip: 'Filtros',
                    onPressed: _openFilters,
                    icon: const Icon(Icons.tune_rounded),
                  ),
                ),
              ],
            ),
          ),
        ),
        if (p.loading)
          const SliverFillRemaining(
              child: Center(
                  child:
                      CircularProgressIndicator(color: AppTheme.primary)))
        else if (p.expenses.isEmpty)
          const SliverFillRemaining(
            child: Center(
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Icon(Icons.receipt_long_rounded,
                      size: 64, color: AppTheme.surface),
                  SizedBox(height: 16),
                  Text('Sin gastos este mes',
                      style: TextStyle(
                          color: AppTheme.textSecondary, fontSize: 16)),
                ],
              ),
            ),
          )
        else if (visible.isEmpty)
          SliverFillRemaining(
            hasScrollBody: false,
            child: Center(
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  const Icon(Icons.search_off_rounded,
                      size: 56, color: AppTheme.surface),
                  const SizedBox(height: 12),
                  const Text('Ningún gasto coincide',
                      style: TextStyle(
                          color: AppTheme.textSecondary, fontSize: 15)),
                  TextButton(
                    onPressed: _clearFilters,
                    child: const Text('Limpiar filtros',
                        style: TextStyle(color: AppTheme.primary)),
                  ),
                ],
              ),
            ),
          )
        else ...[
          if (_filter.isActive)
            SliverToBoxAdapter(
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 20),
                child: Text(
                  '${visible.length} de ${p.expenses.length} gastos · '
                  '${AppTheme.formatCurrency(visibleTotal)}',
                  style: const TextStyle(
                      color: AppTheme.textSecondary, fontSize: 12),
                ),
              ),
            ),
          SliverList(
            delegate: SliverChildBuilderDelegate(
              (context, i) {
                final entry = entries[i];
                final dayTotal = entry.value.fold(0.0, (s, e) => s + e.amount);

                return Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Padding(
                      padding: const EdgeInsets.fromLTRB(20, 20, 20, 8),
                      child: Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Text(entry.key,
                              style: const TextStyle(
                                  color: AppTheme.textSecondary,
                                  fontWeight: FontWeight.w600,
                                  fontSize: 13)),
                          Text('-${AppTheme.formatCurrency(dayTotal)}',
                              style: const TextStyle(
                                  color: AppTheme.danger,
                                  fontWeight: FontWeight.bold,
                                  fontSize: 13)),
                        ],
                      ),
                    ),
                    Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 16),
                      child: Column(
                        children: entry.value
                            .map((e) => ExpenseTile(
                                  expense: e,
                                  onTap: () => Navigator.push(
                                    context,
                                    MaterialPageRoute(
                                        builder: (_) =>
                                            AddExpenseScreen(existing: e)),
                                  ),
                                  onDelete: () => p.deleteExpense(e),
                                ))
                            .toList(),
                      ),
                    ),
                  ],
                );
              },
              childCount: entries.length,
            ),
          ),
        ],
        const SliverToBoxAdapter(child: SizedBox(height: 100)),
      ],
    );
  }
}
```

- [ ] **Step 7: Verificar**

Run: `flutter test`
Expected: `All tests passed!`

Run: `flutter analyze`
Expected: `No issues found!`

- [ ] **Step 8: Commit**

```bash
git add -A lib test
git commit -m "feat: search and filter the expense history"
```

---

### Task 5: Modelo y repositorio de gastos fijos

**Files:**
- Create: `lib/domain/models/recurring_expense.dart`, `lib/data/repositories/recurring_expense_repository.dart`, `lib/data/repositories/firestore_recurring_expense_repository.dart`
- Modify: `lib/data/services/firestore_service.dart`, `test/fakes/in_memory_repositories.dart`
- Test: `test/domain/models/recurring_expense_test.dart`

**Interfaces:**
- Consumes: `MonthKey`, `PaymentMethod`.
- Produces:
  - `typedef RecurringDraft = ({double amount, String categoryId, String description, int dayOfMonth, PaymentMethod? paymentMethod})`
  - `const RecurringExpense({required String id, required double amount, required String categoryId, required String description, required int dayOfMonth, PaymentMethod? paymentMethod, bool active = true, String? startMonth, String? lastGeneratedMonth})`
  - `RecurringExpense.fromDraft(RecurringDraft, {String id = '', bool active = true, String? startMonth, String? lastGeneratedMonth})`, `RecurringExpense.fromMap(String id, Map)`, `toMap()`, `copyWith({String? id, bool? active, String? lastGeneratedMonth})`, `RecurringDraft get draft`
  - `static String firstMonthFor(int dayOfMonth, DateTime today)`, `bool appliesTo(String monthKey)`, `bool isGeneratedFor(String monthKey)`, `DateTime dateIn(String monthKey)` (a las 9:00)
  - `abstract class RecurringExpenseRepository { Stream<List<RecurringExpense>> watchAll(); Future<List<RecurringExpense>> getAll(); Future<void> save(RecurringExpense item); Future<void> delete(String id); }` (ordenados por `dayOfMonth`; `save` crea si el id está vacío)
  - `FirestoreService.recurring` (colección `recurring`)
  - Fake: `InMemoryRecurringExpenseRepository` con `Map<String, RecurringExpense> items` (ids `r0`, `r1`… al crear)

- [ ] **Step 1: Escribir el test que falla**

`test/domain/models/recurring_expense_test.dart`:

```dart
import 'package:contador/domain/models/payment_method.dart';
import 'package:contador/domain/models/recurring_expense.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  const rent = RecurringExpense(
    id: 'r1',
    amount: 500,
    categoryId: 'home',
    description: 'Arriendo',
    dayOfMonth: 31,
    paymentMethod: PaymentMethod.bank,
    startMonth: '2026-09',
    lastGeneratedMonth: '2026-09',
  );

  group('firstMonthFor', () {
    test('uses this month when the day has not passed', () {
      expect(RecurringExpense.firstMonthFor(20, DateTime(2026, 9, 15)),
          '2026-09');
    });

    test('counts today as not passed', () {
      expect(RecurringExpense.firstMonthFor(15, DateTime(2026, 9, 15)),
          '2026-09');
    });

    test('moves to next month when the day already passed', () {
      expect(RecurringExpense.firstMonthFor(5, DateTime(2026, 12, 15)),
          '2027-01');
    });
  });

  test('toMap/fromMap round trip', () {
    final restored = RecurringExpense.fromMap('r1', rent.toMap());

    expect(restored.amount, 500);
    expect(restored.dayOfMonth, 31);
    expect(restored.paymentMethod, PaymentMethod.bank);
    expect(restored.startMonth, '2026-09');
    expect(restored.lastGeneratedMonth, '2026-09');
    expect(restored.active, isTrue);
  });

  test('appliesTo respects pause and start month', () {
    expect(rent.appliesTo('2026-08'), isFalse);
    expect(rent.appliesTo('2026-10'), isTrue);
    expect(rent.copyWith(active: false).appliesTo('2026-10'), isFalse);
  });

  test('isGeneratedFor compares months', () {
    expect(rent.isGeneratedFor('2026-09'), isTrue);
    expect(rent.isGeneratedFor('2026-10'), isFalse);
  });

  test('dateIn uses the last day in shorter months', () {
    expect(rent.dateIn('2027-02'), DateTime(2027, 2, 28, 9));
    expect(rent.dateIn('2026-10'), DateTime(2026, 10, 31, 9));
  });
}
```

- [ ] **Step 2: Ejecutar y ver que falla**

Run: `flutter test test/domain/models/recurring_expense_test.dart`
Expected: FAIL de compilación (`Target of URI doesn't exist`).

- [ ] **Step 3: Implementar el modelo**

`lib/domain/models/recurring_expense.dart`:

```dart
import 'package:contador/domain/models/month_key.dart';
import 'package:contador/domain/models/payment_method.dart';

/// Datos editables de un gasto fijo (lo que devuelve el formulario).
typedef RecurringDraft = ({
  double amount,
  String categoryId,
  String description,
  int dayOfMonth,
  PaymentMethod? paymentMethod,
});

/// Plantilla de un gasto que se repite cada mes (arriendo, internet…).
class RecurringExpense {
  const RecurringExpense({
    required this.id,
    required this.amount,
    required this.categoryId,
    required this.description,
    required this.dayOfMonth,
    this.paymentMethod,
    this.active = true,
    this.startMonth,
    this.lastGeneratedMonth,
  });

  factory RecurringExpense.fromDraft(
    RecurringDraft draft, {
    String id = '',
    bool active = true,
    String? startMonth,
    String? lastGeneratedMonth,
  }) =>
      RecurringExpense(
        id: id,
        amount: draft.amount,
        categoryId: draft.categoryId,
        description: draft.description,
        dayOfMonth: draft.dayOfMonth,
        paymentMethod: draft.paymentMethod,
        active: active,
        startMonth: startMonth,
        lastGeneratedMonth: lastGeneratedMonth,
      );

  factory RecurringExpense.fromMap(String id, Map<String, dynamic> data) =>
      RecurringExpense(
        id: id,
        amount: (data['amount'] as num?)?.toDouble() ?? 0,
        categoryId: data['categoryId'] as String? ?? 'other',
        description: data['description'] as String? ?? '',
        dayOfMonth: (data['dayOfMonth'] as num?)?.toInt() ?? 1,
        paymentMethod:
            PaymentMethod.fromName(data['paymentMethod'] as String?),
        active: data['active'] as bool? ?? true,
        startMonth: data['startMonth'] as String?,
        lastGeneratedMonth: data['lastGeneratedMonth'] as String?,
      );

  final String id;
  final double amount;
  final String categoryId;
  final String description;

  /// Día del mes (1-31). En meses más cortos se usa el último día.
  final int dayOfMonth;
  final PaymentMethod? paymentMethod;
  final bool active;

  /// Primer mes (`yyyy-MM`) en que aplica.
  final String? startMonth;

  /// Último mes (`yyyy-MM`) en que ya se registró el gasto.
  final String? lastGeneratedMonth;

  /// Primer mes en que se registra un gasto fijo creado en [today]: este mes
  /// si su día aún no pasó; si ya pasó, el siguiente (para no duplicar un
  /// pago que seguramente ya se anotó a mano).
  static String firstMonthFor(int dayOfMonth, DateTime today) {
    final key = MonthKey.of(today);
    return dayOfMonth >= today.day ? key : MonthKey.next(key);
  }

  bool appliesTo(String monthKey) =>
      active && (startMonth == null || startMonth!.compareTo(monthKey) <= 0);

  bool isGeneratedFor(String monthKey) =>
      lastGeneratedMonth != null && lastGeneratedMonth!.compareTo(monthKey) >= 0;

  /// Fecha en que toca en [monthKey].
  DateTime dateIn(String monthKey) {
    final last = MonthKey.lastDay(monthKey);
    return DateTime(last.year, last.month, dayOfMonth.clamp(1, last.day), 9);
  }

  RecurringDraft get draft => (
        amount: amount,
        categoryId: categoryId,
        description: description,
        dayOfMonth: dayOfMonth,
        paymentMethod: paymentMethod,
      );

  Map<String, dynamic> toMap() => {
        'amount': amount,
        'categoryId': categoryId,
        'description': description,
        'dayOfMonth': dayOfMonth,
        'paymentMethod': paymentMethod?.name,
        'active': active,
        'startMonth': startMonth,
        'lastGeneratedMonth': lastGeneratedMonth,
      };

  RecurringExpense copyWith({
    String? id,
    bool? active,
    String? lastGeneratedMonth,
  }) =>
      RecurringExpense(
        id: id ?? this.id,
        amount: amount,
        categoryId: categoryId,
        description: description,
        dayOfMonth: dayOfMonth,
        paymentMethod: paymentMethod,
        active: active ?? this.active,
        startMonth: startMonth,
        lastGeneratedMonth: lastGeneratedMonth ?? this.lastGeneratedMonth,
      );
}
```

- [ ] **Step 4: Ejecutar y ver que pasa**

Run: `flutter test test/domain/models/recurring_expense_test.dart`
Expected: `All tests passed!` (7 tests).

- [ ] **Step 5: Crear la interfaz, la implementación Firestore y el fake**

`lib/data/repositories/recurring_expense_repository.dart`:

```dart
import 'package:contador/domain/models/recurring_expense.dart';

abstract class RecurringExpenseRepository {
  /// Todos los gastos fijos, ordenados por día del mes, en vivo.
  Stream<List<RecurringExpense>> watchAll();

  /// Todos los gastos fijos, ordenados por día del mes, una sola vez.
  Future<List<RecurringExpense>> getAll();

  /// Crea el gasto fijo si su `id` está vacío; si no, lo reemplaza.
  Future<void> save(RecurringExpense item);

  Future<void> delete(String id);
}
```

En `lib/data/services/firestore_service.dart`, después del getter `expenses`, añade:

```dart

  CollectionReference<Map<String, dynamic>> get recurring =>
      _user.collection('recurring');
```

`lib/data/repositories/firestore_recurring_expense_repository.dart`:

```dart
import 'package:contador/data/repositories/recurring_expense_repository.dart';
import 'package:contador/data/services/firestore_service.dart';
import 'package:contador/domain/models/recurring_expense.dart';

class FirestoreRecurringExpenseRepository
    implements RecurringExpenseRepository {
  FirestoreRecurringExpenseRepository(this._service);

  final FirestoreService _service;

  @override
  Stream<List<RecurringExpense>> watchAll() => _service.recurring
      .orderBy('dayOfMonth')
      .snapshots()
      .map((snap) => snap.docs
          .map((doc) => RecurringExpense.fromMap(doc.id, doc.data()))
          .toList());

  @override
  Future<List<RecurringExpense>> getAll() async {
    final snap = await _service.recurring.orderBy('dayOfMonth').get();
    return snap.docs
        .map((doc) => RecurringExpense.fromMap(doc.id, doc.data()))
        .toList();
  }

  @override
  Future<void> save(RecurringExpense item) async {
    if (item.id.isEmpty) {
      await _service.recurring.add(item.toMap());
    } else {
      await _service.recurring.doc(item.id).set(item.toMap());
    }
  }

  @override
  Future<void> delete(String id) => _service.recurring.doc(id).delete();
}
```

En `test/fakes/in_memory_repositories.dart`, después de `import 'package:contador/data/repositories/expense_repository.dart';` añade `import 'package:contador/data/repositories/recurring_expense_repository.dart';`; después de `import 'package:contador/domain/models/monthly_budget.dart';` añade `import 'package:contador/domain/models/recurring_expense.dart';`; y al final del archivo añade:

```dart

class InMemoryRecurringExpenseRepository implements RecurringExpenseRepository {
  final Map<String, RecurringExpense> items = {};
  final StreamController<void> _changes = StreamController<void>.broadcast();
  int _nextId = 0;

  List<RecurringExpense> get _sorted => items.values.toList()
    ..sort((a, b) => a.dayOfMonth.compareTo(b.dayOfMonth));

  @override
  Stream<List<RecurringExpense>> watchAll() {
    late final StreamController<List<RecurringExpense>> controller;
    StreamSubscription<void>? changes;
    controller = StreamController<List<RecurringExpense>>(
      onListen: () {
        controller.add(_sorted);
        changes = _changes.stream.listen((_) => controller.add(_sorted));
      },
      onCancel: () => changes?.cancel(),
    );
    return controller.stream;
  }

  @override
  Future<List<RecurringExpense>> getAll() async => _sorted;

  @override
  Future<void> save(RecurringExpense item) async {
    final id = item.id.isEmpty ? 'r${_nextId++}' : item.id;
    items[id] = item.copyWith(id: id);
    _changes.add(null);
  }

  @override
  Future<void> delete(String id) async {
    items.remove(id);
    _changes.add(null);
  }
}
```

- [ ] **Step 6: Verificar**

Run: `flutter analyze`
Expected: `No issues found!`

Run: `flutter test`
Expected: `All tests passed!`

- [ ] **Step 7: Commit**

```bash
git add -A lib test
git commit -m "feat: add recurring expense model and repository"
```

---

### Task 6: `RecurringExpenseGenerator`

**Files:**
- Create: `lib/domain/use_cases/recurring_expense_generator.dart`
- Test: `test/domain/use_cases/recurring_expense_generator_test.dart`

**Interfaces:**
- Consumes: `RecurringExpenseRepository`, `ExpenseRepository`, `RecurringExpense` (Tarea 5).
- Produces: `RecurringExpenseGenerator({required RecurringExpenseRepository recurring, required ExpenseRepository expenses})` con `Future<List<Expense>> generateDue(String monthKey, DateTime today)` y `Future<List<RecurringExpense>> pending(String monthKey)`.

- [ ] **Step 1: Escribir el test que falla**

`test/domain/use_cases/recurring_expense_generator_test.dart`:

```dart
import 'package:contador/domain/models/payment_method.dart';
import 'package:contador/domain/models/recurring_expense.dart';
import 'package:contador/domain/use_cases/recurring_expense_generator.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../fakes/in_memory_repositories.dart';

RecurringExpense _item({
  String id = 'r1',
  int day = 5,
  bool active = true,
  String? startMonth = '2026-09',
}) =>
    RecurringExpense(
      id: id,
      amount: 500,
      categoryId: 'home',
      description: 'Arriendo',
      dayOfMonth: day,
      paymentMethod: PaymentMethod.bank,
      active: active,
      startMonth: startMonth,
    );

void main() {
  late InMemoryRecurringExpenseRepository recurring;
  late InMemoryExpenseRepository expenses;
  late RecurringExpenseGenerator generator;

  setUp(() {
    recurring = InMemoryRecurringExpenseRepository();
    expenses = InMemoryExpenseRepository();
    generator =
        RecurringExpenseGenerator(recurring: recurring, expenses: expenses);
  });

  test('registers a due recurring expense once per month', () async {
    recurring.items['r1'] = _item();

    final first = await generator.generateDue('2026-09', DateTime(2026, 9, 10));
    final second =
        await generator.generateDue('2026-09', DateTime(2026, 9, 11));

    expect(first, hasLength(1));
    expect(second, isEmpty);
    final saved = expenses.all.single;
    expect(saved.date, DateTime(2026, 9, 5, 9));
    expect(saved.recurringId, 'r1');
    expect(saved.paymentMethod, PaymentMethod.bank);
    expect(recurring.items['r1']!.lastGeneratedMonth, '2026-09');
  });

  test('waits until the day arrives and reports it as pending', () async {
    recurring.items['r1'] = _item(day: 20);

    expect(await generator.generateDue('2026-09', DateTime(2026, 9, 10, 23)),
        isEmpty);
    expect((await generator.pending('2026-09')).single.id, 'r1');
  });

  test('registers on its day at any hour', () async {
    recurring.items['r1'] = _item(day: 10);

    expect(await generator.generateDue('2026-09', DateTime(2026, 9, 10, 0, 5)),
        hasLength(1));
    expect(await generator.pending('2026-09'), isEmpty);
  });

  test('skips paused items and months before the start', () async {
    recurring.items['r1'] = _item(id: 'r1', active: false);
    recurring.items['r2'] = _item(id: 'r2', startMonth: '2026-10');

    expect(await generator.generateDue('2026-09', DateTime(2026, 9, 30)),
        isEmpty);
    expect(await generator.pending('2026-09'), isEmpty);
  });

  test('uses the last day in shorter months', () async {
    recurring.items['r1'] = _item(day: 31, startMonth: null);

    final created =
        await generator.generateDue('2027-02', DateTime(2027, 2, 28));

    expect(created.single.date, DateTime(2027, 2, 28, 9));
  });
}
```

- [ ] **Step 2: Ejecutar y ver que falla**

Run: `flutter test test/domain/use_cases/recurring_expense_generator_test.dart`
Expected: FAIL de compilación (`Target of URI doesn't exist`).

- [ ] **Step 3: Implementar**

`lib/domain/use_cases/recurring_expense_generator.dart`:

```dart
import 'package:contador/data/repositories/expense_repository.dart';
import 'package:contador/data/repositories/recurring_expense_repository.dart';
import 'package:contador/domain/models/expense.dart';
import 'package:contador/domain/models/recurring_expense.dart';

/// Convierte gastos fijos en gastos reales cuando llega su día.
class RecurringExpenseGenerator {
  RecurringExpenseGenerator({
    required RecurringExpenseRepository recurring,
    required ExpenseRepository expenses,
  })  : _recurring = recurring,
        _expenses = expenses;

  final RecurringExpenseRepository _recurring;
  final ExpenseRepository _expenses;

  /// Registra los gastos fijos de [monthKey] cuyo día ya llegó en [today] y
  /// que aún no se registraron ese mes. Devuelve los gastos creados.
  ///
  /// Solo mira [monthKey]: si la app no se abre en todo un mes, los gastos
  /// fijos de ese mes no se crean solos (se pueden añadir desde su cierre).
  Future<List<Expense>> generateDue(String monthKey, DateTime today) async {
    final todayDate = DateTime(today.year, today.month, today.day);
    final created = <Expense>[];
    for (final item in await _recurring.getAll()) {
      if (!item.appliesTo(monthKey) || item.isGeneratedFor(monthKey)) continue;
      final date = item.dateIn(monthKey);
      if (DateTime(date.year, date.month, date.day).isAfter(todayDate)) {
        continue;
      }
      final expense = Expense(
        id: '',
        amount: item.amount,
        categoryId: item.categoryId,
        description: item.description,
        date: date,
        paymentMethod: item.paymentMethod,
        recurringId: item.id,
      );
      await _expenses.add(expense);
      await _recurring.save(item.copyWith(lastGeneratedMonth: monthKey));
      created.add(expense);
    }
    return created;
  }

  /// Gastos fijos de [monthKey] que todavía no se registraron.
  Future<List<RecurringExpense>> pending(String monthKey) async {
    final all = await _recurring.getAll();
    return all
        .where((item) =>
            item.appliesTo(monthKey) && !item.isGeneratedFor(monthKey))
        .toList();
  }
}
```

- [ ] **Step 4: Ejecutar y ver que pasa**

Run: `flutter test test/domain/use_cases/recurring_expense_generator_test.dart`
Expected: `All tests passed!` (5 tests).

- [ ] **Step 5: Commit**

```bash
git add lib/domain/use_cases/recurring_expense_generator.dart test/domain/use_cases/recurring_expense_generator_test.dart
git commit -m "feat: generate recurring expenses when their day arrives"
```

---

### Task 7: Gastos fijos en la app: inicio, cierre de mes y `main.dart`

**Files:**
- Modify: `lib/ui/core/app_provider.dart`, `lib/main.dart` (reemplazo completo), `lib/ui/features/home/views/widgets/hero_section.dart`, `lib/ui/features/month_close/view_models/month_close_view_model.dart`, `lib/ui/features/month_close/views/month_close_sheet.dart`
- Test: `test/ui/core/app_provider_recurring_test.dart` (crear), `test/ui/features/month_close/month_close_view_model_test.dart` (reemplazo completo), `test/ui/features/month_close/month_close_sheet_test.dart`

**Interfaces:**
- Consumes: `RecurringExpenseGenerator` (Tarea 6), `RecurringExpenseRepository` (Tarea 5).
- Produces:
  - `AppProvider({..., RecurringExpenseGenerator? recurring, ...})` (opcional, así los tests de la Parte 1 siguen valiendo)
  - `List<RecurringExpense> AppProvider.pendingRecurring`, `double AppProvider.pendingRecurringTotal` (vacíos fuera del mes actual)
  - `Future<void> AppProvider.refreshRecurring()` (lo usa la Tarea 8)
  - `MonthCloseViewModel({..., required RecurringExpenseRepository recurring, ...})` con `List<RecurringExpense> upcomingRecurring`
  - `main.dart` registra `Provider<RecurringExpenseRepository>`

- [ ] **Step 1: Escribir los tests que fallan**

`test/ui/core/app_provider_recurring_test.dart`:

```dart
import 'package:contador/domain/models/monthly_budget.dart';
import 'package:contador/domain/models/recurring_expense.dart';
import 'package:contador/domain/use_cases/month_closing_service.dart';
import 'package:contador/domain/use_cases/recurring_expense_generator.dart';
import 'package:contador/ui/core/app_provider.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../fakes/in_memory_repositories.dart';

RecurringExpense _item(String id, String description, double amount, int day) =>
    RecurringExpense(
      id: id,
      amount: amount,
      categoryId: 'home',
      description: description,
      dayOfMonth: day,
      startMonth: '2026-09',
    );

void main() {
  late InMemoryBudgetRepository budgets;
  late InMemoryExpenseRepository expenses;
  late InMemoryRecurringExpenseRepository recurring;
  late AppProvider app;

  setUp(() {
    budgets = InMemoryBudgetRepository();
    expenses = InMemoryExpenseRepository();
    recurring = InMemoryRecurringExpenseRepository();
    DateTime clock() => DateTime(2026, 9, 10);
    app = AppProvider(
      budgets: budgets,
      expenses: expenses,
      closing: MonthClosingService(
          budgets: budgets, expenses: expenses, clock: clock),
      recurring:
          RecurringExpenseGenerator(recurring: recurring, expenses: expenses),
      clock: clock,
    );
    budgets.budgets['2026-09'] =
        MonthlyBudget(monthKey: '2026-09', income: 1000, totalBudget: 0);
    recurring.items['r1'] = _item('r1', 'Arriendo', 500, 5);
    recurring.items['r2'] = _item('r2', 'Internet', 30, 20);
  });

  tearDown(() => app.dispose());

  test('init registers due recurring expenses and lists pending ones',
      () async {
    await app.init();
    await pumpEventQueue();

    expect(app.expenses.single.description, 'Arriendo');
    expect(app.balance, 500);
    expect(app.pendingRecurring.single.description, 'Internet');
    expect(app.pendingRecurringTotal, 30);
  });

  test('pending recurring expenses only show on the current month', () async {
    await app.init();

    await app.changeMonth(DateTime(2026, 8));

    expect(app.pendingRecurring, isEmpty);
    expect(app.pendingRecurringTotal, 0);
  });

  test('refreshRecurring picks up newly created items', () async {
    await app.init();
    recurring.items['r3'] = _item('r3', 'Gimnasio', 25, 1);

    await app.refreshRecurring();
    await pumpEventQueue();

    expect(app.expenses.map((e) => e.description),
        containsAll(['Arriendo', 'Gimnasio']));
  });
}
```

`test/ui/features/month_close/month_close_view_model_test.dart` (reemplazo completo; añade el repositorio de fijos y un test nuevo):

```dart
import 'package:contador/domain/models/expense.dart';
import 'package:contador/domain/models/monthly_budget.dart';
import 'package:contador/domain/models/recurring_expense.dart';
import 'package:contador/domain/use_cases/month_closing_service.dart';
import 'package:contador/ui/core/app_provider.dart';
import 'package:contador/ui/features/month_close/view_models/month_close_view_model.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../../fakes/in_memory_repositories.dart';

Expense _expense(double amount, DateTime date) => Expense(
      id: '',
      amount: amount,
      categoryId: 'food',
      description: '',
      date: date,
    );

void main() {
  late InMemoryBudgetRepository budgets;
  late InMemoryExpenseRepository expenses;
  late InMemoryRecurringExpenseRepository recurring;
  late AppProvider app;

  setUp(() {
    budgets = InMemoryBudgetRepository();
    expenses = InMemoryExpenseRepository();
    recurring = InMemoryRecurringExpenseRepository();
    DateTime clock() => DateTime(2026, 9, 2);
    app = AppProvider(
      budgets: budgets,
      expenses: expenses,
      closing: MonthClosingService(
          budgets: budgets, expenses: expenses, clock: clock),
      clock: clock,
    );
    budgets.budgets['2026-08'] = MonthlyBudget(
        monthKey: '2026-08', income: 1000, totalBudget: 800, carryOver: 100);
  });

  tearDown(() => app.dispose());

  MonthCloseViewModel build() {
    final vm = MonthCloseViewModel(
      monthKey: '2026-08',
      budgets: budgets,
      expenses: expenses,
      recurring: recurring,
      app: app,
    );
    addTearDown(vm.dispose);
    return vm;
  }

  test('load summarizes the month including the carry over', () async {
    await expenses.add(_expense(300, DateTime(2026, 8, 5)));
    final vm = build();

    await vm.load();
    await pumpEventQueue();

    expect(vm.loading, isFalse);
    expect(vm.summary.balance, 800);
    expect(vm.asksForConfig, isTrue);
  });

  test('does not ask for config when the next month already exists',
      () async {
    budgets.budgets['2026-09'] =
        MonthlyBudget(monthKey: '2026-09', totalBudget: 500);
    final vm = build();

    await vm.load();

    expect(vm.asksForConfig, isFalse);
  });

  test('summary follows expenses and incomes added before closing', () async {
    final vm = build();
    await vm.load();
    await pumpEventQueue();

    await app.addExpense(_expense(150, DateTime(2026, 8, 31, 12)));
    await vm.addIncome('Reembolso', 50);
    await pumpEventQueue();

    expect(vm.summary.balance, 1000);
    expect(vm.additionalIncomes.single.label, 'Reembolso');
  });

  test('confirmClose from scratch carries the balance to an empty month',
      () async {
    final vm = build();
    await vm.load();
    vm.setCopyConfig(false);

    expect(await vm.confirmClose(), isTrue);

    expect(budgets.budgets['2026-08']!.closed, isTrue);
    final september = budgets.budgets['2026-09']!;
    expect(september.carryOver, 1100);
    expect(september.income, 0);
    expect(vm.alreadyClosed, isFalse);
  });

  test('lists the recurring expenses that apply to the next month', () async {
    recurring.items['r1'] = const RecurringExpense(
        id: 'r1',
        amount: 500,
        categoryId: 'home',
        description: 'Arriendo',
        dayOfMonth: 5);
    recurring.items['r2'] = const RecurringExpense(
        id: 'r2',
        amount: 30,
        categoryId: 'services',
        description: 'Internet',
        dayOfMonth: 10,
        startMonth: '2026-10');
    final vm = build();

    await vm.load();

    expect(vm.upcomingRecurring.single.description, 'Arriendo');
  });
}
```

En `test/ui/features/month_close/month_close_sheet_test.dart`, después de `import 'package:contador/data/repositories/expense_repository.dart';` añade `import 'package:contador/data/repositories/recurring_expense_repository.dart';`, y reemplaza `        Provider<ExpenseRepository>.value(value: expenses),` por:

```dart
        Provider<ExpenseRepository>.value(value: expenses),
        Provider<RecurringExpenseRepository>.value(
            value: InMemoryRecurringExpenseRepository()),
```

- [ ] **Step 2: Ejecutar y ver que fallan**

Run: `flutter test test/ui`
Expected: FAIL de compilación (`No named parameter with the name 'recurring'`).

- [ ] **Step 3: Conectar el generador en `AppProvider`**

En `lib/ui/core/app_provider.dart`:

Después de `import 'package:contador/domain/models/payment_method.dart';` añade `import 'package:contador/domain/models/recurring_expense.dart';`.
Después de `import 'package:contador/domain/use_cases/month_closing_service.dart';` añade `import 'package:contador/domain/use_cases/recurring_expense_generator.dart';`.

Reemplaza:

```dart
    required MonthClosingService closing,
    DateTime Function()? clock,
  })  : _budgets = budgets,
        _expensesRepo = expenses,
        _closing = closing,
        _clock = clock ?? DateTime.now {
```

por:

```dart
    required MonthClosingService closing,
    RecurringExpenseGenerator? recurring,
    DateTime Function()? clock,
  })  : _budgets = budgets,
        _expensesRepo = expenses,
        _closing = closing,
        _recurring = recurring,
        _clock = clock ?? DateTime.now {
```

Reemplaza `  final MonthClosingService _closing;` por:

```dart
  final MonthClosingService _closing;
  final RecurringExpenseGenerator? _recurring;
```

Reemplaza `  String? _pendingCloseMonthKey;` por:

```dart
  String? _pendingCloseMonthKey;
  List<RecurringExpense> _pendingRecurring = const [];
```

Reemplaza `      spentByMethod(method);` (final de `remainingByMethod`) por:

```dart
      spentByMethod(method);

  /// Gastos fijos del mes actual que aún no llegaron a su día.
  List<RecurringExpense> get pendingRecurring =>
      isCurrentMonth ? _pendingRecurring : const [];

  double get pendingRecurringTotal =>
      pendingRecurring.fold(0.0, (sum, item) => sum + item.amount);
```

Reemplaza:

```dart
  Future<void> init() async {
    await _loadMonth();
    await refreshPendingClose();
  }
```

por:

```dart
  Future<void> init() async {
    await _syncRecurring();
    await _loadMonth();
    await refreshPendingClose();
  }

  /// Registra los gastos fijos que ya tocan y actualiza los pendientes.
  Future<void> refreshRecurring() async {
    await _syncRecurring();
    await _reloadBudget();
  }

  Future<void> _syncRecurring() async {
    final generator = _recurring;
    if (generator == null) return;
    final now = _clock();
    final key = MonthKey.of(now);
    final created = await generator.generateDue(key, now);
    if (created.isNotEmpty) await _closing.propagateFrom(key);
    _pendingRecurring = await generator.pending(key);
  }
```

- [ ] **Step 4: Mostrar los fijos por venir en el inicio**

En `lib/ui/features/home/views/widgets/hero_section.dart`, reemplaza:

```dart
                if (spent > 0)
                  _HeroFigure(
                    label: 'gastado',
                    amount: -spent,
                    color: AppTheme.danger,
                  ),
```

por:

```dart
                if (spent > 0)
                  _HeroFigure(
                    label: 'gastado',
                    amount: -spent,
                    color: AppTheme.danger,
                  ),
                if (provider.pendingRecurringTotal > 0)
                  _HeroFigure(
                    label: 'fijos por venir',
                    amount: -provider.pendingRecurringTotal,
                    color: AppTheme.warning,
                  ),
```

- [ ] **Step 5: Listar los fijos del mes siguiente en el cierre**

En `lib/ui/features/month_close/view_models/month_close_view_model.dart`:

Después de `import 'package:contador/data/repositories/expense_repository.dart';` añade `import 'package:contador/data/repositories/recurring_expense_repository.dart';`.
Después de `import 'package:contador/domain/models/monthly_budget.dart';` añade `import 'package:contador/domain/models/recurring_expense.dart';`.

Reemplaza:

```dart
    required ExpenseRepository expenses,
    required AppProvider app,
  })  : _budgets = budgets,
        _expenses = expenses,
        _app = app;
```

por:

```dart
    required ExpenseRepository expenses,
    required RecurringExpenseRepository recurring,
    required AppProvider app,
  })  : _budgets = budgets,
        _expenses = expenses,
        _recurring = recurring,
        _app = app;
```

Reemplaza `  final ExpenseRepository _expenses;` por:

```dart
  final ExpenseRepository _expenses;
  final RecurringExpenseRepository _recurring;
```

Reemplaza `  bool _nextMonthExists = false;` por:

```dart
  bool _nextMonthExists = false;
  List<RecurringExpense> _upcomingRecurring = const [];
```

Reemplaza `  bool get alreadyClosed => _budget?.closed ?? false;` por:

```dart
  bool get alreadyClosed => _budget?.closed ?? false;

  /// Gastos fijos que se registrarán el mes siguiente.
  List<RecurringExpense> get upcomingRecurring => _upcomingRecurring;
```

Reemplaza `    _nextMonthExists = await _budgets.getBudget(nextMonthKey) != null;` por:

```dart
    _nextMonthExists = await _budgets.getBudget(nextMonthKey) != null;
    _upcomingRecurring = (await _recurring.getAll())
        .where((item) => item.appliesTo(nextMonthKey))
        .toList();
```

En `lib/ui/features/month_close/views/month_close_sheet.dart`:

Después de `import 'package:contador/data/repositories/expense_repository.dart';` añade `import 'package:contador/data/repositories/recurring_expense_repository.dart';`.

Reemplaza `    final expenses = context.read<ExpenseRepository>();` por:

```dart
    final expenses = context.read<ExpenseRepository>();
    final recurring = context.read<RecurringExpenseRepository>();
```

Reemplaza:

```dart
          expenses: expenses,
          app: app,
```

por:

```dart
          expenses: expenses,
          recurring: recurring,
          app: app,
```

Reemplaza `                      if (vm.asksForConfig) ...[` por:

```dart
                      if (vm.upcomingRecurring.isNotEmpty) ...[
                        const SizedBox(height: 24),
                        _SectionLabel(
                            'GASTOS FIJOS DE ${nextName.toUpperCase()}'),
                        const SizedBox(height: 8),
                        for (final item in vm.upcomingRecurring)
                          _AmountRow(
                            '${item.description.isEmpty ? Category.findById(item.categoryId).name : item.description} · día ${item.dayOfMonth}',
                            -item.amount,
                            signed: true,
                          ),
                      ],
                      if (vm.asksForConfig) ...[
```

- [ ] **Step 6: Registrar el repositorio y el generador en `main.dart`**

`lib/main.dart`:

```dart
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:contador/data/repositories/budget_repository.dart';
import 'package:contador/data/repositories/expense_repository.dart';
import 'package:contador/data/repositories/firestore_budget_repository.dart';
import 'package:contador/data/repositories/firestore_expense_repository.dart';
import 'package:contador/data/repositories/firestore_recurring_expense_repository.dart';
import 'package:contador/data/repositories/recurring_expense_repository.dart';
import 'package:contador/data/services/firestore_service.dart';
import 'package:contador/domain/use_cases/month_closing_service.dart';
import 'package:contador/domain/use_cases/recurring_expense_generator.dart';
import 'package:contador/ui/core/app_provider.dart';
import 'package:contador/ui/core/theme/app_theme.dart';
import 'package:contador/ui/features/home/views/home_screen.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:provider/provider.dart';

import 'firebase_options.dart';

void main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await Firebase.initializeApp(
    options: DefaultFirebaseOptions.currentPlatform,
  );
  final service = FirestoreService(FirebaseFirestore.instance);
  runApp(MyApp(
    budgets: FirestoreBudgetRepository(service),
    expenses: FirestoreExpenseRepository(service),
    recurring: FirestoreRecurringExpenseRepository(service),
  ));
}

class MyApp extends StatelessWidget {
  const MyApp({
    super.key,
    required this.budgets,
    required this.expenses,
    required this.recurring,
  });

  final BudgetRepository budgets;
  final ExpenseRepository expenses;
  final RecurringExpenseRepository recurring;

  @override
  Widget build(BuildContext context) {
    return MultiProvider(
      providers: [
        Provider<BudgetRepository>.value(value: budgets),
        Provider<ExpenseRepository>.value(value: expenses),
        Provider<RecurringExpenseRepository>.value(value: recurring),
        ChangeNotifierProvider(
          create: (_) => AppProvider(
            budgets: budgets,
            expenses: expenses,
            closing: MonthClosingService(budgets: budgets, expenses: expenses),
            recurring: RecurringExpenseGenerator(
                recurring: recurring, expenses: expenses),
          )..init(),
        ),
      ],
      child: MaterialApp(
        title: 'Mis Bolsillos',
        debugShowCheckedModeBanner: false,
        theme: AppTheme.dark,
        localizationsDelegates: const [
          GlobalMaterialLocalizations.delegate,
          GlobalWidgetsLocalizations.delegate,
          GlobalCupertinoLocalizations.delegate,
        ],
        supportedLocales: const [
          Locale('es', 'ES'),
        ],
        home: const HomeScreen(),
      ),
    );
  }
}
```

- [ ] **Step 7: Verificar**

Run: `flutter test`
Expected: `All tests passed!`

Run: `flutter analyze`
Expected: `No issues found!`

- [ ] **Step 8: Commit**

```bash
git add -A lib test
git commit -m "feat: register due recurring expenses on start and preview them when closing"
```

---

### Task 8: Pantalla de gastos fijos

**Files:**
- Create: `lib/ui/features/recurring/view_models/recurring_expenses_view_model.dart`, `lib/ui/features/recurring/views/recurring_expenses_screen.dart`
- Modify: `lib/ui/features/home/views/home_screen.dart`, `lib/ui/features/home/views/widgets/app_drawer.dart`
- Test: `test/ui/features/recurring/recurring_expenses_view_model_test.dart`, `test/ui/features/recurring/recurring_expenses_screen_test.dart`

**Interfaces:**
- Consumes: `RecurringExpenseRepository`, `RecurringExpense`, `RecurringDraft` (Tarea 5), `AppProvider.refreshRecurring` (Tarea 7), `PaymentMethodStyle` (Tarea 2).
- Produces: `RecurringExpensesViewModel({required RecurringExpenseRepository repository, required Future<void> Function() onChanged, DateTime Function()? clock})` con `items`, `loading`, `monthlyTotal`, `load()`, `create(RecurringDraft)`, `edit(RecurringExpense, RecurringDraft)`, `toggleActive(RecurringExpense)`, `delete(RecurringExpense)`; `const RecurringExpensesScreen()`; parámetro `onRecurring` de `_AppDrawer`. Claves: `recurring-add`, `recurring-amount`, `recurring-description`, `recurring-save`.

- [ ] **Step 1: Escribir los tests que fallan**

`test/ui/features/recurring/recurring_expenses_view_model_test.dart`:

```dart
import 'package:contador/domain/models/payment_method.dart';
import 'package:contador/domain/models/recurring_expense.dart';
import 'package:contador/ui/features/recurring/view_models/recurring_expenses_view_model.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../../fakes/in_memory_repositories.dart';

const RecurringDraft _rent = (
  amount: 500,
  categoryId: 'home',
  description: 'Arriendo',
  dayOfMonth: 5,
  paymentMethod: PaymentMethod.bank,
);

void main() {
  late InMemoryRecurringExpenseRepository repository;
  late int changes;
  late RecurringExpensesViewModel vm;

  setUp(() {
    repository = InMemoryRecurringExpenseRepository();
    changes = 0;
    vm = RecurringExpensesViewModel(
      repository: repository,
      onChanged: () async => changes++,
      clock: () => DateTime(2026, 9, 15),
    );
    vm.load();
  });

  tearDown(() => vm.dispose());

  test('create starts next month when the day already passed', () async {
    await vm.create(_rent);
    await pumpEventQueue();

    final saved = repository.items.values.single;
    expect(saved.startMonth, '2026-10');
    expect(saved.paymentMethod, PaymentMethod.bank);
    expect(vm.items, hasLength(1));
    expect(changes, 1);
  });

  test('edit keeps id, pause state and generation month', () async {
    repository.items['r1'] = const RecurringExpense(
      id: 'r1',
      amount: 450,
      categoryId: 'home',
      description: 'Arriendo',
      dayOfMonth: 5,
      active: false,
      startMonth: '2026-08',
      lastGeneratedMonth: '2026-08',
    );

    await vm.edit(repository.items['r1']!, _rent);

    final saved = repository.items['r1']!;
    expect(saved.amount, 500);
    expect(saved.active, isFalse);
    expect(saved.startMonth, '2026-08');
    expect(saved.lastGeneratedMonth, '2026-08');
  });

  test('monthlyTotal ignores paused items', () async {
    await vm.create(_rent);
    await vm.create((
      amount: 30,
      categoryId: 'services',
      description: 'Internet',
      dayOfMonth: 20,
      paymentMethod: null,
    ));
    await pumpEventQueue();
    expect(vm.monthlyTotal, 530);

    await vm.toggleActive(vm.items.last);
    await pumpEventQueue();

    expect(vm.monthlyTotal, 500);
  });

  test('delete removes the item', () async {
    await vm.create(_rent);
    await pumpEventQueue();

    await vm.delete(vm.items.single);
    await pumpEventQueue();

    expect(vm.items, isEmpty);
    expect(changes, 2);
  });
}
```

`test/ui/features/recurring/recurring_expenses_screen_test.dart`:

```dart
import 'package:contador/data/repositories/recurring_expense_repository.dart';
import 'package:contador/domain/use_cases/month_closing_service.dart';
import 'package:contador/domain/use_cases/recurring_expense_generator.dart';
import 'package:contador/ui/core/app_provider.dart';
import 'package:contador/ui/features/recurring/views/recurring_expenses_screen.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:provider/provider.dart';

import '../../../fakes/in_memory_repositories.dart';

void main() {
  setUpAll(() => initializeDateFormatting('es_ES'));

  testWidgets('creates a recurring expense from the form', (tester) async {
    tester.view.physicalSize = const Size(1236, 2745);
    tester.view.devicePixelRatio = 3;
    addTearDown(tester.view.reset);

    final budgets = InMemoryBudgetRepository();
    final expenses = InMemoryExpenseRepository();
    final recurring = InMemoryRecurringExpenseRepository();
    final app = AppProvider(
      budgets: budgets,
      expenses: expenses,
      closing: MonthClosingService(budgets: budgets, expenses: expenses),
      recurring:
          RecurringExpenseGenerator(recurring: recurring, expenses: expenses),
    );
    addTearDown(app.dispose);

    await tester.pumpWidget(MultiProvider(
      providers: [
        Provider<RecurringExpenseRepository>.value(value: recurring),
        ChangeNotifierProvider<AppProvider>.value(value: app),
      ],
      child: const MaterialApp(home: RecurringExpensesScreen()),
    ));
    await tester.pumpAndSettle();
    expect(find.text('Sin gastos fijos'), findsOneWidget);

    await tester.tap(find.byKey(const Key('recurring-add')));
    await tester.pumpAndSettle();
    await tester.enterText(find.byKey(const Key('recurring-amount')), '500');
    await tester.enterText(
        find.byKey(const Key('recurring-description')), 'Arriendo');
    await tester.tap(find.byKey(const Key('recurring-save')));
    await tester.pumpAndSettle();

    expect(find.text('Arriendo'), findsOneWidget);
    expect(recurring.items.values.single.amount, 500);
  });
}
```

- [ ] **Step 2: Ejecutar y ver que fallan**

Run: `flutter test test/ui/features/recurring`
Expected: FAIL de compilación (`Target of URI doesn't exist`).

- [ ] **Step 3: Implementar el ViewModel**

`lib/ui/features/recurring/view_models/recurring_expenses_view_model.dart`:

```dart
import 'dart:async';

import 'package:contador/data/repositories/recurring_expense_repository.dart';
import 'package:contador/domain/models/recurring_expense.dart';
import 'package:flutter/foundation.dart';

/// Estado de la pantalla de gastos fijos.
class RecurringExpensesViewModel extends ChangeNotifier {
  RecurringExpensesViewModel({
    required RecurringExpenseRepository repository,
    required Future<void> Function() onChanged,
    DateTime Function()? clock,
  })  : _repository = repository,
        _onChanged = onChanged,
        _clock = clock ?? DateTime.now;

  final RecurringExpenseRepository _repository;

  /// Se llama tras cada cambio para que la app registre o recalcule los fijos.
  final Future<void> Function() _onChanged;
  final DateTime Function() _clock;

  List<RecurringExpense> _items = const [];
  bool _loading = true;
  StreamSubscription<List<RecurringExpense>>? _sub;
  bool _disposed = false;

  List<RecurringExpense> get items => _items;
  bool get loading => _loading;

  double get monthlyTotal => _items
      .where((item) => item.active)
      .fold(0.0, (sum, item) => sum + item.amount);

  void load() {
    _sub = _repository.watchAll().listen((list) {
      _items = list;
      _loading = false;
      _notify();
    });
  }

  Future<void> create(RecurringDraft draft) => _save(RecurringExpense.fromDraft(
        draft,
        startMonth: RecurringExpense.firstMonthFor(draft.dayOfMonth, _clock()),
      ));

  Future<void> edit(RecurringExpense item, RecurringDraft draft) =>
      _save(RecurringExpense.fromDraft(
        draft,
        id: item.id,
        active: item.active,
        startMonth: item.startMonth,
        lastGeneratedMonth: item.lastGeneratedMonth,
      ));

  Future<void> toggleActive(RecurringExpense item) =>
      _save(item.copyWith(active: !item.active));

  Future<void> delete(RecurringExpense item) async {
    await _repository.delete(item.id);
    await _onChanged();
  }

  Future<void> _save(RecurringExpense item) async {
    await _repository.save(item);
    await _onChanged();
  }

  void _notify() {
    if (!_disposed) notifyListeners();
  }

  @override
  void dispose() {
    _disposed = true;
    _sub?.cancel();
    super.dispose();
  }
}
```

- [ ] **Step 4: Implementar la pantalla**

`lib/ui/features/recurring/views/recurring_expenses_screen.dart`:

```dart
import 'package:contador/data/repositories/recurring_expense_repository.dart';
import 'package:contador/domain/models/category.dart';
import 'package:contador/domain/models/payment_method.dart';
import 'package:contador/domain/models/recurring_expense.dart';
import 'package:contador/ui/core/app_provider.dart';
import 'package:contador/ui/core/theme/app_theme.dart';
import 'package:contador/ui/core/widgets/payment_method_style.dart';
import 'package:contador/ui/features/recurring/view_models/recurring_expenses_view_model.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';

/// Lista y edición de los gastos fijos mensuales.
class RecurringExpensesScreen extends StatelessWidget {
  const RecurringExpensesScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return ChangeNotifierProvider(
      create: (context) => RecurringExpensesViewModel(
        repository: context.read<RecurringExpenseRepository>(),
        onChanged: context.read<AppProvider>().refreshRecurring,
      )..load(),
      child: const _RecurringExpensesView(),
    );
  }
}

class _RecurringExpensesView extends StatelessWidget {
  const _RecurringExpensesView();

  Future<void> _create(
      BuildContext context, RecurringExpensesViewModel vm) async {
    final draft = await _RecurringForm.show(context);
    if (draft != null) await vm.create(draft);
  }

  Future<void> _edit(BuildContext context, RecurringExpensesViewModel vm,
      RecurringExpense item) async {
    final draft = await _RecurringForm.show(context, initial: item.draft);
    if (draft != null) await vm.edit(item, draft);
  }

  Future<void> _delete(BuildContext context, RecurringExpensesViewModel vm,
      RecurringExpense item) async {
    final confirm = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        backgroundColor: AppTheme.cardBg,
        title: const Text('Eliminar gasto fijo',
            style: TextStyle(color: AppTheme.textPrimary)),
        content: const Text('Los gastos ya registrados se mantienen.',
            style: TextStyle(color: AppTheme.textSecondary)),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, false),
            child: const Text('Cancelar',
                style: TextStyle(color: AppTheme.textSecondary)),
          ),
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, true),
            child: const Text('Eliminar',
                style: TextStyle(color: AppTheme.danger)),
          ),
        ],
      ),
    );
    if (confirm == true) await vm.delete(item);
  }

  @override
  Widget build(BuildContext context) {
    final vm = context.watch<RecurringExpensesViewModel>();

    return Scaffold(
      backgroundColor: AppTheme.background,
      appBar: AppBar(
        backgroundColor: AppTheme.background,
        surfaceTintColor: Colors.transparent,
        title: const Text('Gastos fijos',
            style: TextStyle(
                color: AppTheme.textPrimary, fontWeight: FontWeight.bold)),
      ),
      floatingActionButton: FloatingActionButton.extended(
        key: const Key('recurring-add'),
        onPressed: () => _create(context, vm),
        icon: const Icon(Icons.add_rounded),
        label: const Text('Nuevo',
            style: TextStyle(fontWeight: FontWeight.bold)),
      ),
      body: vm.loading
          ? const Center(
              child: CircularProgressIndicator(color: AppTheme.primary))
          : vm.items.isEmpty
              ? const _EmptyState()
              : ListView(
                  padding: const EdgeInsets.fromLTRB(16, 8, 16, 100),
                  children: [
                    Padding(
                      padding: const EdgeInsets.fromLTRB(4, 0, 4, 12),
                      child: Text(
                        'Total mensual activo: ${AppTheme.formatCurrency(vm.monthlyTotal)}',
                        style: const TextStyle(
                            color: AppTheme.textSecondary, fontSize: 13),
                      ),
                    ),
                    for (final item in vm.items)
                      _RecurringTile(
                        key: ValueKey(item.id),
                        item: item,
                        onTap: () => _edit(context, vm, item),
                        onToggle: () => vm.toggleActive(item),
                        onDelete: () => _delete(context, vm, item),
                      ),
                  ],
                ),
    );
  }
}

class _EmptyState extends StatelessWidget {
  const _EmptyState();

  @override
  Widget build(BuildContext context) {
    return const Center(
      child: Padding(
        padding: EdgeInsets.all(32),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(Icons.event_repeat_rounded, size: 56, color: AppTheme.surface),
            SizedBox(height: 16),
            Text('Sin gastos fijos',
                style: TextStyle(
                    color: AppTheme.textPrimary,
                    fontSize: 16,
                    fontWeight: FontWeight.bold)),
            SizedBox(height: 6),
            Text(
              'Agrega arriendo, internet o suscripciones y se registrarán '
              'solos cada mes.',
              textAlign: TextAlign.center,
              style: TextStyle(color: AppTheme.textSecondary, fontSize: 13),
            ),
          ],
        ),
      ),
    );
  }
}

class _RecurringTile extends StatelessWidget {
  const _RecurringTile({
    super.key,
    required this.item,
    required this.onTap,
    required this.onToggle,
    required this.onDelete,
  });

  final RecurringExpense item;
  final VoidCallback onTap;
  final VoidCallback onToggle;
  final VoidCallback onDelete;

  @override
  Widget build(BuildContext context) {
    final category = Category.findById(item.categoryId);
    final method = item.paymentMethod;

    return Opacity(
      opacity: item.active ? 1 : 0.5,
      child: Container(
        margin: const EdgeInsets.only(bottom: 8),
        decoration: BoxDecoration(
          color: AppTheme.cardBg,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: AppTheme.border),
        ),
        child: ListTile(
          onTap: onTap,
          contentPadding: const EdgeInsets.only(left: 14, right: 4),
          leading: CircleAvatar(
            radius: 20,
            backgroundColor: category.color.withValues(alpha: 0.18),
            child: Icon(category.icon, color: category.color, size: 18),
          ),
          title: Text(
            item.description.isEmpty ? category.name : item.description,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(
                color: AppTheme.textPrimary, fontWeight: FontWeight.w600),
          ),
          subtitle: Text(
            [
              'Día ${item.dayOfMonth}',
              if (method != null) method.label,
              AppTheme.formatCurrency(item.amount),
            ].join(' · '),
            style:
                const TextStyle(color: AppTheme.textSecondary, fontSize: 12),
          ),
          trailing: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Switch(value: item.active, onChanged: (_) => onToggle()),
              IconButton(
                tooltip: 'Eliminar',
                icon: const Icon(Icons.delete_outline_rounded,
                    color: AppTheme.danger, size: 20),
                onPressed: onDelete,
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _RecurringForm extends StatefulWidget {
  const _RecurringForm({this.initial});

  final RecurringDraft? initial;

  static Future<RecurringDraft?> show(BuildContext context,
      {RecurringDraft? initial}) {
    return showModalBottomSheet<RecurringDraft>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      backgroundColor: AppTheme.cardBg,
      shape: const RoundedRectangleBorder(
          borderRadius: BorderRadius.vertical(top: Radius.circular(28))),
      builder: (_) => _RecurringForm(initial: initial),
    );
  }

  @override
  State<_RecurringForm> createState() => _RecurringFormState();
}

class _RecurringFormState extends State<_RecurringForm> {
  late final TextEditingController _amount = TextEditingController(
      text: widget.initial?.amount.toStringAsFixed(2) ?? '');
  late final TextEditingController _description =
      TextEditingController(text: widget.initial?.description ?? '');
  late String _categoryId = widget.initial?.categoryId ?? 'home';
  late int _day = widget.initial?.dayOfMonth ?? DateTime.now().day;
  late PaymentMethod? _method = widget.initial?.paymentMethod;
  String? _amountError;

  @override
  void dispose() {
    _amount.dispose();
    _description.dispose();
    super.dispose();
  }

  void _submit() {
    final amount = double.tryParse(_amount.text.replaceAll(',', '.'));
    if (amount == null || amount <= 0) {
      setState(() => _amountError = 'Introduce un importe válido');
      return;
    }
    HapticFeedback.lightImpact();
    Navigator.of(context).pop((
      amount: amount,
      categoryId: _categoryId,
      description: _description.text.trim(),
      dayOfMonth: _day,
      paymentMethod: _method,
    ));
  }

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: EdgeInsets.fromLTRB(
          24, 20, 24, 20 + MediaQuery.viewInsetsOf(context).bottom),
      child: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              widget.initial == null ? 'Nuevo gasto fijo' : 'Editar gasto fijo',
              style: const TextStyle(
                  color: AppTheme.textPrimary,
                  fontSize: 18,
                  fontWeight: FontWeight.bold),
            ),
            const SizedBox(height: 16),
            TextField(
              key: const Key('recurring-amount'),
              controller: _amount,
              keyboardType:
                  const TextInputType.numberWithOptions(decimal: true),
              decoration: InputDecoration(
                labelText: 'Importe',
                prefixText: r'$ ',
                errorText: _amountError,
              ),
            ),
            const SizedBox(height: 12),
            TextField(
              key: const Key('recurring-description'),
              controller: _description,
              decoration: const InputDecoration(
                  labelText: 'Descripción (ej: Arriendo)'),
            ),
            const SizedBox(height: 12),
            Row(
              children: [
                Expanded(
                  flex: 3,
                  child: DropdownButtonFormField<String>(
                    initialValue: _categoryId,
                    isExpanded: true,
                    dropdownColor: AppTheme.cardBg,
                    decoration: const InputDecoration(labelText: 'Categoría'),
                    items: [
                      for (final c in Category.defaults)
                        DropdownMenuItem(
                          value: c.id,
                          child: Row(
                            children: [
                              Icon(c.icon, color: c.color, size: 16),
                              const SizedBox(width: 8),
                              Expanded(
                                child: Text(c.name,
                                    overflow: TextOverflow.ellipsis),
                              ),
                            ],
                          ),
                        ),
                    ],
                    onChanged: (value) =>
                        setState(() => _categoryId = value ?? _categoryId),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  flex: 2,
                  child: DropdownButtonFormField<int>(
                    initialValue: _day,
                    isExpanded: true,
                    dropdownColor: AppTheme.cardBg,
                    decoration: const InputDecoration(labelText: 'Día'),
                    items: [
                      for (var d = 1; d <= 31; d++)
                        DropdownMenuItem(value: d, child: Text('$d')),
                    ],
                    onChanged: (value) =>
                        setState(() => _day = value ?? _day),
                  ),
                ),
              ],
            ),
            if (_day > 28)
              const Padding(
                padding: EdgeInsets.only(top: 6),
                child: Text('En meses más cortos se registra el último día.',
                    style:
                        TextStyle(color: AppTheme.textSecondary, fontSize: 11)),
              ),
            const SizedBox(height: 16),
            const Text('MÉTODO DE PAGO',
                style: TextStyle(
                    color: AppTheme.textSecondary,
                    fontSize: 11,
                    fontWeight: FontWeight.w700,
                    letterSpacing: 1.4)),
            const SizedBox(height: 8),
            Wrap(
              spacing: 8,
              children: [
                ChoiceChip(
                  label: const Text('Sin especificar'),
                  selected: _method == null,
                  onSelected: (_) => setState(() => _method = null),
                ),
                for (final method in PaymentMethod.values)
                  ChoiceChip(
                    avatar: Icon(method.icon, size: 16, color: method.color),
                    label: Text(method.label),
                    selected: _method == method,
                    onSelected: (_) => setState(() => _method = method),
                  ),
              ],
            ),
            const SizedBox(height: 20),
            SizedBox(
              width: double.infinity,
              child: ElevatedButton(
                key: const Key('recurring-save'),
                onPressed: _submit,
                child: const Text('Guardar'),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
```

- [ ] **Step 5: Entrada en el menú**

En `lib/ui/features/home/views/home_screen.dart`, después de `import 'package:contador/ui/features/month_close/views/month_close_sheet.dart';` añade `import 'package:contador/ui/features/recurring/views/recurring_expenses_screen.dart';`, y reemplaza `        onCloseMonth: () {` por:

```dart
        onRecurring: () {
          Navigator.pop(context);
          Navigator.push(context,
              MaterialPageRoute(builder: (_) => const RecurringExpensesScreen()));
        },
        onCloseMonth: () {
```

En `lib/ui/features/home/views/widgets/app_drawer.dart`, reemplaza `  final VoidCallback onCloseMonth;` por:

```dart
  final VoidCallback onCloseMonth;
  final VoidCallback onRecurring;
```

reemplaza `    required this.onCloseMonth,` por:

```dart
    required this.onCloseMonth,
    required this.onRecurring,
```

y reemplaza:

```dart
            _DrawerItem(
              icon: Icons.tune_rounded,
```

por:

```dart
            _DrawerItem(
              icon: Icons.event_repeat_rounded,
              label: 'Gastos fijos',
              onTap: onRecurring,
            ),
            _DrawerItem(
              icon: Icons.tune_rounded,
```

- [ ] **Step 6: Verificar**

Run: `flutter test`
Expected: `All tests passed!`

Run: `flutter analyze`
Expected: `No issues found!`

- [ ] **Step 7: Commit**

```bash
git add -A lib test
git commit -m "feat: manage recurring expenses"
```

---

### Task 9: Comparativa entre meses (dominio)

**Files:**
- Create: `lib/domain/models/month_comparison.dart`, `lib/domain/use_cases/month_comparison_service.dart`
- Test: `test/domain/models/month_comparison_test.dart`, `test/domain/use_cases/month_comparison_service_test.dart`

**Interfaces:**
- Consumes: `MonthSummary` (con `spentByMethod`, Tarea 1), `BudgetRepository`, `ExpenseRepository`, `MonthKey`, `Money`.
- Produces:
  - `CategoryChange({required String categoryId, required double previous, required double current})` con `difference` y `double? percent`
  - `MonthComparison(List<MonthSummary> months)` (no vacía, ascendente) con `current`, `previous`, `maxAmount`, `averageSpent`, `List<CategoryChange> categoryChanges`
  - `MonthComparisonService({required BudgetRepository budgets, required ExpenseRepository expenses})` con `Future<MonthComparison> lastMonths(String untilMonthKey, {int count = 6})`

- [ ] **Step 1: Escribir los tests que fallan**

`test/domain/models/month_comparison_test.dart`:

```dart
import 'package:contador/domain/models/month_comparison.dart';
import 'package:contador/domain/models/month_summary.dart';
import 'package:flutter_test/flutter_test.dart';

MonthSummary _summary(String key,
        {double income = 0, Map<String, double> spent = const {}}) =>
    MonthSummary(
      monthKey: key,
      carryOver: 0,
      baseIncome: income,
      additionalIncome: 0,
      totalBudget: 0,
      totalSpent: spent.values.fold(0.0, (s, v) => s + v),
      spentByCategory: spent,
      spentByMethod: const {},
      expenseCount: spent.length,
    );

void main() {
  test('categoryChanges is sorted by absolute difference', () {
    final comparison = MonthComparison([
      _summary('2026-08', spent: {'food': 100, 'home': 500, 'leisure': 40}),
      _summary('2026-09', spent: {'food': 150, 'home': 300, 'health': 80}),
    ]);

    final changes = comparison.categoryChanges;

    expect(changes.map((c) => c.categoryId),
        ['home', 'health', 'food', 'leisure']);
    expect(changes.first.percent, -40);
    expect(changes[1].percent, isNull);
    expect(changes[2].difference, 50);
  });

  test('averageSpent and maxAmount cover all months', () {
    final comparison = MonthComparison([
      _summary('2026-08', income: 1000, spent: {'food': 100}),
      _summary('2026-09', spent: {'food': 300}),
    ]);

    expect(comparison.averageSpent, 200);
    expect(comparison.maxAmount, 1000);
  });

  test('a single month has no previous month nor changes', () {
    final comparison = MonthComparison([_summary('2026-09')]);

    expect(comparison.previous, isNull);
    expect(comparison.categoryChanges, isEmpty);
  });
}
```

`test/domain/use_cases/month_comparison_service_test.dart`:

```dart
import 'package:contador/domain/models/expense.dart';
import 'package:contador/domain/models/monthly_budget.dart';
import 'package:contador/domain/use_cases/month_comparison_service.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../fakes/in_memory_repositories.dart';

Expense _expense(double amount, DateTime date) => Expense(
      id: '',
      amount: amount,
      categoryId: 'food',
      description: '',
      date: date,
    );

void main() {
  late InMemoryBudgetRepository budgets;
  late InMemoryExpenseRepository expenses;
  late MonthComparisonService service;

  setUp(() {
    budgets = InMemoryBudgetRepository();
    expenses = InMemoryExpenseRepository();
    service = MonthComparisonService(budgets: budgets, expenses: expenses);
  });

  List<String> keys(comparison) =>
      [for (final month in comparison.months) month.monthKey as String];

  test('orders months and drops leading months without data', () async {
    budgets.budgets['2026-08'] =
        MonthlyBudget(monthKey: '2026-08', income: 1000, totalBudget: 0);
    await expenses.add(_expense(300, DateTime(2026, 8, 3)));
    await expenses.add(_expense(100, DateTime(2026, 9, 3)));

    final comparison = await service.lastMonths('2026-09');

    expect(keys(comparison), ['2026-08', '2026-09']);
    expect(comparison.current.totalSpent, 100);
  });

  test('keeps empty months in the middle', () async {
    await expenses.add(_expense(50, DateTime(2026, 7, 3)));
    await expenses.add(_expense(60, DateTime(2026, 9, 3)));

    final comparison = await service.lastMonths('2026-09');

    expect(keys(comparison), ['2026-07', '2026-08', '2026-09']);
  });

  test('returns only the requested month when there is no data', () async {
    final comparison = await service.lastMonths('2026-09');

    expect(keys(comparison), ['2026-09']);
  });

  test('limits the number of months', () async {
    await expenses.add(_expense(10, DateTime(2026, 1, 3)));
    await expenses.add(_expense(20, DateTime(2026, 7, 3)));

    final comparison = await service.lastMonths('2026-09', count: 3);

    expect(keys(comparison), ['2026-07', '2026-08', '2026-09']);
  });
}
```

- [ ] **Step 2: Ejecutar y ver que fallan**

Run: `flutter test test/domain/models/month_comparison_test.dart test/domain/use_cases/month_comparison_service_test.dart`
Expected: FAIL de compilación (`Target of URI doesn't exist`).

- [ ] **Step 3: Implementar**

`lib/domain/models/month_comparison.dart`:

```dart
import 'dart:math' as math;

import 'package:contador/domain/models/money.dart';
import 'package:contador/domain/models/month_summary.dart';

/// Cambio del gasto de una categoría entre dos meses.
class CategoryChange {
  const CategoryChange({
    required this.categoryId,
    required this.previous,
    required this.current,
  });

  final String categoryId;
  final double previous;
  final double current;

  double get difference => Money.round(current - previous);

  /// Variación porcentual, o `null` si el mes anterior no tuvo gasto.
  double? get percent =>
      previous == 0 ? null : (current - previous) / previous * 100;
}

/// Resúmenes de meses consecutivos, del más antiguo al más reciente.
class MonthComparison {
  MonthComparison(this.months) : assert(months.isNotEmpty);

  final List<MonthSummary> months;

  MonthSummary get current => months.last;

  MonthSummary? get previous =>
      months.length > 1 ? months[months.length - 2] : null;

  /// Mayor ingreso o gasto de todos los meses (escala del gráfico).
  double get maxAmount => months.fold(
      0.0, (m, s) => math.max(m, math.max(s.totalIncome, s.totalSpent)));

  double get averageSpent => Money.round(
      months.fold(0.0, (sum, s) => sum + s.totalSpent) / months.length);

  /// Cambios por categoría entre el mes anterior y el actual, de mayor a
  /// menor diferencia absoluta.
  List<CategoryChange> get categoryChanges {
    final prev = previous;
    if (prev == null) return const [];
    final ids = {
      ...prev.spentByCategory.keys,
      ...current.spentByCategory.keys,
    };
    return ids
        .map((id) => CategoryChange(
              categoryId: id,
              previous: prev.spentByCategory[id] ?? 0,
              current: current.spentByCategory[id] ?? 0,
            ))
        .toList()
      ..sort((a, b) => b.difference.abs().compareTo(a.difference.abs()));
  }
}
```

`lib/domain/use_cases/month_comparison_service.dart`:

```dart
import 'package:contador/data/repositories/budget_repository.dart';
import 'package:contador/data/repositories/expense_repository.dart';
import 'package:contador/domain/models/month_comparison.dart';
import 'package:contador/domain/models/month_key.dart';
import 'package:contador/domain/models/month_summary.dart';

class MonthComparisonService {
  MonthComparisonService({
    required BudgetRepository budgets,
    required ExpenseRepository expenses,
  })  : _budgets = budgets,
        _expenses = expenses;

  final BudgetRepository _budgets;
  final ExpenseRepository _expenses;

  /// Hasta [count] meses que terminan en [untilMonthKey]. Descarta los meses
  /// iniciales sin ningún dato (anteriores a empezar a usar la app).
  Future<MonthComparison> lastMonths(String untilMonthKey,
      {int count = 6}) async {
    final keys = [untilMonthKey];
    while (keys.length < count) {
      keys.insert(0, MonthKey.previous(keys.first));
    }
    final summaries = await Future.wait(keys.map((key) async =>
        MonthSummary.from(
          monthKey: key,
          budget: await _budgets.getBudget(key),
          expenses: await _expenses.getMonth(key),
        )));
    final firstWithData = summaries.indexWhere(
        (s) => s.totalIncome > 0 || s.totalSpent > 0 || s.carryOver != 0);
    if (firstWithData < 0) return MonthComparison([summaries.last]);
    return MonthComparison(summaries.sublist(firstWithData));
  }
}
```

- [ ] **Step 4: Ejecutar y ver que pasan**

Run: `flutter test test/domain`
Expected: `All tests passed!`

- [ ] **Step 5: Commit**

```bash
git add lib/domain/models/month_comparison.dart lib/domain/use_cases/month_comparison_service.dart test/domain/models/month_comparison_test.dart test/domain/use_cases/month_comparison_service_test.dart
git commit -m "feat: compare spending across recent months"
```

---

### Task 10: Pantalla de comparativa

**Files:**
- Create: `lib/ui/features/comparison/view_models/month_comparison_view_model.dart`, `lib/ui/features/comparison/views/month_comparison_screen.dart`
- Modify: `lib/ui/features/home/views/home_screen.dart`, `lib/ui/features/home/views/widgets/app_drawer.dart`
- Test: `test/ui/features/comparison/month_comparison_screen_test.dart`

**Interfaces:**
- Consumes: `MonthComparisonService`, `MonthComparison`, `CategoryChange` (Tarea 9), `Provider<BudgetRepository>`/`Provider<ExpenseRepository>` (Parte 1), `onRecurring` del menú (Tarea 8).
- Produces: `const MonthComparisonScreen({required String untilMonthKey})`, `MonthComparisonViewModel({required MonthComparisonService service, required String untilMonthKey})`, parámetro `onCompare` de `_AppDrawer`.

- [ ] **Step 1: Escribir el test de widget que falla**

`test/ui/features/comparison/month_comparison_screen_test.dart`:

```dart
import 'package:contador/data/repositories/budget_repository.dart';
import 'package:contador/data/repositories/expense_repository.dart';
import 'package:contador/domain/models/expense.dart';
import 'package:contador/domain/models/monthly_budget.dart';
import 'package:contador/ui/features/comparison/views/month_comparison_screen.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:provider/provider.dart';

import '../../../fakes/in_memory_repositories.dart';

void main() {
  setUpAll(() => initializeDateFormatting('es_ES'));

  testWidgets('shows monthly figures and category changes', (tester) async {
    tester.view.physicalSize = const Size(1236, 2745);
    tester.view.devicePixelRatio = 3;
    addTearDown(tester.view.reset);

    final budgets = InMemoryBudgetRepository();
    final expenses = InMemoryExpenseRepository();
    budgets.budgets['2026-08'] =
        MonthlyBudget(monthKey: '2026-08', income: 1000, totalBudget: 0);
    budgets.budgets['2026-09'] =
        MonthlyBudget(monthKey: '2026-09', income: 1000, totalBudget: 0);
    await expenses.add(Expense(
        id: '',
        amount: 300,
        categoryId: 'food',
        description: '',
        date: DateTime(2026, 8, 5)));
    await expenses.add(Expense(
        id: '',
        amount: 450,
        categoryId: 'food',
        description: '',
        date: DateTime(2026, 9, 5)));

    await tester.pumpWidget(MultiProvider(
      providers: [
        Provider<BudgetRepository>.value(value: budgets),
        Provider<ExpenseRepository>.value(value: expenses),
      ],
      child: const MaterialApp(
          home: MonthComparisonScreen(untilMonthKey: '2026-09')),
    ));
    await tester.pumpAndSettle();

    expect(find.text('agosto 2026'), findsOneWidget);
    expect(find.text('septiembre 2026'), findsOneWidget);
    expect(find.text('Promedio gastado'), findsOneWidget);
    expect(find.text(r'$375.00'), findsOneWidget);

    await tester.scrollUntilVisible(find.text('+50%'), 200,
        scrollable: find.byType(Scrollable).first);
    expect(find.text('+50%'), findsOneWidget);
  });
}
```

- [ ] **Step 2: Ejecutar y ver que falla**

Run: `flutter test test/ui/features/comparison/month_comparison_screen_test.dart`
Expected: FAIL de compilación (`Target of URI doesn't exist`).

- [ ] **Step 3: Implementar el ViewModel**

`lib/ui/features/comparison/view_models/month_comparison_view_model.dart`:

```dart
import 'package:contador/domain/models/month_comparison.dart';
import 'package:contador/domain/use_cases/month_comparison_service.dart';
import 'package:flutter/foundation.dart';

/// Estado de la pantalla de comparación entre meses.
class MonthComparisonViewModel extends ChangeNotifier {
  MonthComparisonViewModel({
    required MonthComparisonService service,
    required this.untilMonthKey,
  }) : _service = service;

  final MonthComparisonService _service;
  final String untilMonthKey;

  MonthComparison? _comparison;
  bool _loading = true;
  String? _error;
  bool _disposed = false;

  MonthComparison? get comparison => _comparison;
  bool get loading => _loading;
  String? get error => _error;

  Future<void> load() async {
    try {
      _comparison = await _service.lastMonths(untilMonthKey);
    } catch (_) {
      _error = 'No se pudo cargar la comparativa. Revisa tu conexión.';
    } finally {
      _loading = false;
      if (!_disposed) notifyListeners();
    }
  }

  @override
  void dispose() {
    _disposed = true;
    super.dispose();
  }
}
```

- [ ] **Step 4: Implementar la pantalla**

`lib/ui/features/comparison/views/month_comparison_screen.dart`:

```dart
import 'package:contador/data/repositories/budget_repository.dart';
import 'package:contador/data/repositories/expense_repository.dart';
import 'package:contador/domain/models/category.dart';
import 'package:contador/domain/models/month_comparison.dart';
import 'package:contador/domain/models/month_key.dart';
import 'package:contador/domain/models/month_summary.dart';
import 'package:contador/domain/use_cases/month_comparison_service.dart';
import 'package:contador/ui/core/theme/app_theme.dart';
import 'package:contador/ui/features/comparison/view_models/month_comparison_view_model.dart';
import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';

/// Evolución de ingresos, gastos y saldo en los últimos meses.
class MonthComparisonScreen extends StatelessWidget {
  const MonthComparisonScreen({super.key, required this.untilMonthKey});

  final String untilMonthKey;

  @override
  Widget build(BuildContext context) {
    return ChangeNotifierProvider(
      create: (context) => MonthComparisonViewModel(
        service: MonthComparisonService(
          budgets: context.read<BudgetRepository>(),
          expenses: context.read<ExpenseRepository>(),
        ),
        untilMonthKey: untilMonthKey,
      )..load(),
      child: const _MonthComparisonView(),
    );
  }
}

class _MonthComparisonView extends StatelessWidget {
  const _MonthComparisonView();

  @override
  Widget build(BuildContext context) {
    final vm = context.watch<MonthComparisonViewModel>();
    final comparison = vm.comparison;
    final previous = comparison?.previous;

    return Scaffold(
      backgroundColor: AppTheme.background,
      appBar: AppBar(
        backgroundColor: AppTheme.background,
        surfaceTintColor: Colors.transparent,
        title: const Text('Comparar meses',
            style: TextStyle(
                color: AppTheme.textPrimary, fontWeight: FontWeight.bold)),
      ),
      body: vm.loading
          ? const Center(
              child: CircularProgressIndicator(color: AppTheme.primary))
          : comparison == null
              ? Center(
                  child: Text(vm.error ?? 'Sin datos',
                      style: const TextStyle(color: AppTheme.textSecondary)))
              : ListView(
                  padding: const EdgeInsets.fromLTRB(20, 8, 20, 32),
                  children: [
                    const _SectionLabel('INGRESOS Y GASTOS'),
                    const SizedBox(height: 12),
                    _BarsChart(comparison: comparison),
                    const SizedBox(height: 10),
                    const _Legend(),
                    const SizedBox(height: 20),
                    Row(
                      children: [
                        Expanded(
                          child: _StatCard(
                            label: 'Promedio gastado',
                            value: AppTheme.formatCurrency(
                                comparison.averageSpent),
                            color: AppTheme.danger,
                          ),
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: _StatCard(
                            label: 'Saldo actual',
                            value: AppTheme.formatCurrency(
                                comparison.current.balance),
                            color: comparison.current.balance < 0
                                ? AppTheme.danger
                                : AppTheme.income,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 24),
                    const _SectionLabel('MES A MES'),
                    const SizedBox(height: 8),
                    for (final month in comparison.months.reversed)
                      _MonthRow(summary: month),
                    if (previous != null &&
                        comparison.categoryChanges.isNotEmpty) ...[
                      const SizedBox(height: 24),
                      _SectionLabel(
                          'CATEGORÍAS VS ${AppTheme.formatMonth(MonthKey.firstDay(previous.monthKey)).toUpperCase()}'),
                      const SizedBox(height: 8),
                      for (final change in comparison.categoryChanges)
                        _CategoryChangeRow(change: change),
                    ],
                  ],
                ),
    );
  }
}

class _SectionLabel extends StatelessWidget {
  const _SectionLabel(this.text);

  final String text;

  @override
  Widget build(BuildContext context) {
    return Text(
      text,
      style: const TextStyle(
        color: AppTheme.textSecondary,
        fontSize: 11,
        fontWeight: FontWeight.w700,
        letterSpacing: 1.4,
      ),
    );
  }
}

class _BarsChart extends StatelessWidget {
  const _BarsChart({required this.comparison});

  final MonthComparison comparison;

  static const _maxBarHeight = 140.0;

  @override
  Widget build(BuildContext context) {
    final max = comparison.maxAmount;
    double heightFor(double value) =>
        max <= 0 ? 0 : value / max * _maxBarHeight;

    return Container(
      padding: const EdgeInsets.fromLTRB(12, 16, 12, 12),
      decoration: BoxDecoration(
        color: AppTheme.cardBg,
        borderRadius: BorderRadius.circular(20),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.end,
        children: [
          for (final month in comparison.months)
            Expanded(
              child: Column(
                children: [
                  SizedBox(
                    height: _maxBarHeight,
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.end,
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        _Bar(
                            height: heightFor(month.totalIncome),
                            color: AppTheme.income),
                        const SizedBox(width: 3),
                        _Bar(
                            height: heightFor(month.totalSpent),
                            color: AppTheme.danger),
                      ],
                    ),
                  ),
                  const SizedBox(height: 6),
                  Text(
                    DateFormat('MMM', 'es_ES')
                        .format(MonthKey.firstDay(month.monthKey)),
                    style: TextStyle(
                      color: identical(month, comparison.current)
                          ? AppTheme.textPrimary
                          : AppTheme.textSecondary,
                      fontSize: 11,
                      fontWeight: identical(month, comparison.current)
                          ? FontWeight.bold
                          : FontWeight.normal,
                    ),
                  ),
                ],
              ),
            ),
        ],
      ),
    );
  }
}

class _Bar extends StatelessWidget {
  const _Bar({required this.height, required this.color});

  final double height;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return AnimatedContainer(
      duration: const Duration(milliseconds: 500),
      curve: Curves.easeOutCubic,
      width: 10,
      height: height,
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.85),
        borderRadius: BorderRadius.circular(4),
      ),
    );
  }
}

class _Legend extends StatelessWidget {
  const _Legend();

  @override
  Widget build(BuildContext context) {
    Widget item(Color color, String label) => Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 10,
              height: 10,
              decoration: BoxDecoration(
                  color: color, borderRadius: BorderRadius.circular(3)),
            ),
            const SizedBox(width: 6),
            Text(label,
                style: const TextStyle(
                    color: AppTheme.textSecondary, fontSize: 12)),
          ],
        );

    return Wrap(
      spacing: 16,
      children: [
        item(AppTheme.income, 'Ingresos'),
        item(AppTheme.danger, 'Gastado'),
      ],
    );
  }
}

class _StatCard extends StatelessWidget {
  const _StatCard({
    required this.label,
    required this.value,
    required this.color,
  });

  final String label;
  final String value;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: AppTheme.cardBg,
        borderRadius: BorderRadius.circular(16),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(label,
              style:
                  const TextStyle(color: AppTheme.textSecondary, fontSize: 12)),
          const SizedBox(height: 4),
          Text(value,
              style: TextStyle(
                  color: color, fontSize: 18, fontWeight: FontWeight.bold)),
        ],
      ),
    );
  }
}

class _MonthRow extends StatelessWidget {
  const _MonthRow({required this.summary});

  final MonthSummary summary;

  @override
  Widget build(BuildContext context) {
    final balance = summary.balance;
    return Container(
      margin: const EdgeInsets.only(bottom: 8),
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: AppTheme.cardBg,
        borderRadius: BorderRadius.circular(16),
      ),
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(AppTheme.formatMonth(MonthKey.firstDay(summary.monthKey)),
                    style: const TextStyle(
                        color: AppTheme.textPrimary,
                        fontSize: 14,
                        fontWeight: FontWeight.w600)),
                const SizedBox(height: 2),
                Text(
                  'Ingresos ${AppTheme.formatCurrency(summary.totalIncome)} · '
                  'Gastado ${AppTheme.formatCurrency(summary.totalSpent)}',
                  style: const TextStyle(
                      color: AppTheme.textSecondary, fontSize: 11),
                ),
              ],
            ),
          ),
          Text(
            AppTheme.formatCurrency(balance),
            style: TextStyle(
              color: balance < 0 ? AppTheme.danger : AppTheme.income,
              fontWeight: FontWeight.bold,
              fontSize: 15,
            ),
          ),
        ],
      ),
    );
  }
}

class _CategoryChangeRow extends StatelessWidget {
  const _CategoryChangeRow({required this.change});

  final CategoryChange change;

  @override
  Widget build(BuildContext context) {
    final category = Category.findById(change.categoryId);
    final percent = change.percent;
    final up = change.difference > 0;
    final color = up ? AppTheme.danger : AppTheme.success;
    final badge = percent == null
        ? 'nuevo'
        : '${up ? '+' : ''}${percent.toStringAsFixed(0)}%';

    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 6),
      child: Row(
        children: [
          Icon(category.icon, color: category.color, size: 18),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(category.name,
                    style: const TextStyle(
                        color: AppTheme.textPrimary, fontSize: 13)),
                Text(
                  '${AppTheme.formatCurrency(change.previous)} → '
                  '${AppTheme.formatCurrency(change.current)}',
                  style: const TextStyle(
                      color: AppTheme.textSecondary, fontSize: 11),
                ),
              ],
            ),
          ),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
            decoration: BoxDecoration(
              color: color.withValues(alpha: 0.12),
              borderRadius: BorderRadius.circular(8),
            ),
            child: Text(badge,
                style: TextStyle(
                    color: color, fontSize: 11, fontWeight: FontWeight.bold)),
          ),
        ],
      ),
    );
  }
}
```

- [ ] **Step 5: Entrada en el menú**

En `lib/ui/features/home/views/home_screen.dart`, después de `import 'package:contador/ui/features/budget_setup/views/budget_setup_screen.dart';` añade `import 'package:contador/ui/features/comparison/views/month_comparison_screen.dart';`, y reemplaza `        onRecurring: () {` por:

```dart
        onCompare: () {
          Navigator.pop(context);
          Navigator.push(
              context,
              MaterialPageRoute(
                  builder: (_) =>
                      MonthComparisonScreen(untilMonthKey: _app.monthKey)));
        },
        onRecurring: () {
```

En `lib/ui/features/home/views/widgets/app_drawer.dart`, reemplaza `  final VoidCallback onRecurring;` por:

```dart
  final VoidCallback onRecurring;
  final VoidCallback onCompare;
```

reemplaza `    required this.onRecurring,` por:

```dart
    required this.onRecurring,
    required this.onCompare,
```

y reemplaza:

```dart
            _DrawerItem(
              icon: Icons.event_repeat_rounded,
```

por:

```dart
            _DrawerItem(
              icon: Icons.bar_chart_rounded,
              label: 'Comparar meses',
              onTap: onCompare,
            ),
            _DrawerItem(
              icon: Icons.event_repeat_rounded,
```

- [ ] **Step 6: Verificar**

Run: `flutter test`
Expected: `All tests passed!`

Run: `flutter analyze`
Expected: `No issues found!`

- [ ] **Step 7: Commit**

```bash
git add -A lib test
git commit -m "feat: month comparison screen"
```

---

### Task 11: Verificación manual en dispositivo

- [ ] **Step 1: Arrancar la app**

Run: `flutter run`

- [ ] **Step 2: Recorrer la lista**

- [ ] Nuevo gasto: aparece "MÉTODO DE PAGO"; tocar dos veces el mismo método lo desmarca. En la lista, el gasto muestra "· Banco".
- [ ] Con "Separar efectivo / banco" activo en Configuración, el inicio muestra "Efectivo · queda" y "Banco · queda", que bajan al gastar con cada método.
- [ ] Historial: buscar "cafe" encuentra "Café"; el botón de filtros muestra un número con los filtros activos; "Limpiar filtros" restaura la lista.
- [ ] Menú → Gastos fijos: crear "Arriendo" con un día ya pasado este mes → **no** se registra hoy (empieza el mes siguiente). Crear otro con día de hoy → aparece en gastos con "· Fijo".
- [ ] Un fijo con día futuro aparece en el inicio como "fijos por venir".
- [ ] Pausar un fijo con el interruptor lo atenúa y lo quita del total mensual.
- [ ] En el resumen de cierre aparece "GASTOS FIJOS DE <mes siguiente>".
- [ ] Menú → Comparar meses: barras de hasta 6 meses, "Promedio gastado", filas por mes y cambios por categoría con porcentaje.
- [ ] En Firestore existe `users/local_user/recurring/*` y los gastos nuevos tienen `paymentMethod` y, si vienen de un fijo, `recurringId`.
- [ ] Con el tamaño de letra del sistema al máximo, los títulos del inicio se recortan con "…" en lugar de desbordarse.
