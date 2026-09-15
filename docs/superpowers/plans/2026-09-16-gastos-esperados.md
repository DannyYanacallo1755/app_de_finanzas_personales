# Gastos esperados — plan de implementación

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development. Steps use checkbox (`- [ ]`) syntax.

**Goal:** Convertir los "gastos fijos" (que hoy se registran solos) en **gastos esperados**: cada uno se repite cada mes o ocurre solo una vez en una fecha, y cuando llega su fecha aparece "Por pagar" para que el usuario confirme el monto real (o lo omita ese mes).

**Architecture:** Se amplía el modelo `RecurringExpense` con una fecha única opcional. `RecurringExpenseGenerator` se reemplaza por `ExpectedExpenseService`, que ya no crea gastos solo: lista los pendientes del mes y registra u omite uno cuando el usuario confirma. `AppProvider` expone la lista y las acciones; el inicio muestra una sección "Por pagar"; la pantalla de gestión pasa a llamarse "Gastos esperados".

**Tech Stack:** Flutter 3.41, provider + ChangeNotifier, cloud_firestore, flutter_test.

**Spec:** `docs/superpowers/specs/2026-09-15-finanzas-mejoras-design.md` (sección Extras → Gastos recurrentes), modificada por las decisiones del usuario del 2026-09-16:
- Al llegar la fecha **se pide confirmar el monto** (no se registra solo).
- Repetición: **"Cada mes"** o **"Solo una vez"** (fecha concreta).

## Global Constraints

- Branch `feat/saldo-cierre-y-extras`. No añadir dependencias.
- Colección Firestore sin cambios: `users/local_user/recurring/{id}`. Campo nuevo opcional `onDate` (Timestamp o null). Documentos existentes se leen como "Cada mes".
- Las escrituras en repositorios Firestore no esperan al servidor (usar `dispatchWrite` de `firestore_service.dart`, como el resto).
- Un gasto registrado desde un esperado usa id determinista `rec_<recurringId>_<yyyy-MM>` (idempotente), como ya hace el generador.
- Textos en español; importes con `AppTheme.formatCurrency`; fechas con `AppTheme.formatDate`; imports `package:contador/...`.
- La UI nunca espera a la red para cerrar una pantalla; errores → `debugPrint` + SnackBar donde haya pantalla.
- Cada tarea: TDD, `flutter test` → All tests passed, `flutter analyze` → No issues found!, commit con `Co-Authored-By: Claude Opus 5 (1M context) <noreply@anthropic.com>`.

---

### Task 1: Dominio — fecha única y servicio de gastos esperados

**Files:**
- Modify: `lib/domain/models/recurring_expense.dart`, `test/domain/models/recurring_expense_test.dart`
- Create: `lib/domain/use_cases/expected_expense_service.dart`, `test/domain/use_cases/expected_expense_service_test.dart`
- Delete: `lib/domain/use_cases/recurring_expense_generator.dart` y su test (se reemplazan)

**Interfaces (Produces):**
- `RecurringDraft` gana `DateTime? onDate` (null = cada mes). `RecurringExpense` gana `final DateTime? onDate`; `fromDraft`, `fromMap`/`toMap` (`'onDate'` como `Timestamp`), `draft` y `copyWith` lo conservan.
- `bool get isOneTime => onDate != null`.
- `appliesTo(monthKey)`: si `onDate != null` → `active && MonthKey.of(onDate!) == monthKey`; si no, la regla actual (`active` y `startMonth <= monthKey`).
- `dateIn(monthKey)`: si `onDate != null` → `DateTime(onDate.year, onDate.month, onDate.day, 9)`; si no, la regla actual (día acotado al último del mes, 9:00).
- `typedef ExpectedItem = ({RecurringExpense item, DateTime date, bool isDue});`
- `ExpectedExpenseService({required RecurringExpenseRepository recurring, required ExpenseRepository expenses})`:
  - `Future<List<ExpectedItem>> pendingFor(String monthKey, DateTime today)` — ítems con `appliesTo(monthKey) && !isGeneratedFor(monthKey)`, ordenados por fecha; `isDue` = la fecha (solo día) es ≤ `today` (solo día).
  - `Future<Expense> confirm(RecurringExpense item, String monthKey, {required double amount, DateTime? date})` — añade `Expense(id: 'rec_${item.id}_$monthKey', amount, categoryId, description, date: date ?? item.dateIn(monthKey), paymentMethod, recurringId: item.id)` y guarda `item.copyWith(lastGeneratedMonth: monthKey)`; devuelve el gasto.
  - `Future<void> skip(RecurringExpense item, String monthKey)` — solo guarda `lastGeneratedMonth: monthKey`.

**Tests (escribir primero):**
- Modelo: round trip con `onDate`; documento sin `onDate` → `isOneTime` false; `appliesTo` de uno único solo en su mes; `dateIn` usa la fecha exacta.
- Servicio: `pendingFor` marca `isDue` true para día ≤ hoy y false para futuro, ordenado por fecha; excluye pausados, ya registrados y únicos de otro mes; `confirm` guarda el monto indicado (distinto al esperado), id `rec_r1_2026-09`, `recurringId`, y marca `lastGeneratedMonth`; confirmar dos veces no duplica; `skip` no crea gasto y lo quita de `pendingFor`.

---

### Task 2: AppProvider y cierre de mes

**Files:**
- Modify: `lib/ui/core/app_provider.dart`, `lib/main.dart`, `lib/ui/features/month_close/views/month_close_sheet.dart`, `lib/ui/features/home/views/widgets/hero_section.dart`
- Test: `test/ui/core/app_provider_recurring_test.dart` (reescribir para el nuevo comportamiento), ajustar cualquier test que construya `RecurringExpenseGenerator`

**Interfaces:**
- `AppProvider({..., ExpectedExpenseService? expected, ...})` reemplaza el parámetro `recurring`.
- `List<ExpectedItem> get expectedItems` (vacía si no es el mes actual), `List<ExpectedItem> get dueExpected` (los `isDue`), `double get expectedPendingTotal` (suma de `item.amount` de `expectedItems`).
- `Future<void> refreshRecurring()` — recarga `expectedItems` (try/catch + debugPrint) y notifica. `init()` lo lanza en segundo plano como hoy, pero ya NO crea gastos.
- `Future<void> confirmExpected(ExpectedItem entry, double amount)` → `service.confirm(...)` en el mes actual, luego `_afterMonthChanged(monthKey)` y `refreshRecurring()`.
- `Future<void> skipExpected(ExpectedItem entry)` → `service.skip(...)` y `refreshRecurring()`.
- Hero: la figura "fijos por venir" pasa a "esperados por pagar" con `expectedPendingTotal`.
- Cierre de mes: el título de la sección pasa a `GASTOS ESPERADOS DE <MES>`; la lista sigue usando `appliesTo(nextMonthKey)` (incluye únicos de ese mes).
- `main.dart` construye `ExpectedExpenseService` y lo pasa a `AppProvider`.

**Tests:** `init` no crea gastos aunque haya ítems vencidos; `expectedItems` lista vencidos y futuros del mes actual y queda vacía en meses pasados; `confirmExpected` con monto distinto registra ese monto, actualiza `balance` y lo quita de la lista; `skipExpected` lo quita sin gasto.

---

### Task 3: Sección "Por pagar" en el inicio

**Files:**
- Create: `lib/ui/features/home/views/widgets/expected_expenses_section.dart` (part de `home_screen.dart`)
- Modify: `lib/ui/features/home/views/home_screen.dart` (part), `lib/ui/features/home/views/widgets/dashboard_tab.dart` (insertar la sección justo después del hero)
- Test: `test/ui/features/home/expected_expenses_section_test.dart`

**Comportamiento:**
- Si `provider.expectedItems` está vacía, no se muestra nada.
- Título "Por pagar" y total `expectedPendingTotal`.
- Cada ítem: icono/color de categoría, descripción (o nombre de categoría), fecha (`AppTheme.formatDate`), monto esperado. Vencidos (`isDue`) primero, con etiqueta "Vence hoy"/"Vencido" y botón **"Registrar"** (`Key('expected-register-<id>')`). Los futuros muestran "Próximo" sin botón.
- "Registrar" abre un diálogo con el monto esperado precargado y editable (`Key('expected-amount')`), botones **"Omitir este mes"** (`skipExpected`) y **"Registrar"** (`Key('expected-confirm')`, `confirmExpected` con el monto escrito; valida > 0).

**Test de widget** (tamaño de teléfono 1236x2745, dpr 3): con un esperado vencido de 25 (luz) en el mes actual, tocar Registrar, escribir 31.40, confirmar → `expenses.all.single.amount == 31.4` y la sección desaparece.

---

### Task 4: Pantalla "Gastos esperados" con repetición

**Files:**
- Modify: `lib/ui/features/recurring/views/recurring_expenses_screen.dart`, `lib/ui/features/recurring/view_models/recurring_expenses_view_model.dart`, `lib/ui/features/home/views/widgets/app_drawer.dart` (etiqueta del menú "Gastos esperados")
- Test: `test/ui/features/recurring/recurring_expenses_view_model_test.dart`, `test/ui/features/recurring/recurring_expenses_screen_test.dart`

**Comportamiento:**
- Títulos: AppBar "Gastos esperados", vacío "Sin gastos esperados" con texto "Agrega luz, agua, arriendo o un pago puntual. Te avisaremos cuando toque pagarlo."
- Formulario: selector `Cada mes` / `Solo una vez` (`ChoiceChip`s, `Key('repeat-monthly')`, `Key('repeat-once')`). "Cada mes" → desplegable de día (como hoy). "Solo una vez" → campo de fecha que abre `showDatePicker` (desde hoy − 1 año hasta hoy + 2 años), por defecto hoy; `Key('expected-date')`.
- VM `create`: si `draft.onDate != null`, `startMonth = MonthKey.of(onDate)`; si no, la regla actual (`firstMonthFor`). **Cambio de regla** (ya no se autoregistra): para "Cada mes", `startMonth` = mes actual siempre, porque confirmar es manual y no duplica.
- Lista: subtítulo "Cada mes · día 5 · Banco" o "Solo el 12 oct 2026 · Efectivo"; los únicos ya registrados o de meses pasados se muestran atenuados con "Registrado"/"Pasado".
- Total mensual: suma solo los "Cada mes" activos; texto "Esperado cada mes: $X".

**Tests:** VM crea único con `startMonth` de su fecha; VM crea mensual con `startMonth` = mes actual aunque el día haya pasado; widget: crear "Solo una vez" (elige el chip, deja la fecha por defecto) → el repositorio guarda `onDate` no nulo.

---

### Task 5: Verificación manual (usuario)

- [ ] Menú ☰ → "Gastos esperados" → crear "Luz", Cada mes, día de hoy, $25.
- [ ] En el inicio aparece "Por pagar" con Luz; Registrar → escribir el monto real → aparece en gastos con "· Fijo" y baja el saldo.
- [ ] Crear un pago "Solo una vez" para una fecha futura: aparece como "Próximo" y el día indicado pasa a "Registrar".
- [ ] "Omitir este mes" lo quita sin crear gasto.
- [ ] En modo avión todo lo anterior funciona sin quedarse cargando.
