# Parte 1 — Saldo arrastrado y cierre de mes: plan de implementación

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** Que el saldo de cada mes (positivo o negativo) pase al siguiente mediante un cierre de mes con resumen, corrigiendo los bugs encontrados en la revisión.

**Architecture:** Capas data / domain / ui. Los repositorios (interfaces + Firestore) se inyectan en `AppProvider` (ChangeNotifier + provider, como hoy). La lógica de saldo vive en clases de dominio puras (`MonthSummary`, `MonthClosingService`) testeadas con repositorios en memoria. El modal de cierre tiene su propio `MonthCloseViewModel`.

**Tech Stack:** Flutter 3.41.2 (Dart SDK ^3.11), provider 6, cloud_firestore 5, intl, flutter_test.

**Spec:** `docs/superpowers/specs/2026-09-15-finanzas-mejoras-design.md`

## Global Constraints

- No añadir dependencias nuevas en `pubspec.yaml`.
- Mantener `provider` + `ChangeNotifier`. No introducir Riverpod/Bloc.
- Rutas de Firestore sin cambios: `users/local_user/budgets/{yyyy-MM}` y `users/local_user/expenses/{id}`.
- Los campos nuevos de Firestore son opcionales con valor por defecto: los documentos existentes deben seguir leyéndose.
- Textos visibles en español. Importes con `AppTheme.formatCurrency`.
- Imports con `package:contador/...` (salvo `firebase_options.dart` y `additional_income.dart` dentro de `domain/models`).
- Cada tarea termina con `flutter analyze` sin errores ni warnings, `flutter test` en verde y un commit.
- Todos los comandos se ejecutan desde la raíz del repo.

## Mapa de archivos

```text
lib/
├── main.dart                                          (modificar: inyección de dependencias)
├── data/
│   ├── services/firestore_service.dart                (mover + reescribir: solo referencias)
│   └── repositories/
│       ├── budget_repository.dart                     (crear: interfaz)
│       ├── expense_repository.dart                    (crear: interfaz)
│       ├── firestore_budget_repository.dart           (crear)
│       └── firestore_expense_repository.dart          (crear)
├── domain/
│   ├── models/
│   │   ├── additional_income.dart                     (mover)
│   │   ├── category.dart                              (mover)
│   │   ├── expense.dart                               (mover)
│   │   ├── money.dart                                 (crear)
│   │   ├── month_key.dart                             (crear)
│   │   ├── month_summary.dart                         (crear)
│   │   └── monthly_budget.dart                        (mover + campos de cierre)
│   └── use_cases/month_closing_service.dart           (crear)
└── ui/
    ├── core/
    │   ├── app_provider.dart                          (mover + reescribir)
    │   ├── theme/app_theme.dart                       (mover)
    │   └── widgets/expense_tile.dart                  (mover)
    └── features/
        ├── budget_setup/views/budget_setup_screen.dart (mover + usar saveBudgetConfig)
        ├── expenses/views/add_expense_screen.dart     (mover + fecha del mes visto)
        ├── home/views/
        │   ├── home_screen.dart                       (mover + partir en `part`s + abrir cierre)
        │   └── widgets/*.dart                         (crear: partes de home_screen)
        └── month_close/
            ├── view_models/month_close_view_model.dart (crear)
            └── views/month_close_sheet.dart           (crear)
test/
├── fakes/in_memory_repositories.dart                  (crear)
├── domain/models/{month_key,monthly_budget,month_summary}_test.dart
├── domain/use_cases/month_closing_service_test.dart
└── ui/
    ├── core/app_provider_test.dart
    └── features/{expenses/add_expense_screen_test.dart, month_close/*_test.dart}
```

Se eliminan: `lib/screens/budget_setup_screen.dart.bak`, `lib/widgets/budget_overview_card.dart`,
`lib/widgets/category_progress_card.dart` (sin uso) y `test/widget_test.dart` (plantilla rota).

---

### Task 1: Limpieza y estructura de carpetas por capas

**Files:**
- Delete: `lib/screens/budget_setup_screen.dart.bak`, `lib/widgets/budget_overview_card.dart`, `lib/widgets/category_progress_card.dart`, `test/widget_test.dart`
- Move: todos los archivos de `lib/models`, `lib/services`, `lib/providers`, `lib/theme`, `lib/widgets`, `lib/screens`
- Modify: imports de todos los `.dart` de `lib/`

**Interfaces:**
- Consumes: nada.
- Produces: rutas nuevas usadas por todas las tareas siguientes (ver "Mapa de archivos").

- [ ] **Step 1: Confirmar que los widgets a borrar no se usan**

Run: `grep -rn "BudgetOverviewCard\|CategoryProgressCard" lib | grep -v "^lib/widgets"`
Expected: sin salida.

- [ ] **Step 2: Borrar código muerto y mover archivos**

```bash
git rm -q lib/screens/budget_setup_screen.dart.bak lib/widgets/budget_overview_card.dart lib/widgets/category_progress_card.dart test/widget_test.dart
mkdir -p lib/domain/models lib/data/services lib/ui/core/theme lib/ui/core/widgets lib/ui/features/home/views lib/ui/features/budget_setup/views lib/ui/features/expenses/views
git mv lib/models/expense.dart lib/domain/models/expense.dart
git mv lib/models/monthly_budget.dart lib/domain/models/monthly_budget.dart
git mv lib/models/category.dart lib/domain/models/category.dart
git mv lib/models/additional_income.dart lib/domain/models/additional_income.dart
git mv lib/services/firestore_service.dart lib/data/services/firestore_service.dart
git mv lib/providers/app_provider.dart lib/ui/core/app_provider.dart
git mv lib/theme/app_theme.dart lib/ui/core/theme/app_theme.dart
git mv lib/widgets/expense_tile.dart lib/ui/core/widgets/expense_tile.dart
git mv lib/screens/home_screen.dart lib/ui/features/home/views/home_screen.dart
git mv lib/screens/budget_setup_screen.dart lib/ui/features/budget_setup/views/budget_setup_screen.dart
git mv lib/screens/add_expense_screen.dart lib/ui/features/expenses/views/add_expense_screen.dart
rmdir lib/models lib/services lib/providers lib/theme lib/widgets lib/screens
```

- [ ] **Step 3: Reescribir los imports relativos a `package:`**

Cada import ocupa una línea, así que el número de líneas de cada archivo no cambia (la Tarea 2 depende de eso).

```bash
perl -pi -e '
s{^import \x27(?:\.\./)?models/}{import \x27package:contador/domain/models/};
s{^import \x27(?:\.\./)?services/}{import \x27package:contador/data/services/};
s{^import \x27(?:\.\./)?providers/}{import \x27package:contador/ui/core/};
s{^import \x27(?:\.\./)?theme/}{import \x27package:contador/ui/core/theme/};
s{^import \x27(?:\.\./)?widgets/}{import \x27package:contador/ui/core/widgets/};
s{^import \x27(?:screens/)?home_screen\.dart\x27}{import \x27package:contador/ui/features/home/views/home_screen.dart\x27};
s{^import \x27(?:screens/)?budget_setup_screen\.dart\x27}{import \x27package:contador/ui/features/budget_setup/views/budget_setup_screen.dart\x27};
s{^import \x27(?:screens/)?add_expense_screen\.dart\x27}{import \x27package:contador/ui/features/expenses/views/add_expense_screen.dart\x27};
' $(find lib -name '*.dart')
```

- [ ] **Step 4: Verificar que compila**

Run: `flutter analyze 2>&1 | grep -E "^\s*(error|warning)" || echo OK`
Expected: `OK` (solo quedan avisos `info`, se limpian en la Tarea 12).

- [ ] **Step 5: Commit**

```bash
git add -A lib test
git commit -m "refactor: organize lib into data/domain/ui layers and remove dead code"
```

---

### Task 2: Partir `home_screen.dart` (2337 líneas) en archivos `part`

Es un cambio mecánico: las clases privadas pasan a archivos `part of`, así siguen siendo privadas y no hay que tocar ningún import.

**Files:**
- Modify: `lib/ui/features/home/views/home_screen.dart`
- Create: `lib/ui/features/home/views/widgets/{app_drawer,category_bar_chart,daily_activity,dashboard_tab,day_detail_sheet,hero_section,history_tab,month_picker,recent_expenses,spending_breakdown}.dart`

**Interfaces:**
- Consumes: estructura de la Tarea 1.
- Produces: `widgets/hero_section.dart`, `widgets/app_drawer.dart`, `widgets/history_tab.dart` y `widgets/recent_expenses.dart`, que editan las Tareas 7, 9 y 11.

- [ ] **Step 1: Comprobar que las líneas de corte son las esperadas**

Run: `sed -n '66p;177p;516p;680p;770p;817p;935p;1165p;2118p;2285p' lib/ui/features/home/views/home_screen.dart`
Expected, en este orden: los comentarios `// ─── Dashboard`, `// ─── Hero Section`, `// ─── Category Bar Chart`, `// ─── Spending Breakdown`, `// ─── Recent Expenses`, `// ─── History Tab`, `// ─── Daily Activity`, `// ─── Day Detail Sheet`, `// ─── App Drawer`, `// ─── Month Picker`. Si alguna línea no coincide, NO sigas: el archivo cambió después de la Tarea 1.

- [ ] **Step 2: Extraer las partes**

```bash
F=lib/ui/features/home/views/home_screen.dart
D=lib/ui/features/home/views/widgets
mkdir -p $D
extract() { { echo "part of '../home_screen.dart';"; echo; sed -n "$1,$2p" "$F"; } > "$D/$3"; }
extract 66 175 dashboard_tab.dart
extract 177 514 hero_section.dart
extract 516 678 category_bar_chart.dart
extract 680 768 spending_breakdown.dart
extract 770 815 recent_expenses.dart
extract 817 933 history_tab.dart
extract 935 1163 daily_activity.dart
extract 1165 2115 day_detail_sheet.dart
extract 2118 2283 app_drawer.dart
extract 2285 2337 month_picker.dart
{ sed -n '1,10p' "$F"; echo; cat <<'EOF'
part 'widgets/app_drawer.dart';
part 'widgets/category_bar_chart.dart';
part 'widgets/daily_activity.dart';
part 'widgets/dashboard_tab.dart';
part 'widgets/day_detail_sheet.dart';
part 'widgets/hero_section.dart';
part 'widgets/history_tab.dart';
part 'widgets/month_picker.dart';
part 'widgets/recent_expenses.dart';
part 'widgets/spending_breakdown.dart';
EOF
sed -n '11,64p' "$F"; } > /tmp/home_head.dart && mv /tmp/home_head.dart "$F"
```

(Las líneas 2116-2117 eran un encabezado `// ─── Month Picker` vacío y duplicado; se descartan.)

- [ ] **Step 3: Verificar**

Run: `flutter analyze 2>&1 | grep -E "^\s*(error|warning)" || echo OK`
Expected: `OK`

Run: `head -22 lib/ui/features/home/views/home_screen.dart`
Expected: 10 imports, las 10 directivas `part`, y `class HomeScreen extends StatefulWidget {`.

- [ ] **Step 4: Commit**

```bash
git add -A lib/ui/features/home
git commit -m "refactor: split home screen into part files"
```

---

### Task 3: `MonthKey` y `Money`

**Files:**
- Create: `lib/domain/models/month_key.dart`, `lib/domain/models/money.dart`
- Test: `test/domain/models/month_key_test.dart`

**Interfaces:**
- Produces:
  - `MonthKey.of(DateTime) → String` (`yyyy-MM`), `MonthKey.firstDay(String) → DateTime`, `MonthKey.endExclusive(String) → DateTime`, `MonthKey.lastDay(String) → DateTime`, `MonthKey.next(String) → String`, `MonthKey.previous(String) → String`
  - `Money.round(double) → double` (a centavos), `Money.isZero(double) → bool` (< medio centavo)

- [ ] **Step 1: Escribir el test que falla**

`test/domain/models/month_key_test.dart`:

```dart
import 'package:contador/domain/models/money.dart';
import 'package:contador/domain/models/month_key.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('MonthKey', () {
    test('of formats the month with two digits', () {
      expect(MonthKey.of(DateTime(2026, 3, 15)), '2026-03');
    });

    test('next crosses the year boundary', () {
      expect(MonthKey.next('2026-12'), '2027-01');
    });

    test('previous crosses the year boundary', () {
      expect(MonthKey.previous('2026-01'), '2025-12');
    });

    test('lastDay handles February in a leap year', () {
      expect(MonthKey.lastDay('2028-02'), DateTime(2028, 2, 29));
    });

    test('endExclusive is the first day of the next month', () {
      expect(MonthKey.endExclusive('2026-09'), DateTime(2026, 10));
    });
  });

  group('Money', () {
    test('round removes floating point noise', () {
      expect(Money.round(0.1 + 0.2), 0.3);
    });

    test('isZero tolerates sub-cent values', () {
      expect(Money.isZero(0.004), isTrue);
      expect(Money.isZero(-0.01), isFalse);
    });
  });
}
```

- [ ] **Step 2: Ejecutar y ver que falla**

Run: `flutter test test/domain/models/month_key_test.dart`
Expected: FAIL de compilación (`Target of URI doesn't exist` / `Undefined name 'MonthKey'`).

- [ ] **Step 3: Implementar**

`lib/domain/models/month_key.dart`:

```dart
/// Utilidades para las claves de mes con formato `yyyy-MM`.
abstract final class MonthKey {
  static String of(DateTime date) =>
      '${date.year}-${date.month.toString().padLeft(2, '0')}';

  static DateTime firstDay(String key) {
    final parts = key.split('-');
    return DateTime(int.parse(parts[0]), int.parse(parts[1]));
  }

  /// Primer instante del mes siguiente (límite exclusivo para consultas).
  static DateTime endExclusive(String key) {
    final first = firstDay(key);
    return DateTime(first.year, first.month + 1);
  }

  static DateTime lastDay(String key) {
    final first = firstDay(key);
    return DateTime(first.year, first.month + 1, 0);
  }

  static String next(String key) => of(endExclusive(key));

  static String previous(String key) {
    final first = firstDay(key);
    return of(DateTime(first.year, first.month - 1));
  }
}
```

`lib/domain/models/money.dart`:

```dart
/// Operaciones con importes en dólares guardados como `double`.
abstract final class Money {
  /// Redondea a centavos para evitar ruido de coma flotante (0.1 + 0.2).
  static double round(double value) => (value * 100).roundToDouble() / 100;

  /// `true` si el importe es menor que medio centavo.
  static bool isZero(double value) => value.abs() < 0.005;
}
```

- [ ] **Step 4: Ejecutar y ver que pasa**

Run: `flutter test test/domain/models/month_key_test.dart`
Expected: `All tests passed!` (7 tests).

- [ ] **Step 5: Commit**

```bash
git add lib/domain/models/month_key.dart lib/domain/models/money.dart test/domain/models/month_key_test.dart
git commit -m "feat: add MonthKey and Money helpers"
```

---

### Task 4: `MonthlyBudget` con saldo arrastrado y estado de cierre

**Files:**
- Modify: `lib/domain/models/monthly_budget.dart` (reemplazo completo)
- Test: `test/domain/models/monthly_budget_test.dart`

**Interfaces:**
- Consumes: nada nuevo.
- Produces, además de lo existente:
  - Campos: `double carryOver` (def. 0), `String? carryOverFrom`, `bool closed` (def. false), `DateTime? closedAt`, `double? closingBalance`
  - `double get available` = `carryOver + totalIncome`
  - `copyWith(...)` acepta los 5 campos nuevos
  - `MonthlyBudget asTemplateFor(String otherMonthKey)`: copia la configuración, sin ingresos extra, sin saldo ni cierre
  - `MonthlyBudget withConfigFrom(MonthlyBudget config)`: toma la configuración de `config` (con ingresos extra) y conserva `carryOver`, `carryOverFrom`, `closed`, `closedAt` y `closingBalance` de `this`

- [ ] **Step 1: Escribir el test que falla**

`test/domain/models/monthly_budget_test.dart`:

```dart
import 'package:contador/domain/models/additional_income.dart';
import 'package:contador/domain/models/monthly_budget.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('MonthlyBudget', () {
    test('toMap/fromMap keeps carry over and closing state', () {
      final original = MonthlyBudget(
        monthKey: '2026-08',
        income: 1000,
        totalBudget: 800,
        carryOver: -50,
        carryOverFrom: '2026-07',
        closed: true,
        closedAt: DateTime(2026, 9, 1, 10),
        closingBalance: 120.5,
      );

      final restored = MonthlyBudget.fromMap('2026-08', original.toMap());

      expect(restored.carryOver, -50);
      expect(restored.carryOverFrom, '2026-07');
      expect(restored.closed, isTrue);
      expect(restored.closedAt, DateTime(2026, 9, 1, 10));
      expect(restored.closingBalance, 120.5);
    });

    test('fromMap reads documents saved before carry over existed', () {
      final legacy = MonthlyBudget.fromMap('2026-06', {
        'income': 900,
        'totalBudget': 700,
      });

      expect(legacy.carryOver, 0);
      expect(legacy.carryOverFrom, isNull);
      expect(legacy.closed, isFalse);
      expect(legacy.closingBalance, isNull);
    });

    test('available adds carry over to all incomes', () {
      final budget = MonthlyBudget(
        monthKey: '2026-09',
        income: 1000,
        additionalIncomes: [AdditionalIncome(label: 'Bono', amount: 200)],
        totalBudget: 0,
        carryOver: 450,
      );

      expect(budget.available, 1650);
    });

    test('asTemplateFor copies config but not extras, carry over or closing',
        () {
      final august = MonthlyBudget(
        monthKey: '2026-08',
        income: 1000,
        additionalIncomes: [AdditionalIncome(label: 'Bono', amount: 200)],
        totalBudget: 800,
        useCategoryBudgets: true,
        categoryBudgets: {'food': 300},
        carryOver: 100,
        carryOverFrom: '2026-07',
        closed: true,
        closingBalance: 450,
      );

      final september = august.asTemplateFor('2026-09');

      expect(september.monthKey, '2026-09');
      expect(september.income, 1000);
      expect(september.totalBudget, 800);
      expect(september.categoryBudgets, {'food': 300});
      expect(september.additionalIncomes, isEmpty);
      expect(september.carryOver, 0);
      expect(september.carryOverFrom, isNull);
      expect(september.closed, isFalse);
      expect(september.closingBalance, isNull);
    });

    test('withConfigFrom takes edited config and keeps month state', () {
      final stored = MonthlyBudget(
        monthKey: '2026-09',
        income: 1000,
        totalBudget: 800,
        carryOver: 450,
        carryOverFrom: '2026-08',
      );
      final edited = MonthlyBudget(
        monthKey: '2026-09',
        income: 2000,
        additionalIncomes: [AdditionalIncome(label: 'Freelance', amount: 300)],
        totalBudget: 900,
      );

      final merged = stored.withConfigFrom(edited);

      expect(merged.income, 2000);
      expect(merged.totalBudget, 900);
      expect(merged.additionalIncomes.single.label, 'Freelance');
      expect(merged.carryOver, 450);
      expect(merged.carryOverFrom, '2026-08');
    });
  });
}
```

- [ ] **Step 2: Ejecutar y ver que falla**

Run: `flutter test test/domain/models/monthly_budget_test.dart`
Expected: FAIL de compilación (`No named parameter with the name 'carryOver'`).

- [ ] **Step 3: Implementar (reemplazar el archivo completo)**

`lib/domain/models/monthly_budget.dart`:

```dart
import 'package:cloud_firestore/cloud_firestore.dart';

import 'additional_income.dart';

class MonthlyBudget {
  final String monthKey; // format: yyyy-MM
  final double income; // ingreso base del mes
  final double incomeCash;
  final double incomeBank;
  final bool splitIncome;
  final List<AdditionalIncome> additionalIncomes;
  final double totalBudget;
  final bool useCategoryBudgets;
  final Map<String, double> categoryBudgets;
  final bool splitByFortnight;
  final Map<String, double> fortnightBudgets; // '1' y '2'
  final Map<String, double> categoryBudgetsF1; // presupuesto por cat — 1ª quincena
  final Map<String, double> categoryBudgetsF2; // presupuesto por cat — 2ª quincena
  final double carryOver; // saldo que viene del mes anterior (puede ser negativo)
  final String? carryOverFrom; // monthKey del que viene carryOver
  final bool closed;
  final DateTime? closedAt;
  final double? closingBalance; // saldo final calculado al cerrar

  MonthlyBudget({
    required this.monthKey,
    this.income = 0.0,
    this.incomeCash = 0.0,
    this.incomeBank = 0.0,
    this.splitIncome = false,
    this.additionalIncomes = const [],
    required this.totalBudget,
    this.useCategoryBudgets = false,
    this.categoryBudgets = const {},
    this.splitByFortnight = false,
    this.fortnightBudgets = const {},
    this.categoryBudgetsF1 = const {},
    this.categoryBudgetsF2 = const {},
    this.carryOver = 0.0,
    this.carryOverFrom,
    this.closed = false,
    this.closedAt,
    this.closingBalance,
  });

  double get totalAssigned =>
      categoryBudgets.values.fold(0.0, (s, v) => s + v);

  double get totalAdditionalIncome =>
      additionalIncomes.fold(0.0, (s, e) => s + e.amount);

  double get totalIncome => income + totalAdditionalIncome;

  /// Dinero con el que se cuenta en el mes: saldo anterior + ingresos.
  double get available => carryOver + totalIncome;

  Map<String, dynamic> toMap() => {
        'income': income,
        'incomeCash': incomeCash,
        'incomeBank': incomeBank,
        'splitIncome': splitIncome,
        'additionalIncomes': additionalIncomes.map((e) => e.toMap()).toList(),
        'totalBudget': totalBudget,
        'useCategoryBudgets': useCategoryBudgets,
        'categoryBudgets': categoryBudgets,
        'splitByFortnight': splitByFortnight,
        'fortnightBudgets': fortnightBudgets,
        'categoryBudgetsF1': categoryBudgetsF1,
        'categoryBudgetsF2': categoryBudgetsF2,
        'carryOver': carryOver,
        'carryOverFrom': carryOverFrom,
        'closed': closed,
        'closedAt': closedAt == null ? null : Timestamp.fromDate(closedAt!),
        'closingBalance': closingBalance,
      };

  factory MonthlyBudget.fromMap(String monthKey, Map<String, dynamic> data) {
    return MonthlyBudget(
      monthKey: monthKey,
      income: (data['income'] as num?)?.toDouble() ?? 0.0,
      incomeCash: (data['incomeCash'] as num?)?.toDouble() ?? 0.0,
      incomeBank: (data['incomeBank'] as num?)?.toDouble() ?? 0.0,
      splitIncome: data['splitIncome'] as bool? ?? false,
      additionalIncomes: (data['additionalIncomes'] as List<dynamic>?)
              ?.map((e) =>
                  AdditionalIncome.fromMap(e as Map<String, dynamic>))
              .toList() ??
          [],
      totalBudget: (data['totalBudget'] as num?)?.toDouble() ?? 0.0,
      useCategoryBudgets: data['useCategoryBudgets'] as bool? ?? false,
      categoryBudgets:
          (data['categoryBudgets'] as Map<String, dynamic>?)
                  ?.map((k, v) => MapEntry(k, (v as num).toDouble())) ??
              {},
      splitByFortnight: data['splitByFortnight'] as bool? ?? false,
      fortnightBudgets:
          (data['fortnightBudgets'] as Map<String, dynamic>?)
                  ?.map((k, v) => MapEntry(k, (v as num).toDouble())) ??
              {},
      categoryBudgetsF1:
          (data['categoryBudgetsF1'] as Map<String, dynamic>?)
                  ?.map((k, v) => MapEntry(k, (v as num).toDouble())) ??
              {},
      categoryBudgetsF2:
          (data['categoryBudgetsF2'] as Map<String, dynamic>?)
                  ?.map((k, v) => MapEntry(k, (v as num).toDouble())) ??
              {},
      carryOver: (data['carryOver'] as num?)?.toDouble() ?? 0.0,
      carryOverFrom: data['carryOverFrom'] as String?,
      closed: data['closed'] as bool? ?? false,
      closedAt: (data['closedAt'] as Timestamp?)?.toDate(),
      closingBalance: (data['closingBalance'] as num?)?.toDouble(),
    );
  }

  MonthlyBudget copyWith({
    double? income,
    double? incomeCash,
    double? incomeBank,
    bool? splitIncome,
    List<AdditionalIncome>? additionalIncomes,
    double? totalBudget,
    bool? useCategoryBudgets,
    Map<String, double>? categoryBudgets,
    bool? splitByFortnight,
    Map<String, double>? fortnightBudgets,
    Map<String, double>? categoryBudgetsF1,
    Map<String, double>? categoryBudgetsF2,
    double? carryOver,
    String? carryOverFrom,
    bool? closed,
    DateTime? closedAt,
    double? closingBalance,
  }) {
    return MonthlyBudget(
      monthKey: monthKey,
      income: income ?? this.income,
      incomeCash: incomeCash ?? this.incomeCash,
      incomeBank: incomeBank ?? this.incomeBank,
      splitIncome: splitIncome ?? this.splitIncome,
      additionalIncomes: additionalIncomes ?? this.additionalIncomes,
      totalBudget: totalBudget ?? this.totalBudget,
      useCategoryBudgets: useCategoryBudgets ?? this.useCategoryBudgets,
      categoryBudgets: categoryBudgets ?? this.categoryBudgets,
      splitByFortnight: splitByFortnight ?? this.splitByFortnight,
      fortnightBudgets: fortnightBudgets ?? this.fortnightBudgets,
      categoryBudgetsF1: categoryBudgetsF1 ?? this.categoryBudgetsF1,
      categoryBudgetsF2: categoryBudgetsF2 ?? this.categoryBudgetsF2,
      carryOver: carryOver ?? this.carryOver,
      carryOverFrom: carryOverFrom ?? this.carryOverFrom,
      closed: closed ?? this.closed,
      closedAt: closedAt ?? this.closedAt,
      closingBalance: closingBalance ?? this.closingBalance,
    );
  }

  /// Configuración reutilizable en otro mes: sin ingresos extra, sin saldo
  /// arrastrado y sin estado de cierre.
  MonthlyBudget asTemplateFor(String otherMonthKey) => MonthlyBudget(
        monthKey: otherMonthKey,
        income: income,
        incomeCash: incomeCash,
        incomeBank: incomeBank,
        splitIncome: splitIncome,
        totalBudget: totalBudget,
        useCategoryBudgets: useCategoryBudgets,
        categoryBudgets: Map.of(categoryBudgets),
        splitByFortnight: splitByFortnight,
        fortnightBudgets: Map.of(fortnightBudgets),
        categoryBudgetsF1: Map.of(categoryBudgetsF1),
        categoryBudgetsF2: Map.of(categoryBudgetsF2),
      );

  /// Aplica la configuración editada en pantalla conservando el estado del
  /// mes (saldo arrastrado y cierre), que la pantalla de configuración no conoce.
  MonthlyBudget withConfigFrom(MonthlyBudget config) =>
      config.asTemplateFor(monthKey).copyWith(
            additionalIncomes: config.additionalIncomes,
            carryOver: carryOver,
            carryOverFrom: carryOverFrom,
            closed: closed,
            closedAt: closedAt,
            closingBalance: closingBalance,
          );
}
```

- [ ] **Step 4: Ejecutar y ver que pasa**

Run: `flutter test test/domain/models/monthly_budget_test.dart`
Expected: `All tests passed!` (5 tests).

- [ ] **Step 5: Commit**

```bash
git add lib/domain/models/monthly_budget.dart test/domain/models/monthly_budget_test.dart
git commit -m "feat: store carry over and closing state in monthly budget"
```

---

### Task 5: `MonthSummary` — cálculo del saldo de un mes

**Files:**
- Create: `lib/domain/models/month_summary.dart`
- Test: `test/domain/models/month_summary_test.dart`

**Interfaces:**
- Consumes: `MonthlyBudget` (Tarea 4), `Money` (Tarea 3), `Expense` existente.
- Produces: `MonthSummary.from({required String monthKey, required MonthlyBudget? budget, required List<Expense> expenses})` con `carryOver`, `baseIncome`, `additionalIncome`, `totalBudget`, `totalSpent`, `Map<String,double> spentByCategory`, `int expenseCount`, y getters `totalIncome`, `available`, `balance`, `isOverBudget`, `List<MapEntry<String,double>> topCategories`.

- [ ] **Step 1: Escribir el test que falla**

`test/domain/models/month_summary_test.dart`:

```dart
import 'package:contador/domain/models/additional_income.dart';
import 'package:contador/domain/models/expense.dart';
import 'package:contador/domain/models/month_summary.dart';
import 'package:contador/domain/models/monthly_budget.dart';
import 'package:flutter_test/flutter_test.dart';

Expense _expense(double amount, {String category = 'food', int day = 5}) =>
    Expense(
      id: '$amount-$category-$day',
      amount: amount,
      categoryId: category,
      description: '',
      date: DateTime(2026, 8, day),
    );

void main() {
  group('MonthSummary', () {
    test('balance is carry over plus incomes minus spent', () {
      final summary = MonthSummary.from(
        monthKey: '2026-08',
        budget: MonthlyBudget(
          monthKey: '2026-08',
          income: 1000,
          additionalIncomes: [AdditionalIncome(label: 'Bono', amount: 200)],
          totalBudget: 800,
          carryOver: 100,
        ),
        expenses: [_expense(500), _expense(250, category: 'home')],
      );

      expect(summary.available, 1300);
      expect(summary.totalSpent, 750);
      expect(summary.balance, 550);
    });

    test('negative carry over reduces the balance', () {
      final summary = MonthSummary.from(
        monthKey: '2026-08',
        budget: MonthlyBudget(
          monthKey: '2026-08',
          income: 500,
          totalBudget: 0,
          carryOver: -50,
        ),
        expenses: [_expense(500)],
      );

      expect(summary.balance, -50);
    });

    test('month without budget has a negative balance equal to spent', () {
      final summary = MonthSummary.from(
        monthKey: '2026-08',
        budget: null,
        expenses: [_expense(40)],
      );

      expect(summary.balance, -40);
      expect(summary.isOverBudget, isFalse);
    });

    test('rounds cents so balances do not show floating point noise', () {
      final summary = MonthSummary.from(
        monthKey: '2026-08',
        budget: MonthlyBudget(monthKey: '2026-08', income: 0.3, totalBudget: 0),
        expenses: [_expense(0.1), _expense(0.2, day: 6)],
      );

      expect(summary.balance, 0);
    });

    test('topCategories is sorted by amount and flags over budget', () {
      final summary = MonthSummary.from(
        monthKey: '2026-08',
        budget: MonthlyBudget(monthKey: '2026-08', totalBudget: 100),
        expenses: [
          _expense(30, category: 'home'),
          _expense(60, category: 'food'),
          _expense(20, category: 'home', day: 7),
        ],
      );

      expect(summary.topCategories.map((e) => e.key), ['food', 'home']);
      expect(summary.spentByCategory['home'], 50);
      expect(summary.isOverBudget, isTrue);
      expect(summary.expenseCount, 3);
    });
  });
}
```

- [ ] **Step 2: Ejecutar y ver que falla**

Run: `flutter test test/domain/models/month_summary_test.dart`
Expected: FAIL de compilación (`Target of URI doesn't exist: 'package:contador/domain/models/month_summary.dart'`).

- [ ] **Step 3: Implementar**

`lib/domain/models/month_summary.dart`:

```dart
import 'package:contador/domain/models/expense.dart';
import 'package:contador/domain/models/money.dart';
import 'package:contador/domain/models/monthly_budget.dart';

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
    required this.expenseCount,
  });

  factory MonthSummary.from({
    required String monthKey,
    required MonthlyBudget? budget,
    required List<Expense> expenses,
  }) {
    final byCategory = <String, double>{};
    var spent = 0.0;
    for (final e in expenses) {
      spent += e.amount;
      byCategory[e.categoryId] = (byCategory[e.categoryId] ?? 0) + e.amount;
    }
    return MonthSummary(
      monthKey: monthKey,
      carryOver: budget?.carryOver ?? 0,
      baseIncome: budget?.income ?? 0,
      additionalIncome: budget?.totalAdditionalIncome ?? 0,
      totalBudget: budget?.totalBudget ?? 0,
      totalSpent: Money.round(spent),
      spentByCategory: byCategory.map((k, v) => MapEntry(k, Money.round(v))),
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

- [ ] **Step 4: Ejecutar y ver que pasa**

Run: `flutter test test/domain/models/month_summary_test.dart`
Expected: `All tests passed!` (5 tests).

- [ ] **Step 5: Commit**

```bash
git add lib/domain/models/month_summary.dart test/domain/models/month_summary_test.dart
git commit -m "feat: compute month balance with carry over"
```

---

### Task 6: Repositorios (interfaces + fakes) y `MonthClosingService`

**Files:**
- Create: `lib/data/repositories/budget_repository.dart`, `lib/data/repositories/expense_repository.dart`, `lib/domain/use_cases/month_closing_service.dart`, `test/fakes/in_memory_repositories.dart`
- Test: `test/domain/use_cases/month_closing_service_test.dart`

**Interfaces:**
- Consumes: `MonthKey`, `Money`, `MonthlyBudget.asTemplateFor`, `MonthSummary.from`.
- Produces:
  - `abstract class BudgetRepository { Future<MonthlyBudget?> getBudget(String monthKey); Future<void> saveBudget(MonthlyBudget budget); Future<List<MonthlyBudget>> getAllBudgets(); }` (ordenado por `monthKey` ascendente)
  - `abstract class ExpenseRepository { Stream<List<Expense>> watchMonth(String monthKey); Future<List<Expense>> getMonth(String monthKey); Future<void> add(Expense expense); Future<void> update(Expense expense); Future<void> delete(String id); }`
  - `MonthClosingService({required BudgetRepository budgets, required ExpenseRepository expenses, DateTime Function()? clock})` con:
    - `Future<String?> oldestUnclosedMonthBefore(String currentMonthKey)`
    - `Future<MonthSummary> summaryFor(String monthKey)`
    - `Future<MonthSummary> closeMonth(String monthKey, {required bool copyConfig})`
    - `Future<void> propagateFrom(String monthKey)`
  - Fakes de test: `InMemoryBudgetRepository` (con `Map<String, MonthlyBudget> budgets` y `int saveCount`) e `InMemoryExpenseRepository` (con `List<Expense> get all`; `add` asigna ids `e0`, `e1`… si el id viene vacío).

- [ ] **Step 1: Crear las interfaces**

`lib/data/repositories/budget_repository.dart`:

```dart
import 'package:contador/domain/models/monthly_budget.dart';

abstract class BudgetRepository {
  Future<MonthlyBudget?> getBudget(String monthKey);

  Future<void> saveBudget(MonthlyBudget budget);

  /// Todos los meses configurados, del más antiguo al más reciente.
  Future<List<MonthlyBudget>> getAllBudgets();
}
```

`lib/data/repositories/expense_repository.dart`:

```dart
import 'package:contador/domain/models/expense.dart';

abstract class ExpenseRepository {
  /// Gastos del mes, del más reciente al más antiguo, en vivo.
  Stream<List<Expense>> watchMonth(String monthKey);

  /// Gastos del mes, del más reciente al más antiguo, una sola vez.
  Future<List<Expense>> getMonth(String monthKey);

  Future<void> add(Expense expense);

  Future<void> update(Expense expense);

  Future<void> delete(String id);
}
```

- [ ] **Step 2: Crear los repositorios en memoria para tests**

`test/fakes/in_memory_repositories.dart`:

```dart
import 'dart:async';

import 'package:contador/data/repositories/budget_repository.dart';
import 'package:contador/data/repositories/expense_repository.dart';
import 'package:contador/domain/models/expense.dart';
import 'package:contador/domain/models/month_key.dart';
import 'package:contador/domain/models/monthly_budget.dart';

class InMemoryBudgetRepository implements BudgetRepository {
  final Map<String, MonthlyBudget> budgets = {};
  int saveCount = 0;

  @override
  Future<MonthlyBudget?> getBudget(String monthKey) async => budgets[monthKey];

  @override
  Future<void> saveBudget(MonthlyBudget budget) async {
    saveCount++;
    budgets[budget.monthKey] = budget;
  }

  @override
  Future<List<MonthlyBudget>> getAllBudgets() async => budgets.values.toList()
    ..sort((a, b) => a.monthKey.compareTo(b.monthKey));
}

class InMemoryExpenseRepository implements ExpenseRepository {
  final Map<String, Expense> _items = {};
  final StreamController<void> _changes = StreamController<void>.broadcast();
  int _nextId = 0;

  List<Expense> get all => _items.values.toList();

  List<Expense> _month(String monthKey) => _items.values
      .where((e) => MonthKey.of(e.date) == monthKey)
      .toList()
    ..sort((a, b) => b.date.compareTo(a.date));

  @override
  Stream<List<Expense>> watchMonth(String monthKey) {
    late final StreamController<List<Expense>> controller;
    StreamSubscription<void>? changes;
    controller = StreamController<List<Expense>>(
      onListen: () {
        controller.add(_month(monthKey));
        changes = _changes.stream.listen((_) => controller.add(_month(monthKey)));
      },
      onCancel: () => changes?.cancel(),
    );
    return controller.stream;
  }

  @override
  Future<List<Expense>> getMonth(String monthKey) async => _month(monthKey);

  @override
  Future<void> add(Expense expense) async {
    final id = expense.id.isEmpty ? 'e${_nextId++}' : expense.id;
    _items[id] = expense.copyWith(id: id);
    _changes.add(null);
  }

  @override
  Future<void> update(Expense expense) async {
    _items[expense.id] = expense;
    _changes.add(null);
  }

  @override
  Future<void> delete(String id) async {
    _items.remove(id);
    _changes.add(null);
  }
}
```

- [ ] **Step 3: Escribir el test que falla**

`test/domain/use_cases/month_closing_service_test.dart`:

```dart
import 'package:contador/domain/models/additional_income.dart';
import 'package:contador/domain/models/expense.dart';
import 'package:contador/domain/models/monthly_budget.dart';
import 'package:contador/domain/use_cases/month_closing_service.dart';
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
  late MonthClosingService service;

  setUp(() {
    budgets = InMemoryBudgetRepository();
    expenses = InMemoryExpenseRepository();
    service = MonthClosingService(
      budgets: budgets,
      expenses: expenses,
      clock: () => DateTime(2026, 9, 1, 8),
    );
  });

  group('oldestUnclosedMonthBefore', () {
    test('returns the oldest open month before the current one', () async {
      budgets.budgets['2026-06'] =
          MonthlyBudget(monthKey: '2026-06', totalBudget: 0, closed: true);
      budgets.budgets['2026-07'] =
          MonthlyBudget(monthKey: '2026-07', totalBudget: 0);
      budgets.budgets['2026-08'] =
          MonthlyBudget(monthKey: '2026-08', totalBudget: 0);
      budgets.budgets['2026-09'] =
          MonthlyBudget(monthKey: '2026-09', totalBudget: 0);

      expect(await service.oldestUnclosedMonthBefore('2026-09'), '2026-07');
    });

    test('returns null when every previous month is closed', () async {
      budgets.budgets['2026-08'] =
          MonthlyBudget(monthKey: '2026-08', totalBudget: 0, closed: true);

      expect(await service.oldestUnclosedMonthBefore('2026-09'), isNull);
    });
  });

  group('closeMonth', () {
    test('closes the month and copies config with positive balance', () async {
      budgets.budgets['2026-08'] = MonthlyBudget(
        monthKey: '2026-08',
        income: 1000,
        additionalIncomes: [AdditionalIncome(label: 'Bono', amount: 200)],
        totalBudget: 800,
        useCategoryBudgets: true,
        categoryBudgets: {'food': 300},
      );
      await expenses.add(_expense(750, DateTime(2026, 8, 12)));

      final summary = await service.closeMonth('2026-08', copyConfig: true);

      expect(summary.balance, 450);
      final august = budgets.budgets['2026-08']!;
      expect(august.closed, isTrue);
      expect(august.closedAt, DateTime(2026, 9, 1, 8));
      expect(august.closingBalance, 450);
      final september = budgets.budgets['2026-09']!;
      expect(september.carryOver, 450);
      expect(september.carryOverFrom, '2026-08');
      expect(september.income, 1000);
      expect(september.totalBudget, 800);
      expect(september.categoryBudgets, {'food': 300});
      expect(september.additionalIncomes, isEmpty);
      expect(september.closed, isFalse);
    });

    test('starts from scratch and carries a negative balance', () async {
      budgets.budgets['2026-08'] =
          MonthlyBudget(monthKey: '2026-08', income: 500, totalBudget: 400);
      await expenses.add(_expense(550, DateTime(2026, 8, 20)));

      await service.closeMonth('2026-08', copyConfig: false);

      final september = budgets.budgets['2026-09']!;
      expect(september.carryOver, -50);
      expect(september.income, 0);
      expect(september.totalBudget, 0);
    });

    test('keeps the config of a next month that already exists', () async {
      budgets.budgets['2026-08'] =
          MonthlyBudget(monthKey: '2026-08', income: 1000, totalBudget: 0);
      budgets.budgets['2026-09'] =
          MonthlyBudget(monthKey: '2026-09', income: 1500, totalBudget: 900);
      await expenses.add(_expense(550, DateTime(2026, 8, 3)));

      await service.closeMonth('2026-08', copyConfig: false);

      final september = budgets.budgets['2026-09']!;
      expect(september.income, 1500);
      expect(september.totalBudget, 900);
      expect(september.carryOver, 450);
    });

    test('balance accumulates the carry over received', () async {
      budgets.budgets['2026-08'] = MonthlyBudget(
          monthKey: '2026-08', income: 1000, totalBudget: 0, carryOver: 100);
      await expenses.add(_expense(750, DateTime(2026, 8, 3)));

      await service.closeMonth('2026-08', copyConfig: true);

      expect(budgets.budgets['2026-09']!.carryOver, 350);
    });
  });

  group('propagateFrom', () {
    test('updates the next month after editing a closed month', () async {
      budgets.budgets['2026-08'] =
          MonthlyBudget(monthKey: '2026-08', income: 1000, totalBudget: 0);
      await expenses.add(_expense(550, DateTime(2026, 8, 3)));
      await service.closeMonth('2026-08', copyConfig: true);

      await expenses.add(_expense(50, DateTime(2026, 8, 30)));
      await service.propagateFrom('2026-08');

      expect(budgets.budgets['2026-08']!.closingBalance, 400);
      expect(budgets.budgets['2026-09']!.carryOver, 400);
    });

    test('chains through consecutive closed months', () async {
      budgets.budgets['2026-07'] =
          MonthlyBudget(monthKey: '2026-07', income: 1000, totalBudget: 0);
      budgets.budgets['2026-08'] =
          MonthlyBudget(monthKey: '2026-08', income: 1000, totalBudget: 0);
      await expenses.add(_expense(750, DateTime(2026, 8, 3)));
      await service.closeMonth('2026-07', copyConfig: false);
      await service.closeMonth('2026-08', copyConfig: false);
      expect(budgets.budgets['2026-09']!.carryOver, 1250);

      await expenses.add(_expense(100, DateTime(2026, 7, 15)));
      await service.propagateFrom('2026-07');

      expect(budgets.budgets['2026-08']!.carryOver, 900);
      expect(budgets.budgets['2026-08']!.closingBalance, 1150);
      expect(budgets.budgets['2026-09']!.carryOver, 1150);
    });

    test('does nothing for an open month', () async {
      budgets.budgets['2026-09'] =
          MonthlyBudget(monthKey: '2026-09', income: 1000, totalBudget: 0);

      await service.propagateFrom('2026-09');

      expect(budgets.saveCount, 0);
    });
  });
}
```

- [ ] **Step 4: Ejecutar y ver que falla**

Run: `flutter test test/domain/use_cases/month_closing_service_test.dart`
Expected: FAIL de compilación (`Target of URI doesn't exist: 'package:contador/domain/use_cases/month_closing_service.dart'`).

- [ ] **Step 5: Implementar el servicio**

`lib/domain/use_cases/month_closing_service.dart`:

```dart
import 'package:contador/data/repositories/budget_repository.dart';
import 'package:contador/data/repositories/expense_repository.dart';
import 'package:contador/domain/models/money.dart';
import 'package:contador/domain/models/month_key.dart';
import 'package:contador/domain/models/month_summary.dart';
import 'package:contador/domain/models/monthly_budget.dart';

/// Cierre de mes y traspaso del saldo al mes siguiente.
class MonthClosingService {
  MonthClosingService({
    required BudgetRepository budgets,
    required ExpenseRepository expenses,
    DateTime Function()? clock,
  })  : _budgets = budgets,
        _expenses = expenses,
        _clock = clock ?? DateTime.now;

  final BudgetRepository _budgets;
  final ExpenseRepository _expenses;
  final DateTime Function() _clock;

  /// Mes configurado más antiguo, anterior a [currentMonthKey], que sigue abierto.
  Future<String?> oldestUnclosedMonthBefore(String currentMonthKey) async {
    final all = await _budgets.getAllBudgets();
    for (final budget in all) {
      if (budget.monthKey.compareTo(currentMonthKey) < 0 && !budget.closed) {
        return budget.monthKey;
      }
    }
    return null;
  }

  Future<MonthSummary> summaryFor(String monthKey) async {
    final budget = await _budgets.getBudget(monthKey);
    final expenses = await _expenses.getMonth(monthKey);
    return MonthSummary.from(
        monthKey: monthKey, budget: budget, expenses: expenses);
  }

  /// Cierra [monthKey] y deja su saldo (positivo o negativo) como saldo
  /// arrastrado del mes siguiente. Si el mes siguiente no existe, lo crea
  /// copiando la configuración ([copyConfig]) o vacío. Si ya existe, conserva
  /// su configuración.
  Future<MonthSummary> closeMonth(String monthKey,
      {required bool copyConfig}) async {
    final budget = await _budgets.getBudget(monthKey) ??
        MonthlyBudget(monthKey: monthKey, totalBudget: 0);
    final summary = await summaryFor(monthKey);
    await _budgets.saveBudget(budget.copyWith(
      closed: true,
      closedAt: _clock(),
      closingBalance: summary.balance,
    ));

    final nextKey = MonthKey.next(monthKey);
    final next = await _budgets.getBudget(nextKey) ??
        (copyConfig
            ? budget.asTemplateFor(nextKey)
            : MonthlyBudget(monthKey: nextKey, totalBudget: 0));
    await _budgets.saveBudget(
        next.copyWith(carryOver: summary.balance, carryOverFrom: monthKey));
    return summary;
  }

  /// Recalcula los saldos cuando cambia algo de [monthKey] ya cerrado
  /// (p. ej. se editó un gasto antiguo), en cadena hacia los meses siguientes.
  Future<void> propagateFrom(String monthKey) async {
    var key = monthKey;
    while (true) {
      final budget = await _budgets.getBudget(key);
      if (budget == null || !budget.closed) return;

      final summary = await summaryFor(key);
      final previousBalance = budget.closingBalance;
      if (previousBalance == null ||
          !Money.isZero(previousBalance - summary.balance)) {
        await _budgets
            .saveBudget(budget.copyWith(closingBalance: summary.balance));
      }

      final nextKey = MonthKey.next(key);
      final next = await _budgets.getBudget(nextKey);
      if (next == null || next.carryOverFrom != key) return;
      if (Money.isZero(next.carryOver - summary.balance)) return;
      await _budgets.saveBudget(next.copyWith(carryOver: summary.balance));
      key = nextKey;
    }
  }
}
```

- [ ] **Step 6: Ejecutar y ver que pasa**

Run: `flutter test test/domain`
Expected: `All tests passed!` (26 tests en total en `test/domain`).

- [ ] **Step 7: Commit**

```bash
git add lib/data/repositories/budget_repository.dart lib/data/repositories/expense_repository.dart lib/domain/use_cases/month_closing_service.dart test/fakes test/domain/use_cases
git commit -m "feat: close months and carry the balance forward"
```

---

### Task 7: Repositorios Firestore y `AppProvider` inyectable (arregla la carrera al cambiar de mes)

**Files:**
- Modify: `lib/data/services/firestore_service.dart` (reemplazo completo)
- Create: `lib/data/repositories/firestore_budget_repository.dart`, `lib/data/repositories/firestore_expense_repository.dart`
- Modify: `lib/ui/core/app_provider.dart` (reemplazo completo), `lib/main.dart` (reemplazo completo)
- Modify: `lib/ui/features/budget_setup/views/budget_setup_screen.dart`, `lib/ui/features/expenses/views/add_expense_screen.dart`, `lib/ui/features/home/views/widgets/recent_expenses.dart`, `lib/ui/features/home/views/widgets/history_tab.dart`
- Test: `test/ui/core/app_provider_test.dart`

**Interfaces:**
- Consumes: interfaces y `MonthClosingService` (Tarea 6), `MonthSummary` (Tarea 5), `MonthlyBudget.withConfigFrom` (Tarea 4).
- Produces (usado por las Tareas 8-11):
  - `AppProvider({required BudgetRepository budgets, required ExpenseRepository expenses, required MonthClosingService closing, DateTime Function()? clock})`
  - Nuevos getters: `String? pendingCloseMonthKey`, `bool isCurrentMonth`, `bool isSelectedMonthClosed`, `int? activeFortnight`, `MonthSummary summary`, `double carryOver`, `double available`, `double balance`
  - Nuevos métodos: `Future<void> refreshPendingClose()`, `Future<void> saveBudgetConfig(MonthlyBudget config)`, `Future<void> addAdditionalIncome(String key, AdditionalIncome income)`, `Future<void> closeMonth(String key, {required bool copyConfig})`
  - Cambios de firma: `saveBudget(MonthlyBudget)` → `saveBudgetConfig(MonthlyBudget)`; `updateExpense(Expense)` → `updateExpense(Expense previous, Expense updated)`; `deleteExpense(String id)` → `deleteExpense(Expense expense)`
  - Se elimina el getter `incomeRemaining` (sin uso; lo sustituye `balance`)
  - `main.dart` registra `Provider<BudgetRepository>` y `Provider<ExpenseRepository>` (el modal de cierre los lee con `context.read`)

- [ ] **Step 1: Escribir el test que falla**

`test/ui/core/app_provider_test.dart`:

```dart
import 'dart:async';

import 'package:contador/domain/models/additional_income.dart';
import 'package:contador/domain/models/expense.dart';
import 'package:contador/domain/models/monthly_budget.dart';
import 'package:contador/domain/use_cases/month_closing_service.dart';
import 'package:contador/ui/core/app_provider.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../fakes/in_memory_repositories.dart';

/// Permite retrasar la lectura de un mes para simular una red lenta.
class _GatedBudgetRepository extends InMemoryBudgetRepository {
  final Map<String, Completer<void>> gates = {};

  @override
  Future<MonthlyBudget?> getBudget(String monthKey) async {
    await gates[monthKey]?.future;
    return super.getBudget(monthKey);
  }
}

Expense _expense(double amount, DateTime date) => Expense(
      id: '',
      amount: amount,
      categoryId: 'food',
      description: '',
      date: date,
    );

void main() {
  late _GatedBudgetRepository budgets;
  late InMemoryExpenseRepository expenses;
  late AppProvider app;

  setUp(() {
    budgets = _GatedBudgetRepository();
    expenses = InMemoryExpenseRepository();
    DateTime clock() => DateTime(2026, 9, 10);
    app = AppProvider(
      budgets: budgets,
      expenses: expenses,
      closing: MonthClosingService(
          budgets: budgets, expenses: expenses, clock: clock),
      clock: clock,
    );
  });

  tearDown(() => app.dispose());

  Future<void> start() async {
    await app.init();
    await pumpEventQueue();
  }

  test('balance includes the carry over of the month', () async {
    budgets.budgets['2026-09'] = MonthlyBudget(
        monthKey: '2026-09', income: 1000, totalBudget: 0, carryOver: 450);
    await expenses.add(_expense(200, DateTime(2026, 9, 3)));

    await start();

    expect(app.loading, isFalse);
    expect(app.carryOver, 450);
    expect(app.available, 1450);
    expect(app.balance, 1250);
  });

  test('switching months quickly keeps the last selected month', () async {
    budgets.budgets['2026-08'] =
        MonthlyBudget(monthKey: '2026-08', totalBudget: 800);
    budgets.budgets['2026-07'] =
        MonthlyBudget(monthKey: '2026-07', totalBudget: 700);
    await start();

    budgets.gates['2026-08'] = Completer<void>();
    final slow = app.changeMonth(DateTime(2026, 8));
    await app.changeMonth(DateTime(2026, 7));
    budgets.gates['2026-08']!.complete();
    await slow;
    await pumpEventQueue();

    expect(app.monthKey, '2026-07');
    expect(app.budget?.totalBudget, 700);
  });

  test('activeFortnight only exists for the current month', () async {
    await start();
    expect(app.activeFortnight, 1);

    await app.changeMonth(DateTime(2026, 8));

    expect(app.activeFortnight, isNull);
  });

  test('detects and closes the pending previous month', () async {
    budgets.budgets['2026-08'] =
        MonthlyBudget(monthKey: '2026-08', income: 1000, totalBudget: 0);
    await expenses.add(_expense(600, DateTime(2026, 8, 20)));
    await start();
    expect(app.pendingCloseMonthKey, '2026-08');

    await app.closeMonth('2026-08', copyConfig: true);

    expect(app.pendingCloseMonthKey, isNull);
    expect(app.carryOver, 400);
    expect(app.income, 1000);
  });

  test('editing an expense of a closed month updates the carry over',
      () async {
    budgets.budgets['2026-08'] =
        MonthlyBudget(monthKey: '2026-08', income: 1000, totalBudget: 0);
    await expenses.add(_expense(600, DateTime(2026, 8, 20)));
    await start();
    await app.closeMonth('2026-08', copyConfig: true);

    final august = expenses.all.single;
    await app.updateExpense(august, august.copyWith(amount: 700));

    expect(app.carryOver, 300);
  });

  test('adding an extra income to a closed month raises the carry over',
      () async {
    budgets.budgets['2026-08'] =
        MonthlyBudget(monthKey: '2026-08', income: 1000, totalBudget: 0);
    await start();
    await app.closeMonth('2026-08', copyConfig: false);

    await app.addAdditionalIncome(
        '2026-08', AdditionalIncome(label: 'Reembolso', amount: 25));

    expect(app.carryOver, 1025);
  });

  test('saving the budget config keeps the carry over', () async {
    budgets.budgets['2026-09'] = MonthlyBudget(
      monthKey: '2026-09',
      income: 1000,
      totalBudget: 800,
      carryOver: 450,
      carryOverFrom: '2026-08',
    );
    await start();

    await app.saveBudgetConfig(
        MonthlyBudget(monthKey: '2026-09', income: 2000, totalBudget: 900));

    expect(app.budget?.income, 2000);
    expect(app.carryOver, 450);
  });
}
```

- [ ] **Step 2: Ejecutar y ver que falla**

Run: `flutter test test/ui/core/app_provider_test.dart`
Expected: FAIL de compilación (`No named parameter with the name 'budgets'`).

- [ ] **Step 3: Reescribir `FirestoreService` como proveedor de referencias**

`lib/data/services/firestore_service.dart`:

```dart
import 'package:cloud_firestore/cloud_firestore.dart';

/// Referencias a las colecciones de Firestore del usuario.
class FirestoreService {
  FirestoreService(this._db);

  final FirebaseFirestore _db;

  // Usamos un ID fijo de "usuario" para el desarrollo.
  // Cuando añadas autenticación real, sustitúyelo por el UID del usuario.
  static const String _userId = 'local_user';

  DocumentReference<Map<String, dynamic>> get _user =>
      _db.collection('users').doc(_userId);

  CollectionReference<Map<String, dynamic>> get budgets =>
      _user.collection('budgets');

  CollectionReference<Map<String, dynamic>> get expenses =>
      _user.collection('expenses');
}
```

- [ ] **Step 4: Crear los repositorios Firestore**

`lib/data/repositories/firestore_budget_repository.dart`:

```dart
import 'package:contador/data/repositories/budget_repository.dart';
import 'package:contador/data/services/firestore_service.dart';
import 'package:contador/domain/models/monthly_budget.dart';

class FirestoreBudgetRepository implements BudgetRepository {
  FirestoreBudgetRepository(this._service);

  final FirestoreService _service;

  @override
  Future<MonthlyBudget?> getBudget(String monthKey) async {
    final doc = await _service.budgets.doc(monthKey).get();
    final data = doc.data();
    if (!doc.exists || data == null) return null;
    return MonthlyBudget.fromMap(monthKey, data);
  }

  @override
  Future<void> saveBudget(MonthlyBudget budget) =>
      _service.budgets.doc(budget.monthKey).set(budget.toMap());

  @override
  Future<List<MonthlyBudget>> getAllBudgets() async {
    final snap = await _service.budgets.get();
    return snap.docs
        .map((doc) => MonthlyBudget.fromMap(doc.id, doc.data()))
        .toList()
      ..sort((a, b) => a.monthKey.compareTo(b.monthKey));
  }
}
```

`lib/data/repositories/firestore_expense_repository.dart`:

```dart
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:contador/data/repositories/expense_repository.dart';
import 'package:contador/data/services/firestore_service.dart';
import 'package:contador/domain/models/expense.dart';
import 'package:contador/domain/models/month_key.dart';

class FirestoreExpenseRepository implements ExpenseRepository {
  FirestoreExpenseRepository(this._service);

  final FirestoreService _service;

  Query<Map<String, dynamic>> _monthQuery(String monthKey) => _service.expenses
      .where('date',
          isGreaterThanOrEqualTo:
              Timestamp.fromDate(MonthKey.firstDay(monthKey)))
      .where('date',
          isLessThan: Timestamp.fromDate(MonthKey.endExclusive(monthKey)))
      .orderBy('date', descending: true);

  @override
  Stream<List<Expense>> watchMonth(String monthKey) => _monthQuery(monthKey)
      .snapshots()
      .map((snap) => snap.docs.map(Expense.fromDoc).toList());

  @override
  Future<List<Expense>> getMonth(String monthKey) async {
    final snap = await _monthQuery(monthKey).get();
    return snap.docs.map(Expense.fromDoc).toList();
  }

  @override
  Future<void> add(Expense expense) async {
    await _service.expenses.add(expense.toMap());
  }

  @override
  Future<void> update(Expense expense) =>
      _service.expenses.doc(expense.id).update(expense.toMap());

  @override
  Future<void> delete(String id) => _service.expenses.doc(id).delete();
}
```

- [ ] **Step 5: Reescribir `AppProvider`**

`lib/ui/core/app_provider.dart`:

```dart
import 'dart:async';

import 'package:contador/data/repositories/budget_repository.dart';
import 'package:contador/data/repositories/expense_repository.dart';
import 'package:contador/domain/models/additional_income.dart';
import 'package:contador/domain/models/expense.dart';
import 'package:contador/domain/models/month_key.dart';
import 'package:contador/domain/models/month_summary.dart';
import 'package:contador/domain/models/monthly_budget.dart';
import 'package:contador/domain/use_cases/month_closing_service.dart';
import 'package:flutter/foundation.dart';

class AppProvider extends ChangeNotifier {
  AppProvider({
    required BudgetRepository budgets,
    required ExpenseRepository expenses,
    required MonthClosingService closing,
    DateTime Function()? clock,
  })  : _budgets = budgets,
        _expensesRepo = expenses,
        _closing = closing,
        _clock = clock ?? DateTime.now {
    final now = _clock();
    _selectedMonth = DateTime(now.year, now.month);
  }

  final BudgetRepository _budgets;
  final ExpenseRepository _expensesRepo;
  final MonthClosingService _closing;
  final DateTime Function() _clock;

  late DateTime _selectedMonth;
  MonthlyBudget? _budget;
  List<Expense> _expenses = [];
  bool _loading = true;
  StreamSubscription<List<Expense>>? _expensesSub;
  int _loadGeneration = 0;
  String? _pendingCloseMonthKey;

  DateTime get selectedMonth => _selectedMonth;
  MonthlyBudget? get budget => _budget;
  List<Expense> get expenses => _expenses;
  bool get loading => _loading;

  String get monthKey => MonthKey.of(_selectedMonth);

  /// Mes anterior más antiguo que sigue sin cerrar, o `null`.
  String? get pendingCloseMonthKey => _pendingCloseMonthKey;

  bool get isCurrentMonth => monthKey == MonthKey.of(_clock());

  bool get isSelectedMonthClosed => _budget?.closed ?? false;

  /// Quincena en curso (1 o 2). Solo existe cuando se ve el mes actual.
  int? get activeFortnight {
    if (!isCurrentMonth) return null;
    return _clock().day <= 15 ? 1 : 2;
  }

  // ─── Saldo ────────────────────────────────────────────────────────────────

  MonthSummary get summary => MonthSummary.from(
      monthKey: monthKey, budget: _budget, expenses: _expenses);

  double get carryOver => _budget?.carryOver ?? 0.0;

  /// Saldo anterior + ingresos del mes.
  double get available => summary.available;

  /// Saldo anterior + ingresos − gastado. Es lo que pasa al mes siguiente.
  double get balance => summary.balance;

  // ─── Income ───────────────────────────────────────────────────────────────

  double get income => _budget?.income ?? 0.0;
  double get incomeCash => _budget?.incomeCash ?? 0.0;
  double get incomeBank => _budget?.incomeBank ?? 0.0;
  bool get splitIncome => _budget?.splitIncome ?? false;

  List<AdditionalIncome> get additionalIncomes =>
      _budget?.additionalIncomes ?? [];

  double get totalAdditionalIncome =>
      additionalIncomes.fold(0.0, (s, e) => s + e.amount);
  double get totalIncome => income + totalAdditionalIncome;

  // ─── Totals ──────────────────────────────────────────────────────────────

  double get totalSpent =>
      _expenses.fold(0.0, (sum, e) => sum + e.amount);

  double get totalBudget => _budget?.totalBudget ?? 0.0;

  /// Positivo = queda presupuesto. Negativo = pasado de presupuesto.
  double get remaining => totalBudget - totalSpent;

  bool get isOverBudget => remaining < 0;

  double get progressRatio =>
      totalBudget > 0 ? (totalSpent / totalBudget).clamp(0.0, 1.0) : 0.0;

  // ─── Per category ────────────────────────────────────────────────────────

  double spentByCategory(String categoryId) =>
      _expenses
          .where((e) => e.categoryId == categoryId)
          .fold(0.0, (s, e) => s + e.amount);

  double budgetForCategory(String categoryId) =>
      _budget?.categoryBudgets[categoryId] ?? 0.0;

  /// Presupuesto de categoría para una quincena concreta.
  /// Si no hay valores por quincena, reparte el total a la mitad.
  double categoryBudgetF(String categoryId, int fortnight) {
    if (fortnight == 1) {
      final v = _budget?.categoryBudgetsF1[categoryId] ?? 0.0;
      if (v > 0) return v;
    } else {
      final v = _budget?.categoryBudgetsF2[categoryId] ?? 0.0;
      if (v > 0) return v;
    }
    // Fallback: mitad del presupuesto total de la categoría
    return budgetForCategory(categoryId) / 2;
  }

  double remainingForCategory(String categoryId) =>
      budgetForCategory(categoryId) - spentByCategory(categoryId);

  double categoryProgressRatio(String categoryId) {
    final b = budgetForCategory(categoryId);
    if (b <= 0) return 0.0;
    return (spentByCategory(categoryId) / b).clamp(0.0, 1.0);
  }

  // ─── Quincenas ───────────────────────────────────────────────────────────

  bool get splitByFortnight => _budget?.splitByFortnight ?? false;

  double fortnightSpent(int f) => _expenses
      .where((e) => f == 1 ? e.date.day <= 15 : e.date.day > 15)
      .fold(0.0, (s, e) => s + e.amount);

  double spentByCategoryInFortnight(String categoryId, int f) => _expenses
      .where((e) =>
          e.categoryId == categoryId &&
          (f == 1 ? e.date.day <= 15 : e.date.day > 15))
      .fold(0.0, (s, e) => s + e.amount);

  double fortnightBudget(int f) =>
      _budget?.fortnightBudgets[f.toString()] ?? 0.0;

  double fortnightRemaining(int f) => fortnightBudget(f) - fortnightSpent(f);

  double fortnightProgressRatio(int f) {
    final b = fortnightBudget(f);
    if (b <= 0) return 0.0;
    return (fortnightSpent(f) / b).clamp(0.0, 1.0);
  }

  // ─── Init & Load ─────────────────────────────────────────────────────────

  Future<void> init() async {
    await _loadMonth();
    await refreshPendingClose();
  }

  Future<void> refreshPendingClose() async {
    _pendingCloseMonthKey =
        await _closing.oldestUnclosedMonthBefore(MonthKey.of(_clock()));
    notifyListeners();
  }

  Future<void> _loadMonth() async {
    // Cada carga tiene un número; si mientras tanto empezó otra (cambio
    // rápido de mes), el resultado de la anterior se descarta.
    final generation = ++_loadGeneration;
    final key = monthKey;
    _loading = true;
    _budget = null;
    _expenses = [];
    await _expensesSub?.cancel();
    _expensesSub = null;
    notifyListeners();

    final budget = await _budgets.getBudget(key);
    if (generation != _loadGeneration) return;
    _budget = budget;
    _expensesSub = _expensesRepo.watchMonth(key).listen(
      (list) {
        _expenses = list;
        _loading = false;
        notifyListeners();
      },
      onError: (Object _) {
        _loading = false;
        notifyListeners();
      },
    );
  }

  Future<void> changeMonth(DateTime month) async {
    _selectedMonth = DateTime(month.year, month.month);
    await _loadMonth();
  }

  // ─── Budget ───────────────────────────────────────────────────────────────

  /// Guarda la configuración editada conservando el saldo arrastrado y el
  /// estado de cierre del mes.
  Future<void> saveBudgetConfig(MonthlyBudget config) async {
    final key = config.monthKey;
    final stored = await _budgets.getBudget(key) ??
        MonthlyBudget(monthKey: key, totalBudget: 0);
    await _budgets.saveBudget(stored.withConfigFrom(config));
    await _afterMonthChanged(key);
  }

  Future<void> addAdditionalIncome(String key, AdditionalIncome income) async {
    final stored = await _budgets.getBudget(key) ??
        MonthlyBudget(monthKey: key, totalBudget: 0);
    await _budgets.saveBudget(stored.copyWith(
        additionalIncomes: [...stored.additionalIncomes, income]));
    await _afterMonthChanged(key);
  }

  Future<void> closeMonth(String key, {required bool copyConfig}) async {
    await _closing.closeMonth(key, copyConfig: copyConfig);
    await _reloadBudget();
    await refreshPendingClose();
  }

  // ─── Expenses ────────────────────────────────────────────────────────────

  Future<void> addExpense(Expense expense) async {
    await _expensesRepo.add(expense);
    await _afterMonthChanged(MonthKey.of(expense.date));
  }

  Future<void> updateExpense(Expense previous, Expense updated) async {
    await _expensesRepo.update(updated);
    final keys = {MonthKey.of(previous.date), MonthKey.of(updated.date)}
        .toList()
      ..sort();
    for (final key in keys) {
      await _afterMonthChanged(key);
    }
  }

  Future<void> deleteExpense(Expense expense) async {
    await _expensesRepo.delete(expense.id);
    await _afterMonthChanged(MonthKey.of(expense.date));
  }

  /// Tras cambiar datos de [key]: recalcula saldos de meses cerrados y
  /// refresca el presupuesto visible (su saldo arrastrado pudo cambiar).
  Future<void> _afterMonthChanged(String key) async {
    await _closing.propagateFrom(key);
    await _reloadBudget();
  }

  Future<void> _reloadBudget() async {
    final generation = _loadGeneration;
    final budget = await _budgets.getBudget(monthKey);
    if (generation != _loadGeneration) return;
    _budget = budget;
    notifyListeners();
  }

  @override
  void dispose() {
    _expensesSub?.cancel();
    super.dispose();
  }
}
```

- [ ] **Step 6: Inyectar dependencias en `main.dart`**

`lib/main.dart`:

```dart
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:contador/data/repositories/budget_repository.dart';
import 'package:contador/data/repositories/expense_repository.dart';
import 'package:contador/data/repositories/firestore_budget_repository.dart';
import 'package:contador/data/repositories/firestore_expense_repository.dart';
import 'package:contador/data/services/firestore_service.dart';
import 'package:contador/domain/use_cases/month_closing_service.dart';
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
  ));
}

class MyApp extends StatelessWidget {
  const MyApp({super.key, required this.budgets, required this.expenses});

  final BudgetRepository budgets;
  final ExpenseRepository expenses;

  @override
  Widget build(BuildContext context) {
    return MultiProvider(
      providers: [
        Provider<BudgetRepository>.value(value: budgets),
        Provider<ExpenseRepository>.value(value: expenses),
        ChangeNotifierProvider(
          create: (_) => AppProvider(
            budgets: budgets,
            expenses: expenses,
            closing: MonthClosingService(budgets: budgets, expenses: expenses),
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

- [ ] **Step 7: Actualizar las llamadas con firma nueva**

En `lib/ui/features/budget_setup/views/budget_setup_screen.dart` (dentro de `_save`), reemplaza:

```dart
    await provider.saveBudget(MonthlyBudget(
```

por:

```dart
    await provider.saveBudgetConfig(MonthlyBudget(
```

En `lib/ui/features/expenses/views/add_expense_screen.dart`, reemplaza:

```dart
      await provider.updateExpense(
        widget.existing!.copyWith(
```

por:

```dart
      await provider.updateExpense(
        widget.existing!,
        widget.existing!.copyWith(
```

En el mismo archivo, en el diálogo de borrado (arregla también `use_build_context_synchronously`), reemplaza `builder: (_) => AlertDialog(` por `builder: (dialogContext) => AlertDialog(`; `onPressed: () => Navigator.pop(context, false),` por `onPressed: () => Navigator.pop(dialogContext, false),`; `onPressed: () => Navigator.pop(context, true),` por `onPressed: () => Navigator.pop(dialogContext, true),`; y el bloque:

```dart
                if (confirm == true && mounted) {
                  context
                      .read<AppProvider>()
                      .deleteExpense(widget.existing!.id);
                  Navigator.pop(context);
                }
```

por:

```dart
                if (confirm != true || !context.mounted) return;
                final provider = context.read<AppProvider>();
                final navigator = Navigator.of(context);
                await provider.deleteExpense(widget.existing!);
                navigator.pop();
```

En `lib/ui/features/home/views/widgets/recent_expenses.dart`, reemplaza `onDelete: () => provider.deleteExpense(e.id),` por `onDelete: () => provider.deleteExpense(e),`.

En `lib/ui/features/home/views/widgets/history_tab.dart`:
- `onDelete: () => p.deleteExpense(e.id),` → `onDelete: () => p.deleteExpense(e),`
- `final Map<String, List<dynamic>> grouped = {};` → `final Map<String, List<Expense>> grouped = {};`
- `.fold(0.0, (s, e) => s + (e.amount as double));` → `.fold(0.0, (s, e) => s + e.amount);`

- [ ] **Step 8: Ejecutar tests y analizador**

Run: `flutter test test/ui/core/app_provider_test.dart`
Expected: `All tests passed!` (7 tests).

Run: `flutter analyze 2>&1 | grep -E "^\s*(error|warning)" || echo OK`
Expected: `OK`

- [ ] **Step 9: Commit**

```bash
git add -A lib test
git commit -m "feat: inject repositories into AppProvider and fix month switch race"
```

---

### Task 8: `AddExpenseScreen` usa la fecha del mes que se está viendo

**Files:**
- Modify: `lib/ui/features/expenses/views/add_expense_screen.dart`
- Test: `test/ui/features/expenses/add_expense_screen_test.dart`

**Interfaces:**
- Consumes: `MonthKey` (Tarea 3), `AppProvider.selectedMonth`.
- Produces: `AddExpenseScreen({Key? key, Expense? existing, DateTime? initialDate})` y `static DateTime AddExpenseScreen.defaultDateFor(DateTime viewedMonth, DateTime now)` (lo usa el modal de cierre en la Tarea 11).

- [ ] **Step 1: Escribir el test que falla**

`test/ui/features/expenses/add_expense_screen_test.dart`:

```dart
import 'package:contador/ui/features/expenses/views/add_expense_screen.dart';
import 'package:flutter_test/flutter_test.dart';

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
}
```

- [ ] **Step 2: Ejecutar y ver que falla**

Run: `flutter test test/ui/features/expenses/add_expense_screen_test.dart`
Expected: FAIL de compilación (`Member not found: 'AddExpenseScreen.defaultDateFor'`).

- [ ] **Step 3: Implementar**

En `lib/ui/features/expenses/views/add_expense_screen.dart`:

Añade el import después de `import 'package:contador/domain/models/expense.dart';`:

```dart
import 'package:contador/domain/models/month_key.dart';
```

Reemplaza:

```dart
  final Expense? existing;

  const AddExpenseScreen({super.key, this.existing});
```

por:

```dart
  final Expense? existing;

  /// Fecha propuesta para un gasto nuevo (p. ej. desde el cierre de un mes).
  final DateTime? initialDate;

  const AddExpenseScreen({super.key, this.existing, this.initialDate});

  /// Fecha por defecto de un gasto nuevo: ahora si se ve el mes actual; si se
  /// ve un mes pasado, su último día, para que el gasto quede en ese mes.
  static DateTime defaultDateFor(DateTime viewedMonth, DateTime now) {
    if (viewedMonth.year == now.year && viewedMonth.month == now.month) {
      return now;
    }
    final last = MonthKey.lastDay(MonthKey.of(viewedMonth));
    return DateTime(last.year, last.month, last.day, 12);
  }
```

En `initState`, reemplaza `      _selectedDate = DateTime.now();` por:

```dart
      _selectedDate = widget.initialDate ??
          AddExpenseScreen.defaultDateFor(
              context.read<AppProvider>().selectedMonth, DateTime.now());
```

En `_pickDate`, reemplaza `      setState(() => _selectedDate = picked);` por:

```dart
      // Conserva la hora: el detalle del día agrupa por franja horaria.
      setState(() => _selectedDate = DateTime(picked.year, picked.month,
          picked.day, _selectedDate.hour, _selectedDate.minute));
```

- [ ] **Step 4: Ejecutar y ver que pasa**

Run: `flutter test test/ui/features/expenses/add_expense_screen_test.dart`
Expected: `All tests passed!` (2 tests).

Run: `flutter analyze 2>&1 | grep -E "^\s*(error|warning)" || echo OK`
Expected: `OK`

- [ ] **Step 5: Commit**

```bash
git add lib/ui/features/expenses/views/add_expense_screen.dart test/ui/features/expenses
git commit -m "fix: default new expenses to the month being viewed and keep time on date change"
```

---

### Task 9: El inicio muestra el saldo con arrastre y la quincena correcta

**Files:**
- Modify: `lib/ui/features/home/views/widgets/hero_section.dart`

**Interfaces:**
- Consumes: `AppProvider.carryOver`, `.available`, `.balance`, `.activeFortnight` (Tarea 7).
- Produces: clase privada `_HeroFigure({required String label, required double amount, required Color color})` en el mismo archivo.

- [ ] **Step 1: Reemplazar el cálculo del hero**

En `hero_section.dart`, reemplaza:

```dart
    final totalIncome = provider.totalIncome;
    final spent = provider.totalSpent;
    final incomeRemaining = totalIncome - spent;         // ← el gran número: baja al gastar
    final hasBudget = provider.totalBudget > 0;
    final byFortnight = provider.splitByFortnight;
    final additionalCount = provider.additionalIncomes.length;

    // Quincena activa
    final int activeFortnight = DateTime.now().day <= 15 ? 1 : 2;
```

por:

```dart
    final carryOver = provider.carryOver;
    final totalIncome = provider.totalIncome;
    final available = provider.available;
    final spent = provider.totalSpent;
    final incomeRemaining = provider.balance; // saldo anterior + ingresos − gastado
    final hasBudget = provider.totalBudget > 0;
    final additionalCount = provider.additionalIncomes.length;

    // Solo hay quincena en curso cuando se ve el mes actual; en meses pasados
    // se muestra el mes completo.
    final int? currentFortnight = provider.activeFortnight;
    final byFortnight = provider.splitByFortnight && currentFortnight != null;
    final int activeFortnight = currentFortnight ?? 1;
```

- [ ] **Step 2: Cambiar la etiqueta y la condición del número grande**

Reemplaza `            'INGRESO DISPONIBLE',` por `            'SALDO DISPONIBLE',`.

Reemplaza:

```dart
                totalIncome > 0
                    ? '${incomeIsNegative
```

por:

```dart
                available != 0 || spent > 0
                    ? '${incomeIsNegative
```

- [ ] **Step 3: Mostrar el desglose con el saldo anterior**

Reemplaza el bloque completo:

```dart
          // ── Referencia: ingreso total + gastado ────────────────────────
          if (totalIncome > 0 && spent > 0) ...[
            const SizedBox(height: 4),
            Wrap(
              spacing: 6,
              runSpacing: 2,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [
                Text(
                  'de ${AppTheme.formatCurrency(totalIncome)}',
                  style: TextStyle(color: AppTheme.textSecondary.withOpacity(0.55), fontSize: 12),
                ),
                Container(width: 3, height: 3, decoration: BoxDecoration(color: AppTheme.border, shape: BoxShape.circle)),
                Text(
                  '-${AppTheme.formatCurrency(spent)} gastado',
                  style: TextStyle(color: AppTheme.danger.withOpacity(0.65), fontSize: 12),
                ),
              ],
            ),
          ],
```

por:

```dart
          // ── Desglose: saldo anterior + ingresos − gastado ──────────────
          if (available != 0 || spent > 0) ...[
            const SizedBox(height: 4),
            Wrap(
              spacing: 10,
              runSpacing: 2,
              children: [
                if (carryOver != 0)
                  _HeroFigure(
                    label: 'saldo anterior',
                    amount: carryOver,
                    color: carryOver < 0 ? AppTheme.danger : AppTheme.income,
                  ),
                if (totalIncome > 0)
                  _HeroFigure(
                    label: 'ingresos',
                    amount: totalIncome,
                    color: AppTheme.textSecondary,
                  ),
                if (spent > 0)
                  _HeroFigure(
                    label: 'gastado',
                    amount: -spent,
                    color: AppTheme.danger,
                  ),
              ],
            ),
          ],
```

Justo antes de `class _InfoPill extends StatelessWidget {`, añade:

```dart
class _HeroFigure extends StatelessWidget {
  const _HeroFigure({
    required this.label,
    required this.amount,
    required this.color,
  });

  final String label;
  final double amount;
  final Color color;

  @override
  Widget build(BuildContext context) {
    final sign = amount < 0 ? '-' : '+';
    return Text(
      '$sign${AppTheme.formatCurrency(amount.abs())} $label',
      style: TextStyle(color: color.withValues(alpha: 0.75), fontSize: 12),
    );
  }
}

```

- [ ] **Step 4: Verificar**

Run: `flutter analyze 2>&1 | grep -E "^\s*(error|warning)" || echo OK`
Expected: `OK`

Run: `flutter test`
Expected: `All tests passed!`

- [ ] **Step 5: Commit**

```bash
git add lib/ui/features/home/views/widgets/hero_section.dart
git commit -m "feat: show carried balance on home and fix fortnight for past months"
```

---

### Task 10: `MonthCloseViewModel`

**Files:**
- Create: `lib/ui/features/month_close/view_models/month_close_view_model.dart`
- Test: `test/ui/features/month_close/month_close_view_model_test.dart`

**Interfaces:**
- Consumes: `BudgetRepository`, `ExpenseRepository`, `AppProvider.addAdditionalIncome`, `AppProvider.closeMonth`, `MonthSummary`, `MonthKey`.
- Produces: `MonthCloseViewModel({required String monthKey, required BudgetRepository budgets, required ExpenseRepository expenses, required AppProvider app})` con `String monthKey`, `String nextMonthKey`, `bool loading`, `bool closing`, `bool copyConfig`, `String? error`, `bool alreadyClosed`, `bool asksForConfig`, `List<AdditionalIncome> additionalIncomes`, `MonthSummary summary`, `Future<void> load()`, `void setCopyConfig(bool)`, `Future<void> addIncome(String label, double amount)`, `Future<bool> confirmClose()`.

- [ ] **Step 1: Escribir el test que falla**

`test/ui/features/month_close/month_close_view_model_test.dart`:

```dart
import 'package:contador/domain/models/expense.dart';
import 'package:contador/domain/models/monthly_budget.dart';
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
  late AppProvider app;

  setUp(() {
    budgets = InMemoryBudgetRepository();
    expenses = InMemoryExpenseRepository();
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
        monthKey: '2026-08', budgets: budgets, expenses: expenses, app: app);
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
}
```

(El último `expect` documenta que el ViewModel no recarga el presupuesto después de cerrar: el modal se cierra en ese momento.)

- [ ] **Step 2: Ejecutar y ver que falla**

Run: `flutter test test/ui/features/month_close/month_close_view_model_test.dart`
Expected: FAIL de compilación (`Target of URI doesn't exist`).

- [ ] **Step 3: Implementar**

`lib/ui/features/month_close/view_models/month_close_view_model.dart`:

```dart
import 'dart:async';

import 'package:contador/data/repositories/budget_repository.dart';
import 'package:contador/data/repositories/expense_repository.dart';
import 'package:contador/domain/models/additional_income.dart';
import 'package:contador/domain/models/expense.dart';
import 'package:contador/domain/models/month_key.dart';
import 'package:contador/domain/models/month_summary.dart';
import 'package:contador/domain/models/monthly_budget.dart';
import 'package:contador/ui/core/app_provider.dart';
import 'package:flutter/foundation.dart';

/// Estado del resumen de cierre de un mes.
class MonthCloseViewModel extends ChangeNotifier {
  MonthCloseViewModel({
    required this.monthKey,
    required BudgetRepository budgets,
    required ExpenseRepository expenses,
    required AppProvider app,
  })  : _budgets = budgets,
        _expenses = expenses,
        _app = app;

  final String monthKey;
  final BudgetRepository _budgets;
  final ExpenseRepository _expenses;
  final AppProvider _app;

  MonthlyBudget? _budget;
  List<Expense> _monthExpenses = const [];
  StreamSubscription<List<Expense>>? _sub;
  bool _loading = true;
  bool _closing = false;
  bool _copyConfig = true;
  bool _nextMonthExists = false;
  String? _error;
  bool _disposed = false;

  String get nextMonthKey => MonthKey.next(monthKey);
  bool get loading => _loading;
  bool get closing => _closing;
  bool get copyConfig => _copyConfig;
  String? get error => _error;
  bool get alreadyClosed => _budget?.closed ?? false;

  /// Solo se pregunta qué configuración usar si el mes siguiente no existe.
  bool get asksForConfig => !alreadyClosed && !_nextMonthExists;

  List<AdditionalIncome> get additionalIncomes =>
      _budget?.additionalIncomes ?? const [];

  MonthSummary get summary => MonthSummary.from(
      monthKey: monthKey, budget: _budget, expenses: _monthExpenses);

  Future<void> load() async {
    _nextMonthExists = await _budgets.getBudget(nextMonthKey) != null;
    await _reloadBudget();
    _sub = _expenses.watchMonth(monthKey).listen((list) {
      _monthExpenses = list;
      _loading = false;
      _notify();
    });
  }

  void setCopyConfig(bool value) {
    _copyConfig = value;
    _notify();
  }

  Future<void> addIncome(String label, double amount) async {
    await _app.addAdditionalIncome(
        monthKey, AdditionalIncome(label: label, amount: amount));
    await _reloadBudget();
  }

  /// Cierra el mes. Devuelve `false` si falló; el motivo queda en [error].
  Future<bool> confirmClose() async {
    if (alreadyClosed) return true;
    _closing = true;
    _error = null;
    _notify();
    try {
      await _app.closeMonth(monthKey, copyConfig: _copyConfig);
      return true;
    } catch (_) {
      _error = 'No se pudo cerrar el mes. Revisa tu conexión e inténtalo de nuevo.';
      return false;
    } finally {
      _closing = false;
      _notify();
    }
  }

  Future<void> _reloadBudget() async {
    _budget = await _budgets.getBudget(monthKey);
    _notify();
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

- [ ] **Step 4: Ejecutar y ver que pasa**

Run: `flutter test test/ui/features/month_close/month_close_view_model_test.dart`
Expected: `All tests passed!` (4 tests).

- [ ] **Step 5: Commit**

```bash
git add lib/ui/features/month_close/view_models test/ui/features/month_close/month_close_view_model_test.dart
git commit -m "feat: add month close view model"
```

---

### Task 11: Modal de cierre, apertura automática, banner y menú

**Files:**
- Create: `lib/ui/features/month_close/views/month_close_sheet.dart`, `lib/ui/features/home/views/widgets/month_status_banner.dart`
- Modify: `lib/ui/features/home/views/home_screen.dart`, `lib/ui/features/home/views/widgets/hero_section.dart`, `lib/ui/features/home/views/widgets/app_drawer.dart`
- Test: `test/ui/features/month_close/month_close_sheet_test.dart`

**Interfaces:**
- Consumes: `MonthCloseViewModel` (Tarea 10), `AddExpenseScreen(initialDate:)` (Tarea 8), `AppProvider.pendingCloseMonthKey`, `.isSelectedMonthClosed`, `.isCurrentMonth`, `.balance`, `.available`, `.monthKey` (Tarea 7), `Provider<BudgetRepository>` y `Provider<ExpenseRepository>` (Tarea 7, `main.dart`).
- Produces: `static Future<bool?> MonthCloseSheet.show(BuildContext context, String monthKey)`, que devuelve `true` si el mes quedó cerrado. El botón de confirmar tiene `Key('month-close-confirm')`.

- [ ] **Step 1: Escribir el test de widget que falla**

`test/ui/features/month_close/month_close_sheet_test.dart`:

```dart
import 'package:contador/data/repositories/budget_repository.dart';
import 'package:contador/data/repositories/expense_repository.dart';
import 'package:contador/domain/models/expense.dart';
import 'package:contador/domain/models/monthly_budget.dart';
import 'package:contador/domain/use_cases/month_closing_service.dart';
import 'package:contador/ui/core/app_provider.dart';
import 'package:contador/ui/features/month_close/views/month_close_sheet.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:provider/provider.dart';

import '../../../fakes/in_memory_repositories.dart';

void main() {
  setUpAll(() => initializeDateFormatting('es_ES'));

  testWidgets('shows the leftover and carries it when closing',
      (tester) async {
    final budgets = InMemoryBudgetRepository();
    final expenses = InMemoryExpenseRepository();
    DateTime clock() => DateTime(2026, 9, 2);
    final app = AppProvider(
      budgets: budgets,
      expenses: expenses,
      closing: MonthClosingService(
          budgets: budgets, expenses: expenses, clock: clock),
      clock: clock,
    );
    addTearDown(app.dispose);
    budgets.budgets['2026-08'] =
        MonthlyBudget(monthKey: '2026-08', income: 1000, totalBudget: 800);
    await expenses.add(Expense(
      id: '',
      amount: 550,
      categoryId: 'food',
      description: 'Súper',
      date: DateTime(2026, 8, 10),
    ));

    await tester.pumpWidget(MultiProvider(
      providers: [
        Provider<BudgetRepository>.value(value: budgets),
        Provider<ExpenseRepository>.value(value: expenses),
        ChangeNotifierProvider<AppProvider>.value(value: app),
      ],
      child: MaterialApp(
        home: Builder(
          builder: (context) => Scaffold(
            body: TextButton(
              onPressed: () => MonthCloseSheet.show(context, '2026-08'),
              child: const Text('abrir'),
            ),
          ),
        ),
      ),
    ));
    await tester.tap(find.text('abrir'));
    await tester.pumpAndSettle();

    expect(find.text('Te sobraron'), findsOneWidget);
    expect(find.text(r'$450.00'), findsOneWidget);
    await tester.scrollUntilVisible(
      find.text('Usar la misma configuración'),
      200,
      scrollable: find.byType(Scrollable).last,
    );

    await tester.tap(find.byKey(const Key('month-close-confirm')));
    await tester.pumpAndSettle();

    expect(find.text('Te sobraron'), findsNothing);
    expect(budgets.budgets['2026-08']!.closed, isTrue);
    expect(budgets.budgets['2026-09']!.carryOver, 450);
    expect(budgets.budgets['2026-09']!.income, 1000);
  });
}
```

- [ ] **Step 2: Ejecutar y ver que falla**

Run: `flutter test test/ui/features/month_close/month_close_sheet_test.dart`
Expected: FAIL de compilación (`Target of URI doesn't exist: '.../month_close_sheet.dart'`).

- [ ] **Step 3: Implementar el modal**

`lib/ui/features/month_close/views/month_close_sheet.dart`:

```dart
import 'package:contador/data/repositories/budget_repository.dart';
import 'package:contador/data/repositories/expense_repository.dart';
import 'package:contador/domain/models/category.dart';
import 'package:contador/domain/models/month_key.dart';
import 'package:contador/domain/models/month_summary.dart';
import 'package:contador/ui/core/app_provider.dart';
import 'package:contador/ui/core/theme/app_theme.dart';
import 'package:contador/ui/features/expenses/views/add_expense_screen.dart';
import 'package:contador/ui/features/month_close/view_models/month_close_view_model.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';

/// Resumen de cierre de un mes: resultado, desglose, correcciones de última
/// hora y traspaso del saldo al mes siguiente.
class MonthCloseSheet extends StatelessWidget {
  const MonthCloseSheet({super.key});

  /// Devuelve `true` si el mes quedó cerrado (o ya lo estaba).
  static Future<bool?> show(BuildContext context, String monthKey) {
    final app = context.read<AppProvider>();
    final budgets = context.read<BudgetRepository>();
    final expenses = context.read<ExpenseRepository>();
    return showModalBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      backgroundColor: AppTheme.cardBg,
      shape: const RoundedRectangleBorder(
          borderRadius: BorderRadius.vertical(top: Radius.circular(28))),
      builder: (_) => ChangeNotifierProvider(
        create: (_) => MonthCloseViewModel(
          monthKey: monthKey,
          budgets: budgets,
          expenses: expenses,
          app: app,
        )..load(),
        child: const MonthCloseSheet(),
      ),
    );
  }

  static bool _monthFinished(String monthKey) =>
      !MonthKey.endExclusive(monthKey).isAfter(DateTime.now());

  Future<void> _addExpense(BuildContext context, String monthKey) {
    final last = MonthKey.lastDay(monthKey);
    final now = DateTime.now();
    final date = last.isAfter(now)
        ? now
        : DateTime(last.year, last.month, last.day, 12);
    return Navigator.of(context).push(MaterialPageRoute<void>(
        builder: (_) => AddExpenseScreen(initialDate: date)));
  }

  Future<void> _addIncome(BuildContext context, MonthCloseViewModel vm) async {
    final result = await showDialog<(String, double)>(
        context: context, builder: (_) => const _AddIncomeDialog());
    if (result == null) return;
    await vm.addIncome(result.$1, result.$2);
  }

  @override
  Widget build(BuildContext context) {
    final vm = context.watch<MonthCloseViewModel>();
    final monthName = AppTheme.formatMonth(MonthKey.firstDay(vm.monthKey));
    final nextName = AppTheme.formatMonth(MonthKey.firstDay(vm.nextMonthKey));
    final summary = vm.summary;

    return FractionallySizedBox(
      heightFactor: 0.92,
      child: Column(
        children: [
          const SizedBox(height: 12),
          Container(
            width: 36,
            height: 4,
            decoration: BoxDecoration(
                color: AppTheme.border, borderRadius: BorderRadius.circular(2)),
          ),
          Expanded(
            child: vm.loading
                ? const Center(
                    child: CircularProgressIndicator(color: AppTheme.primary))
                : ListView(
                    padding: const EdgeInsets.fromLTRB(24, 20, 24, 24),
                    children: [
                      _SectionLabel('RESUMEN DE ${monthName.toUpperCase()}'),
                      const SizedBox(height: 12),
                      _ResultHeadline(balance: summary.balance),
                      if (!vm.alreadyClosed && !_monthFinished(vm.monthKey)) ...[
                        const SizedBox(height: 16),
                        const _Notice(
                            'El mes aún no termina. Los gastos que registres '
                            'después también se descontarán del saldo que pasa.'),
                      ],
                      const SizedBox(height: 24),
                      _Breakdown(summary: summary),
                      if (summary.topCategories.isNotEmpty) ...[
                        const SizedBox(height: 24),
                        const _SectionLabel('EN QUÉ SE FUE'),
                        const SizedBox(height: 12),
                        for (final entry in summary.topCategories.take(3))
                          _CategoryShare(
                            category: Category.findById(entry.key),
                            amount: entry.value,
                            total: summary.totalSpent,
                          ),
                      ],
                      const SizedBox(height: 24),
                      const _SectionLabel('¿OLVIDASTE ALGO?'),
                      const SizedBox(height: 12),
                      Row(
                        children: [
                          Expanded(
                            child: _ActionButton(
                              icon: Icons.remove_circle_outline_rounded,
                              label: 'Gasto',
                              color: AppTheme.danger,
                              onTap: () => _addExpense(context, vm.monthKey),
                            ),
                          ),
                          const SizedBox(width: 10),
                          Expanded(
                            child: _ActionButton(
                              icon: Icons.add_circle_outline_rounded,
                              label: 'Ingreso extra',
                              color: AppTheme.income,
                              onTap: () => _addIncome(context, vm),
                            ),
                          ),
                        ],
                      ),
                      if (vm.asksForConfig) ...[
                        const SizedBox(height: 24),
                        _SectionLabel(
                            'CONFIGURACIÓN DE ${nextName.toUpperCase()}'),
                        const SizedBox(height: 12),
                        _ChoiceTile(
                          selected: vm.copyConfig,
                          title: 'Usar la misma configuración',
                          subtitle:
                              'Ingresos, presupuesto, categorías y quincenas',
                          onTap: () => vm.setCopyConfig(true),
                        ),
                        _ChoiceTile(
                          selected: !vm.copyConfig,
                          title: 'Configurar desde cero',
                          subtitle: 'Empiezas solo con el saldo que pasa',
                          onTap: () => vm.setCopyConfig(false),
                        ),
                      ],
                    ],
                  ),
          ),
          _BottomBar(vm: vm, nextName: nextName),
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

class _ResultHeadline extends StatelessWidget {
  const _ResultHeadline({required this.balance});

  final double balance;

  @override
  Widget build(BuildContext context) {
    final negative = balance < 0;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(negative ? 'Te faltaron' : 'Te sobraron',
            style:
                const TextStyle(color: AppTheme.textSecondary, fontSize: 15)),
        const SizedBox(height: 2),
        Text(
          AppTheme.formatCurrency(balance.abs()),
          style: TextStyle(
            color: negative ? AppTheme.danger : AppTheme.income,
            fontSize: 44,
            fontWeight: FontWeight.bold,
            letterSpacing: -2,
          ),
        ),
      ],
    );
  }
}

class _Notice extends StatelessWidget {
  const _Notice(this.text);

  final String text;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: AppTheme.warning.withValues(alpha: 0.1),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: AppTheme.warning.withValues(alpha: 0.3)),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Icon(Icons.info_outline_rounded,
              color: AppTheme.warning, size: 16),
          const SizedBox(width: 8),
          Expanded(
            child: Text(text,
                style: const TextStyle(color: AppTheme.warning, fontSize: 12)),
          ),
        ],
      ),
    );
  }
}

class _Breakdown extends StatelessWidget {
  const _Breakdown({required this.summary});

  final MonthSummary summary;

  @override
  Widget build(BuildContext context) {
    final s = summary;
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: AppTheme.background,
        borderRadius: BorderRadius.circular(18),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (s.carryOver != 0)
            _AmountRow('Saldo del mes anterior', s.carryOver, signed: true),
          _AmountRow('Ingreso base', s.baseIncome),
          if (s.additionalIncome > 0)
            _AmountRow('Ingresos extra', s.additionalIncome),
          _AmountRow('Gastado (${s.expenseCount})', -s.totalSpent,
              signed: true),
          const Divider(height: 20),
          _AmountRow('Saldo final', s.balance, signed: true, bold: true),
          if (s.totalBudget > 0) ...[
            const SizedBox(height: 8),
            Text(
              'Usaste el ${(s.totalSpent / s.totalBudget * 100).toStringAsFixed(0)}% '
              'de tu presupuesto de ${AppTheme.formatCurrency(s.totalBudget)}',
              style: TextStyle(
                color:
                    s.isOverBudget ? AppTheme.danger : AppTheme.textSecondary,
                fontSize: 12,
              ),
            ),
          ],
        ],
      ),
    );
  }
}

class _AmountRow extends StatelessWidget {
  const _AmountRow(this.label, this.amount,
      {this.signed = false, this.bold = false});

  final String label;
  final double amount;
  final bool signed;
  final bool bold;

  @override
  Widget build(BuildContext context) {
    final color = !signed
        ? AppTheme.textPrimary
        : amount < 0
            ? AppTheme.danger
            : AppTheme.income;
    final sign = signed ? (amount < 0 ? '-' : '+') : '';
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Row(
        children: [
          Expanded(
            child: Text(
              label,
              style: TextStyle(
                color: bold ? AppTheme.textPrimary : AppTheme.textSecondary,
                fontSize: 13,
                fontWeight: bold ? FontWeight.bold : FontWeight.normal,
              ),
            ),
          ),
          Text(
            '$sign${AppTheme.formatCurrency(amount.abs())}',
            style: TextStyle(
              color: color,
              fontSize: bold ? 16 : 13,
              fontWeight: FontWeight.bold,
            ),
          ),
        ],
      ),
    );
  }
}

class _CategoryShare extends StatelessWidget {
  const _CategoryShare({
    required this.category,
    required this.amount,
    required this.total,
  });

  final Category category;
  final double amount;
  final double total;

  @override
  Widget build(BuildContext context) {
    final ratio = total > 0 ? amount / total : 0.0;
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: Row(
        children: [
          Icon(category.icon, color: category.color, size: 18),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Expanded(
                      child: Text(category.name,
                          style: const TextStyle(
                              color: AppTheme.textPrimary, fontSize: 13)),
                    ),
                    Text(
                      AppTheme.formatCurrency(amount),
                      style: TextStyle(
                          color: category.color,
                          fontSize: 13,
                          fontWeight: FontWeight.bold),
                    ),
                  ],
                ),
                const SizedBox(height: 5),
                ClipRRect(
                  borderRadius: BorderRadius.circular(3),
                  child: LinearProgressIndicator(
                    value: ratio,
                    minHeight: 4,
                    backgroundColor: category.color.withValues(alpha: 0.12),
                    valueColor: AlwaysStoppedAnimation(category.color),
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

class _ActionButton extends StatelessWidget {
  const _ActionButton({
    required this.icon,
    required this.label,
    required this.color,
    required this.onTap,
  });

  final IconData icon;
  final String label;
  final Color color;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: color.withValues(alpha: 0.1),
      borderRadius: BorderRadius.circular(14),
      child: InkWell(
        borderRadius: BorderRadius.circular(14),
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 14),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(icon, color: color, size: 18),
              const SizedBox(width: 8),
              Text(label,
                  style: TextStyle(color: color, fontWeight: FontWeight.w600)),
            ],
          ),
        ),
      ),
    );
  }
}

class _ChoiceTile extends StatelessWidget {
  const _ChoiceTile({
    required this.selected,
    required this.title,
    required this.subtitle,
    required this.onTap,
  });

  final bool selected;
  final String title;
  final String subtitle;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 200),
        margin: const EdgeInsets.only(bottom: 8),
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
          color: selected
              ? AppTheme.primary.withValues(alpha: 0.12)
              : AppTheme.background,
          borderRadius: BorderRadius.circular(14),
          border: Border.all(
              color: selected ? AppTheme.primary : AppTheme.border),
        ),
        child: Row(
          children: [
            Icon(
              selected
                  ? Icons.radio_button_checked_rounded
                  : Icons.radio_button_off_rounded,
              color: selected ? AppTheme.primary : AppTheme.textSecondary,
              size: 20,
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(title,
                      style: const TextStyle(
                          color: AppTheme.textPrimary,
                          fontSize: 14,
                          fontWeight: FontWeight.w600)),
                  const SizedBox(height: 2),
                  Text(subtitle,
                      style: const TextStyle(
                          color: AppTheme.textSecondary, fontSize: 12)),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _BottomBar extends StatelessWidget {
  const _BottomBar({required this.vm, required this.nextName});

  final MonthCloseViewModel vm;
  final String nextName;

  @override
  Widget build(BuildContext context) {
    final balance = vm.summary.balance;
    final amount = AppTheme.formatCurrency(balance.abs());
    final label = vm.alreadyClosed
        ? 'Listo'
        : balance < 0
            ? 'Cerrar mes y arrastrar -$amount a $nextName'
            : 'Cerrar mes y pasar $amount a $nextName';

    return Container(
      padding: const EdgeInsets.fromLTRB(24, 12, 24, 12),
      decoration: const BoxDecoration(
          border: Border(top: BorderSide(color: AppTheme.border))),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (vm.error != null)
            Padding(
              padding: const EdgeInsets.only(bottom: 8),
              child: Text(vm.error!,
                  style: const TextStyle(color: AppTheme.danger, fontSize: 12)),
            ),
          SizedBox(
            width: double.infinity,
            child: ElevatedButton(
              key: const Key('month-close-confirm'),
              onPressed: vm.loading || vm.closing
                  ? null
                  : () async {
                      final navigator = Navigator.of(context);
                      if (await vm.confirmClose()) {
                        HapticFeedback.mediumImpact();
                        navigator.pop(true);
                      }
                    },
              child: vm.closing
                  ? const SizedBox(
                      width: 20,
                      height: 20,
                      child: CircularProgressIndicator(
                          strokeWidth: 2.5, color: Colors.white),
                    )
                  : Text(label, textAlign: TextAlign.center),
            ),
          ),
          if (!vm.alreadyClosed)
            TextButton(
              onPressed: () => Navigator.of(context).pop(false),
              child: const Text('Más tarde',
                  style: TextStyle(color: AppTheme.textSecondary)),
            ),
        ],
      ),
    );
  }
}

class _AddIncomeDialog extends StatefulWidget {
  const _AddIncomeDialog();

  @override
  State<_AddIncomeDialog> createState() => _AddIncomeDialogState();
}

class _AddIncomeDialogState extends State<_AddIncomeDialog> {
  final _label = TextEditingController();
  final _amount = TextEditingController();

  @override
  void dispose() {
    _label.dispose();
    _amount.dispose();
    super.dispose();
  }

  void _submit() {
    final label = _label.text.trim();
    final amount = double.tryParse(_amount.text.replaceAll(',', '.'));
    if (label.isEmpty || amount == null || amount <= 0) return;
    Navigator.of(context).pop((label, amount));
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      backgroundColor: AppTheme.cardBg,
      title: const Text('Ingreso extra',
          style: TextStyle(color: AppTheme.textPrimary)),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          TextField(
            controller: _label,
            autofocus: true,
            decoration:
                const InputDecoration(hintText: 'Concepto (ej: Reembolso)'),
          ),
          const SizedBox(height: 12),
          TextField(
            controller: _amount,
            keyboardType: const TextInputType.numberWithOptions(decimal: true),
            decoration:
                const InputDecoration(prefixText: r'$ ', hintText: '0.00'),
            onSubmitted: (_) => _submit(),
          ),
        ],
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: const Text('Cancelar',
              style: TextStyle(color: AppTheme.textSecondary)),
        ),
        TextButton(onPressed: _submit, child: const Text('Agregar')),
      ],
    );
  }
}
```

- [ ] **Step 4: Ejecutar el test del modal**

Run: `flutter test test/ui/features/month_close/month_close_sheet_test.dart`
Expected: `All tests passed!` (1 test).

- [ ] **Step 5: Crear el banner de estado del mes**

`lib/ui/features/home/views/widgets/month_status_banner.dart`:

```dart
part of '../home_screen.dart';

/// Aviso sobre el estado del mes que se está viendo: cerrado (con acceso al
/// resumen) o pasado y aún abierto (con acceso al cierre).
class _MonthStatusBanner extends StatelessWidget {
  const _MonthStatusBanner({required this.provider});

  final AppProvider provider;

  @override
  Widget build(BuildContext context) {
    final closed = provider.isSelectedMonthClosed;
    if (!closed && (provider.isCurrentMonth || provider.budget == null)) {
      return const SizedBox.shrink();
    }
    final color = closed ? AppTheme.textSecondary : AppTheme.warning;

    return Padding(
      padding: const EdgeInsets.only(bottom: 14),
      child: Material(
        color: color.withValues(alpha: 0.1),
        borderRadius: BorderRadius.circular(14),
        child: InkWell(
          borderRadius: BorderRadius.circular(14),
          onTap: () => MonthCloseSheet.show(context, provider.monthKey),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
            child: Row(
              children: [
                Icon(closed ? Icons.lock_rounded : Icons.lock_open_rounded,
                    color: color, size: 15),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    closed
                        ? 'Mes cerrado · saldo final ${AppTheme.formatCurrency(provider.balance)}'
                        : 'Este mes sigue abierto',
                    style: TextStyle(
                        color: color,
                        fontSize: 12,
                        fontWeight: FontWeight.w600),
                  ),
                ),
                Text(
                  closed ? 'Ver resumen' : 'Cerrar mes',
                  style: const TextStyle(
                      color: AppTheme.primary,
                      fontSize: 12,
                      fontWeight: FontWeight.w600),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
```

- [ ] **Step 6: Conectar el inicio**

En `lib/ui/features/home/views/home_screen.dart`:

Después de `import 'package:contador/ui/features/budget_setup/views/budget_setup_screen.dart';`, añade:

```dart
import 'package:contador/ui/features/month_close/views/month_close_sheet.dart';
```

Después de `part 'widgets/month_picker.dart';`, añade:

```dart
part 'widgets/month_status_banner.dart';
```

Reemplaza:

```dart
class _HomeScreenState extends State<HomeScreen> {
  int _tabIndex = 0;
  final _scaffoldKey = GlobalKey<ScaffoldState>();
```

por:

```dart
class _HomeScreenState extends State<HomeScreen> {
  int _tabIndex = 0;
  final _scaffoldKey = GlobalKey<ScaffoldState>();
  late final AppProvider _app;
  bool _closePromptOpen = false;
  final Set<String> _postponedCloses = {};

  @override
  void initState() {
    super.initState();
    _app = context.read<AppProvider>();
    _app.addListener(_maybePromptMonthClose);
    _maybePromptMonthClose();
  }

  @override
  void dispose() {
    _app.removeListener(_maybePromptMonthClose);
    super.dispose();
  }

  /// Abre el resumen de cierre si hay un mes anterior sin cerrar. Si el
  /// usuario elige "Más tarde", no se vuelve a abrir en esta sesión.
  void _maybePromptMonthClose() {
    final key = _app.pendingCloseMonthKey;
    if (key == null || _closePromptOpen || _postponedCloses.contains(key)) {
      return;
    }
    _closePromptOpen = true;
    WidgetsBinding.instance.addPostFrameCallback((_) async {
      if (!mounted) return;
      final closed = await MonthCloseSheet.show(context, key);
      _closePromptOpen = false;
      if (closed != true) _postponedCloses.add(key);
      if (mounted) _maybePromptMonthClose();
    });
  }
```

Reemplaza:

```dart
      endDrawer: _AppDrawer(
        onHistory: () {
```

por:

```dart
      endDrawer: _AppDrawer(
        onCloseMonth: () {
          Navigator.pop(context);
          MonthCloseSheet.show(context, _app.monthKey);
        },
        onHistory: () {
```

En `lib/ui/features/home/views/widgets/hero_section.dart`, reemplaza `          // ── Etiqueta superior` por:

```dart
          _MonthStatusBanner(provider: provider),
          // ── Etiqueta superior
```

- [ ] **Step 7: Añadir "Cerrar mes" y el saldo al menú lateral**

En `lib/ui/features/home/views/widgets/app_drawer.dart`, reemplaza:

```dart
  final VoidCallback onHistory;
  final void Function(BuildContext ctx) onSettings;

  const _AppDrawer({required this.onHistory, required this.onSettings});
```

por:

```dart
  final VoidCallback onHistory;
  final VoidCallback onCloseMonth;
  final void Function(BuildContext ctx) onSettings;

  const _AppDrawer({
    required this.onHistory,
    required this.onCloseMonth,
    required this.onSettings,
  });
```

Reemplaza:

```dart
            _DrawerItem(
              icon: Icons.tune_rounded,
```

por:

```dart
            _DrawerItem(
              icon: p.isSelectedMonthClosed
                  ? Icons.receipt_long_rounded
                  : Icons.event_available_rounded,
              label: p.isSelectedMonthClosed ? 'Resumen del mes' : 'Cerrar mes',
              onTap: onCloseMonth,
            ),
            _DrawerItem(
              icon: Icons.tune_rounded,
```

Reemplaza `            if (p.totalIncome > 0)` por `            if (p.available != 0 || p.totalSpent > 0)`.

Reemplaza:

```dart
                      _DrawerStat('Gastado',
                          AppTheme.formatCurrency(p.totalSpent),
                          AppTheme.danger),
```

por:

```dart
                      _DrawerStat('Gastado',
                          AppTheme.formatCurrency(p.totalSpent),
                          AppTheme.danger),
                      const SizedBox(height: 6),
                      _DrawerStat('Saldo',
                          AppTheme.formatCurrency(p.balance),
                          p.balance < 0 ? AppTheme.danger : AppTheme.income),
```

- [ ] **Step 8: Verificar**

Run: `flutter analyze 2>&1 | grep -E "^\s*(error|warning)" || echo OK`
Expected: `OK`

Run: `flutter test`
Expected: `All tests passed!` (40 tests).

- [ ] **Step 9: Commit**

```bash
git add -A lib test
git commit -m "feat: month close summary with automatic prompt, banner and menu entry"
```

---

### Task 12: Quitar APIs deprecadas y lints (`flutter analyze` limpio)

**Files:**
- Modify: todos los `.dart` con `withOpacity`, `lib/ui/features/budget_setup/views/budget_setup_screen.dart`, `lib/ui/features/expenses/views/add_expense_screen.dart`, archivos con `(_, __)`

**Interfaces:**
- Consumes: nada. Produces: nada (sin cambios de comportamiento).

- [ ] **Step 1: Ver el punto de partida**

Run: `flutter analyze 2>&1 | tail -1`
Expected: `N issues found.`, todos de nivel `info`.

- [ ] **Step 2: `withOpacity(x)` → `withValues(alpha: x)`**

La expresión regular admite paréntesis anidados, como `withOpacity(i == 0 ? 0.9 : (0.65 - i * 0.07).clamp(0.15, 0.65))`:

```bash
find lib test -name '*.dart' -print0 | xargs -0 perl -0pi -e 's/\.withOpacity(\((?:[^()]++|(?1))*\))/".withValues(alpha: " . substr($1, 1, -1) . ")"/ge'
grep -rn "withOpacity" lib test || echo "sin withOpacity"
```

Expected: `sin withOpacity`

- [ ] **Step 3: Resto de deprecaciones y lints**

```bash
perl -pi -e 's/\bactiveColor: /activeThumbColor: /' lib/ui/features/budget_setup/views/budget_setup_screen.dart
perl -pi -e 's/\(_, __\)/(_, _)/g' $(grep -rl "(_, __)" lib)
```

En `lib/ui/features/expenses/views/add_expense_screen.dart`, reemplaza `          dialogBackgroundColor: AppTheme.cardBg,` por:

```dart
          dialogTheme: const DialogThemeData(backgroundColor: AppTheme.cardBg),
```

En `lib/ui/features/budget_setup/views/budget_setup_screen.dart`, reemplaza:

```dart
    for (final c in _catControllers.values) c.dispose();
    for (final c in _catF1Controllers.values) c.dispose();
    for (final c in _catF2Controllers.values) c.dispose();
```

por:

```dart
    for (final c in _catControllers.values) {
      c.dispose();
    }
    for (final c in _catF1Controllers.values) {
      c.dispose();
    }
    for (final c in _catF2Controllers.values) {
      c.dispose();
    }
```

y `                if (trailing != null) trailing!,` por `                ?trailing,`.

- [ ] **Step 4: Verificar**

Run: `flutter analyze`
Expected: `No issues found!`

Run: `flutter test`
Expected: `All tests passed!`

- [ ] **Step 5: Commit**

```bash
git add -A lib test
git commit -m "chore: replace deprecated APIs and fix analyzer lints"
```

---

### Task 13: Verificación manual en dispositivo

Los tests cubren la lógica, pero no Firestore real ni la navegación completa. Esta tarea no cambia código.

- [ ] **Step 1: Arrancar la app**

Run: `flutter run` (en un dispositivo o emulador con los datos reales de Firestore).

- [ ] **Step 2: Recorrer la lista**

- [ ] Al abrir en septiembre 2026, aparece solo el resumen de **agosto** (el documento existente no tiene `closed`, así que se considera abierto). Si hay meses anteriores configurados y sin cerrar, aparece primero el más antiguo.
- [ ] "Más tarde" cierra el modal y no vuelve a salir hasta reiniciar la app.
- [ ] En el resumen, **+ Gasto** abre el formulario con fecha del último día del mes; al guardar, el saldo del modal se actualiza.
- [ ] **+ Ingreso extra** suma al saldo del modal.
- [ ] "Usar la misma configuración" crea septiembre con los mismos ingresos y presupuesto. Probarlo de nuevo en otro mes con "Desde cero".
- [ ] Tras cerrar, el inicio de septiembre muestra "SALDO DISPONIBLE" con `+$X saldo anterior`.
- [ ] Ir a agosto con el selector de mes: aparece el banner "Mes cerrado · saldo final …". Editar un gasto de agosto y volver a septiembre: el saldo anterior cambió.
- [ ] Viendo agosto, el FAB **+** propone el 31 de agosto como fecha.
- [ ] Con quincenas activas, en un mes pasado el bloque de presupuesto muestra el mes completo, no una quincena.
- [ ] Cambiar de mes muy rápido (tocar ◀ varias veces) termina mostrando el mes correcto.
- [ ] Guardar la configuración de septiembre no borra el saldo anterior.
- [ ] En Firestore, `budgets/2026-08` tiene `closed: true`, `closingBalance`, y `budgets/2026-09` tiene `carryOver` y `carryOverFrom: "2026-08"`.

- [ ] **Step 3: Reportar**

Anotar cualquier diferencia con la lista anterior antes de empezar la Parte 2.
