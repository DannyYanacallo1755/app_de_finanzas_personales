# Mejoras de la app de finanzas — Diseño

Fecha: 2026-09-15

## Problema

Cada mes es un documento aislado en Firestore (`users/local_user/budgets/yyyy-MM`).
`AppProvider._loadMonth()` solo lee el documento del mes seleccionado, así que:

- El dinero que sobra (o falta) al terminar un mes **no pasa al siguiente**.
- Un mes nuevo empieza **sin configuración** (ingresos, presupuesto, categorías).
- No existe ningún momento de "cierre" para revisar el mes y corregir olvidos.

## Decisiones del usuario

| Tema | Decisión |
|------|----------|
| Saldo negativo | **Se arrastra también.** Si el mes termina en −50, el siguiente empieza con −50. |
| Apertura del cierre | **Automática + manual.** Al abrir la app, si hay un mes anterior sin cerrar se muestra el resumen. También hay un botón "Cerrar mes". |
| Configuración del mes nuevo | **Se pregunta en el modal:** "Usar la misma configuración" o "Configurar desde cero". |
| Extras | Gastos recurrentes, comparativa entre meses, método de pago (efectivo/banco), buscar y filtrar. |

## Reglas de negocio

- **Saldo del mes** = saldo arrastrado + ingreso base + ingresos extra − total gastado.
  Se redondea a centavos.
- **Cerrar el mes M**:
  1. Marca M como cerrado (`closed`, `closedAt`, `closingBalance`).
  2. Si M+1 no existe, lo crea: copiando la configuración de M (sin ingresos extra)
     o vacío, según lo que elija el usuario.
  3. Guarda en M+1 `carryOver = saldo de M` y `carryOverFrom = M`. Si M+1 ya existía,
     conserva su configuración y solo cambia el saldo arrastrado.
- **Meses pendientes**: se pide cerrar el mes configurado **más antiguo** anterior al mes
  actual que siga abierto. Al cerrarlo, si queda otro pendiente, se muestra el siguiente.
  Los meses sin documento de presupuesto no se piden.
- **Edición después del cierre**: agregar, editar o borrar un gasto (o un ingreso extra)
  de un mes cerrado recalcula su `closingBalance` y el `carryOver` de los meses
  siguientes, en cadena, mientras sigan cerrados y enlazados por `carryOverFrom`.
- **Cerrar antes de tiempo**: se permite cerrar el mes en curso. Se avisa de que los gastos
  posteriores también se descontarán del saldo que pasa (se aplica la regla anterior).
- **"Más tarde"**: posponer el cierre no lo vuelve a mostrar en la misma sesión.

## Modal de cierre (resumen del mes)

- Resultado principal: "Te sobraron $X" / "Te faltaron $X".
- Desglose: saldo anterior, ingreso base, ingresos extra, gastado, presupuesto usado.
- Top 3 categorías de gasto.
- "¿Olvidaste algo?": **+ Gasto** (con la fecha dentro del mes) y **+ Ingreso extra**.
  El resumen se actualiza en vivo.
- Si el mes siguiente no existe: elegir "Usar la misma configuración" / "Desde cero".
- Botón: "Cerrar mes y pasar $X a <mes>" (o "arrastrar −$X").
- Si el mes ya está cerrado, el mismo modal sirve para consultar el resumen.

## Bugs encontrados en la revisión

1. **Condición de carrera al cambiar de mes**: si se cambia rápido, un `getBudget` lento
   puede pisar el presupuesto del mes correcto, y los gastos del mes anterior se ven
   con `loading = false` hasta que llega el nuevo stream.
2. **La quincena activa usa `DateTime.now()`** aunque se esté viendo un mes pasado.
3. **Agregar gasto viendo un mes pasado** guarda la fecha de hoy (se va al mes actual).
   El selector de fecha también borra la hora del gasto.
4. **`BudgetSetupScreen._save` crea un `MonthlyBudget` nuevo** con `set()`: borraría
   cualquier campo que la pantalla no conozca (el saldo arrastrado y el cierre).
5. `use_build_context_synchronously` al borrar desde `AddExpenseScreen`.
6. El único test (`widget_test.dart`) es la plantilla del contador y falla.
7. Código muerto: `budget_setup_screen.dart.bak` (versionado en git),
   `BudgetOverviewCard` y `CategoryProgressCard` (sin uso).
8. 152 avisos de `flutter analyze` (APIs deprecadas: `withOpacity`, `activeColor`,
   `dialogBackgroundColor`, y otros lints).
9. `AppProvider` crea `FirestoreService` internamente, así que no se puede testear.
10. `home_screen.dart` tiene 2337 líneas.
11. Las celdas del calendario de actividad (`_BounceCellState`) crean su
    `AnimationController` de forma perezosa: si una celda nunca se toca, `dispose()` lo
    crea con el widget desactivado y lanza un error en debug al desmontar el calendario.
12. Los títulos "Gastos del mes", "Gastos recientes" y "Actividad del mes" están en `Row`
    sin `Expanded` y se desbordan con letra grande.

Fuera de alcance (recomendación): el usuario fijo `local_user` sin autenticación implica
que las reglas de Firestore no pueden proteger los datos. Conviene añadir Firebase Auth
y reglas por `uid` en un trabajo aparte.

## Extras

- **Método de pago**: cada gasto puede ser efectivo o banco. Si el mes separa ingresos
  en efectivo/banco, el inicio muestra cuánto queda de cada uno.
- **Buscar y filtrar** (historial del mes): texto, categorías, rango de monto y método.
- **Gastos recurrentes**: plantillas (monto, categoría, descripción, día del mes, método).
  Se registran solas cuando llega su día (una vez por mes, sin duplicar). El inicio
  muestra el total de fijos pendientes del mes; el modal de cierre lista los que vendrán.
  Un gasto fijo creado después de su día empieza el mes siguiente (para no duplicar un
  pago ya anotado). Limitación conocida: si la app no se abre en todo un mes, los fijos
  de ese mes no se crean solos (se pueden añadir desde su cierre).
- **Comparativa entre meses**: últimos 6 meses con ingresos, gastado y saldo, y la
  variación por categoría respecto del mes anterior.

## Arquitectura

Capas según `flutter-apply-architecture-best-practices`, manteniendo `provider` +
`ChangeNotifier` (ya usados en la app):

```text
lib/
├── data/
│   ├── services/firestore_service.dart        # referencias a colecciones
│   └── repositories/                          # interfaces + implementaciones Firestore
├── domain/
│   ├── models/                                # modelos, MonthKey, Money, MonthSummary
│   └── use_cases/                             # MonthClosingService, generador de recurrentes, filtros, comparativa
└── ui/
    ├── core/                                  # AppProvider, tema, widgets compartidos
    └── features/<feature>/{view_models,views}/
```

Los repositorios se inyectan por constructor. Los tests usan repositorios en memoria
(`test/fakes/`), sin Firebase.

## Planes

- Parte 1: `docs/superpowers/plans/2026-09-15-parte-1-saldo-y-cierre-de-mes.md`
- Parte 2: `docs/superpowers/plans/2026-09-15-parte-2-funcionalidades-extra.md`
