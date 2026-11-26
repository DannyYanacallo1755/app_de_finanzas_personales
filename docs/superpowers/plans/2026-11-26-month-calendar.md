# Calendario de meses + meses cerrados de solo lectura — Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** Abrir un calendario de meses al tocar la fecha superior del Dashboard y dejar los meses cerrados en solo lectura.

**Architecture:** `AppProvider` rechaza escrituras a meses cerrados con `MonthClosedException` (respaldo) y expone `isReadOnly`; la UI oculta acciones de edición con ese getter. El calendario es una hoja inferior (`part` de `home_screen.dart`) que lee `BudgetRepository.getAllBudgets()` y clasifica cada mes con una función pura.

**Tech Stack:** Flutter, Provider, Firestore (repositorios ya existentes), flutter_test con `test/fakes/in_memory_repositories.dart`.

**Spec:** `docs/superpowers/specs/2026-11-26-month-calendar-design.md`

## Global Constraints
- Textos en español. Mensaje de rechazo: `Ese mes está cerrado. No se puede modificar.`
- Colores solo de `AppTheme` (paleta oscura).
- Mes pasado abierto = editable; mes cerrado (`MonthlyBudget.closed`) = solo lectura.
- No se puede navegar a meses futuros.

## Review Focus
- Gasto del mes actual cuya fecha se cambia a un día de un mes cerrado → rechazado (test en Task 1).
- Editar un gasto de un mes abierto moviéndolo a uno cerrado, y viceversa → rechazado si cualquiera de los dos meses está cerrado (Task 1).
- Mes sin documento de presupuesto (null) → abierto, editable (Task 1).
- Año sin ningún dato en el calendario → casillas "sin datos", no error (Task 3).
- Cerrar un mes desde la hoja de cierre (añade ingreso al mes aún abierto) sigue funcionando (Task 1: `closeMonth` no se guarda).

---

### Task 1: Respaldo en AppProvider

**Files:**
- Modify: `lib/ui/core/app_provider.dart`
- Test: `test/ui/core/app_provider_test.dart`

**Interfaces:**
- Produces: `class MonthClosedException implements Exception` (en `app_provider.dart`), `bool get isReadOnly` (= `isSelectedMonthClosed`).
- Métodos que lanzan `MonthClosedException` si el mes destino está cerrado (lee `_budgets.getBudget(key)?.closed`): `addExpense`, `updateExpense` (mes anterior y nuevo), `deleteExpense`, `saveBudgetConfig`, `addAdditionalIncome`, `removeAdditionalIncome`, `addTransfer`, `removeTransfer`, `confirmExpected`, `skipExpected`, `reopenExpected`.

- [ ] Tests: `addExpense into a closed month throws MonthClosedException` (y el repo queda vacío); `updateExpense moving an expense into a closed month throws`; `addExpense into a past open month works`; `isReadOnly is true only when viewing a closed month`.
- [ ] Run `flutter test test/ui/core/app_provider_test.dart` → FAIL.
- [ ] Implementar `Future<void> _ensureOpen(String key)` y llamarlo al inicio de cada método listado.
- [ ] Run → PASS (todo el archivo, más `app_provider_recurring_test.dart`).

### Task 2: UI de solo lectura

**Files:** `home_screen.dart` (FAB), `recent_expenses.dart`, `history_tab.dart`, `category_detail_sheet.dart` (tocar gasto), `hero_section.dart` (botones configurar), `app_drawer.dart`/`home_screen.dart` (Configuración), `money/views/wallet_sheet.dart` (añadir/quitar), `expenses/views/add_expense_screen.dart`.

- [ ] Con `provider.isReadOnly`: ocultar FAB; tocar un gasto no abre el editor; ocultar los botones a `BudgetSetupScreen` del hero; en el drawer, "Configuración" muestra un SnackBar con el mensaje en vez de abrir; en `WalletSheet` ocultar añadir/quitar ingresos y movimientos (se sigue viendo el desglose).
- [ ] `AddExpenseScreen._save` y eliminar: `on MonthClosedException` → SnackBar con el mensaje (no el genérico).
- [ ] `flutter analyze` sin issues; tests existentes en verde.

### Task 3: Calendario de meses

**Files:**
- Create: `lib/ui/features/home/views/widgets/month_calendar_sheet.dart` (`part of '../home_screen.dart'`)
- Create: `lib/domain/models/month_status.dart`
- Modify: `month_picker.dart` (tocar el texto del mes abre la hoja), `home_screen.dart` (`part`)
- Test: `test/domain/models/month_status_test.dart`

**Interfaces:**
- `enum MonthStatus { closed, openPast, current, empty, future }`
- `MonthStatus monthStatusOf(String key, MonthlyBudget? budget, DateTime now)`
- `_MonthCalendarSheet.show(BuildContext, AppProvider)`

- [ ] Tests de `monthStatusOf`: futuro → `future`; mes actual → `current` (aunque tenga presupuesto); pasado con `closed` → `closed`; pasado con presupuesto abierto → `openPast`; pasado sin presupuesto → `empty`.
- [ ] Implementar; run `flutter test test/domain/models/month_status_test.dart` → PASS.
- [ ] Hoja: cabecera `‹ año ›` (no pasar del año actual), cuadrícula 3×4; casilla con abreviatura del mes, icono de estado (🔒 `lock_rounded`, ⚠ `lock_open_rounded` warning, ● punto primary) y saldo final si cerrado (`AppTheme.formatCurrencyCompact`, success/danger). Mes seleccionado con borde y glow `primary`. Futuros con opacidad 0.35 y sin tap. Tap → `provider.changeMonth` y cierra. Carga con `context.read<BudgetRepository>().getAllBudgets()`; mientras carga, casillas sin datos.
- [ ] `flutter analyze` y `flutter test` completos en verde.
