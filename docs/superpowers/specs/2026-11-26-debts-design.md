# Deudas ("Deber")

App Flutter + Firestore de finanzas personales (iOS). Un solo usuario
(`users/local_user`). Hoy cada mes es un documento `MonthlyBudget`
(`budgets/{yyyy-MM}`) con ingresos, ingresos extra (`additionalIncomes`) y
movimientos efectivo↔banco (`transfers`); los gastos (`expenses`) tienen
categoría y método (`cash`/`bank`/`null`). El saldo del mes es
`carryOver + ingresos − gastado` (`MonthSummary`), se arrastra al mes siguiente
al cerrar (`MonthClosingService`), y un mes cerrado es de solo lectura
(`AppProvider._ensureOpen` lanza `MonthClosedException`). "Por pagar" en el
Dashboard lista gastos esperados (`ExpectedExpenseService`).

## Por qué
El usuario quiere registrar lo que debe para no olvidarlo, saber a quién y a
qué cuenta pagar, y que su saldo refleje el dinero que realmente tiene.

## Decisiones del usuario
1. Dos tipos de deuda:
   - **Préstamo** (dinero que entra): préstamo, adelanto del banco, avance de
     tarjeta. El monto **se suma** al saldo (a efectivo o banco) y queda como
     deuda.
   - **Gasto que debo** (no entra dinero): alguien pagó mi comida, una compra
     con tarjeta de crédito. **No se suma** al saldo; es un gasto que debo pagar.
2. Cada deuda tiene **a quién** se le debe y una **fecha máxima de pago**
   configurable (opcional).
3. **Contactos** reutilizables (personas o entidades: un amigo, "Banco X",
   "Tarjeta Visa") con sus **cuentas bancarias** para pagarles.
4. El "gasto que debo" **cuenta como gasto el día que ocurre** (presupuesto y
   categoría), pero el dinero sale de efectivo/banco solo cuando se paga; al
   pagar no se cuenta dos veces.
5. Pagos: **abonos libres** (cualquier monto, cuando sea, hasta saldar) +
   **cuota mensual opcional** que aparece en "Por pagar". Si lo pagado supera
   lo prestado, la diferencia es un gasto en la categoría **"Intereses"**.
6. Enfoque de construcción **1**: colecciones nuevas para deudas y contactos;
   cada movimiento de dinero de una deuda se anota además en el mes donde
   ocurre (como `transfers`).

## Decisiones tras la revisión
- **Cambiar el método de un gasto al editarlo**: a "Lo debo" → aparecen en el
  mismo formulario los campos de contacto y fecha máxima y se crea la deuda;
  de "Lo debo" a Efectivo/Banco → se borra la deuda (se pagó en el momento),
  bloqueado si ya tiene abonos.
- **Intereses**: el movimiento del mes lleva solo el principal (−50) y el
  interés es un gasto normal (−10) con el método elegido, `debtId` y categoría
  "Intereses". El chip de abonos muestra el principal; el interés va en
  "gastado". Un gasto es "a deber" cuando tiene `debtId` y `paymentMethod ==
  null` (el de intereses siempre tiene método).
- **"Intereses"** es una categoría normal (`interest`), elegible a mano.
- **Movimientos visibles** (elección del usuario: "como creas mejor" → A):
  préstamos recibidos y abonos aparecen como filas propias en Historial y en
  el detalle del día, sin contar como gasto.
- Escrituras: como el resto de la app (Firestore aplica en caché al instante),
  en secuencia: primero el mes, luego la deuda.

## Modelo
- `Contact` (`contacts/{id}`): `name`, `kind` (`person` | `bank` | `card`,
  solo para el ícono), `note?`, `accounts: [BankAccount]`.
- `BankAccount`: `id`, `bank`, `type` (`savings` | `checking` | `other`),
  `number`, `holder?` (titular), `idNumber?` (cédula/RUC).
- `Debt` (`debts/{id}`): `kind` (`loan` | `owed`), `title`, `contactId?`,
  `amount` (lo prestado / el gasto), `date` (origen), `dueDate?`,
  `method?` (dónde entró el préstamo; `null` en `owed`), `expenseId?` (gasto
  ligado de un `owed`), `installment?` (`amount`, `dayOfMonth`), `payments:
  [DebtPayment]`, `status` (`open` | `paid` | `forgiven`), `closedAt?`, `note?`.
- `DebtPayment`: `id`, `amount` (total pagado), `principal` (parte que baja la
  deuda), `interest` (= amount − principal, ≥ 0), `date`, `method`
  (`cash`/`bank`), `interestExpenseId?`.
- Derivados: `paid = Σ principal`, `remaining = amount − paid` (≥ 0),
  `isOverdue = dueDate < hoy && remaining > 0 && status == open`.
- En `MonthlyBudget`: `debtMovements: [DebtMovement]` con `id`, `debtId`,
  `paymentId?`, `amount` (+ entra / − sale), `method`, `date`, `label`.
- En `Expense`: `debtId?`. Un gasto con `debtId` y `paymentMethod == null` es
  un **gasto a deber** ("Lo debo").

## Efecto en el dinero
- `MonthSummary`: nuevos `debtIn` (Σ movimientos +), `debtOut` (Σ −) y
  `spentOnCredit` (Σ gastos a deber). `totalSpent` sigue incluyendo los gastos
  a deber (presupuesto y categorías los ven). `balance = carryOver + ingresos +
  debtIn − debtOut − (totalSpent − spentOnCredit)`.
- `availableByMethod` suma los `debtMovements` de ese método (como transfers).
- Por eso el cierre, el arrastre (`propagateFrom`) y la comparación de meses
  funcionan sin cambios de lógica: leen el mismo documento y los mismos gastos.

| Acción | Mes afectado | Saldo | Efectivo/banco | Presupuesto |
|---|---|---|---|---|
| Recibir préstamo $500 a banco | mes de `date` | +500 | banco +500 | — |
| Gasto a deber $20 comida | mes del gasto | — | — | +20 en Comida |
| Abono $100 a préstamo (banco) | mes del abono | −100 | banco −100 | — |
| Abono que supera lo que falta ($60 con $50 pendientes) | mes del abono | −60 | −60 | +10 en Intereses |
| Pagar el gasto a deber $20 (efectivo) | mes del pago | −20 | efectivo −20 | — |
| Perdonar deuda | — | — | — | — (se cierra, sin dinero) |

## Casos y reglas
- **Meses cerrados**: no se puede registrar un préstamo, abono, gasto a deber
  ni borrar/deshacer algo cuya fecha caiga en un mes cerrado
  (`MonthClosedException`, mismo mensaje). Una deuda sí puede tener origen en
  un mes cerrado y abonos en meses abiertos.
- **Abono**: monto > 0; fecha ≤ hoy; método obligatorio (efectivo/banco). Si
  supera `remaining`, se separa en principal + interés (y se avisa en la
  hoja: "Pagas $10 más de lo que falta: se registra como intereses"). Al
  quedar `remaining == 0`, la deuda pasa a `paid`.
- **Deshacer un abono**: quita el movimiento del mes y su gasto de intereses;
  la deuda vuelve a `open` si estaba `paid`.
- **Editar deuda**: título, contacto, fecha máxima, cuota y nota siempre;
  `amount` no puede quedar por debajo de lo ya pagado; en un préstamo, cambiar
  `amount`/`method`/`date` reescribe su movimiento de entrada (respetando meses
  cerrados).
- **Gasto a deber y su gasto**: se crea desde "Nuevo gasto" eligiendo
  **"Lo debo"** como método (además de Efectivo/Banco) o desde "Deber". Editar
  el monto del gasto actualiza `amount` de la deuda (no por debajo de lo
  pagado); borrar el gasto con deuda sin abonos borra la deuda; con abonos, se
  bloquea ("Esta deuda ya tiene pagos").
- **Borrar deuda**: solo sin abonos; un préstamo quita su movimiento de
  entrada; un `owed` pregunta si borrar también el gasto.
- **Perdonar** (`forgiven`): cierra la deuda sin mover dinero (el amigo te
  regaló la comida, el banco condonó). Lo pagado queda.
- **Cuota**: aparece en "Por pagar" del mes actual con su fecha
  (`dayOfMonth`, recortado al último día del mes) por `min(cuota, remaining)`
  menos lo abonado ese mes; desaparece cuando lo abonado en el mes ≥ cuota o
  la deuda se cierra. Una cuota del mes anterior no cubierta aparece como
  vencida (igual que los esperados).
- **Fecha máxima** vencida con saldo pendiente: etiqueta roja "Vencida".
- **Saldo insuficiente** en el método elegido: se avisa, no se bloquea (el
  saldo ya puede ser negativo hoy).
- **Contacto**: se puede crear al vuelo desde la hoja de deuda; borrar un
  contacto con deudas abiertas está bloqueado; con deudas cerradas, las deudas
  quedan con el nombre guardado (`contactName` copiado en la deuda).
  Número de cuenta con botón **Copiar**.
- **Sin contacto**: permitido (p. ej. "Préstamo del trabajo").

## UI
- Dashboard: tercer botón redondo **"Deber"** (rojo, `$`) con su raya
  separadora; abre la hoja "Nueva deuda" con dos opciones grandes: "Me
  prestaron dinero" / "Alguien pagó por mí". No aparece en meses cerrados.
- Bajo los botones, si hay deudas abiertas, una línea discreta tocable:
  "Debes $1,240 · 2 deudas ›" (roja si alguna está vencida) → pantalla Deudas.
- **Pantalla Deudas** (también desde el menú ☰): total que debes, lista de
  deudas abiertas (contacto, título, falta, barra de progreso, fecha máxima /
  cuota), sección plegada de pagadas/perdonadas; acceso a Contactos.
- **Detalle de deuda** (hoja): resumen, contacto con sus cuentas (Copiar),
  historial de abonos (deshacer), acciones: Abonar, Editar, Perdonar, Borrar.
- **Abonar** (hoja): monto (sugiere la cuota o lo que falta), fecha, método.
- **Contactos**: lista + hoja de edición con cuentas.
- Estilo y movimiento: kit existente (`showAppSheet`, `Pressable`,
  `FadeSlideIn`, `AnimatedAmount`, `SectionLabel`), colores de `AppTheme`
  (deuda = `danger`).
- Saldo: chip "+$500 préstamos" en el desglose cuando `debtIn > 0`, y
  "−$100 abonos" cuando `debtOut > 0`.

## No objetivos
- Lo que **me deben** a mí (préstamos que yo hago). Queda para después; el
  modelo (`kind`) lo permite añadir.
- Tasas de interés, tablas de amortización, notificaciones push, varias
  monedas, autenticación.

## Enfoques considerados
1. **Elegido**: colecciones `debts`/`contacts` + `debtMovements` en el mes.
   Saldo/cierre/solo lectura no cambian de fondo. Coste: doble escritura.
2. Calcular todo desde `debts` al vuelo: una sola fuente, pero saldo, cierre y
   comparación tendrían que consultarla siempre.
3. Reutilizar ingresos extra y gastos: los abonos inflarían el presupuesto y
   el gasto a deber se contaría dos veces. Descartado.

## Para quien construye
Textos exactos, iconos, orden de campos en las hojas y detalle visual de cada
pantalla, siguiendo el estilo actual.
