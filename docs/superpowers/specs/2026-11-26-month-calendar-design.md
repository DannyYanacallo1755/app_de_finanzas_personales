# Calendario de meses + meses cerrados de solo lectura

## Por qué
Hoy solo se navega mes a mes con flechas. El usuario quiere saltar directo a la
contabilidad de meses anteriores con un calendario de diseño propio, viendo de un
vistazo el estado de cada mes. Además espera que un mes ya cerrado no se pueda
modificar (hoy sí se puede, lo que alteraría el saldo que pasó al mes siguiente).

## Objetivos
1. **Calendario de meses**: al tocar el nombre del mes en el Dashboard
   (`month_picker.dart`) se abre una hoja inferior con la cuadrícula de 12 meses
   del año y selector de año (‹ 2026 ›). Las flechas actuales se mantienen.
   - Cada casilla muestra: mes, estado (🔒 cerrado / ⚠ pasado sin cerrar /
     ● actual / sin datos) y, si está cerrado, su saldo final
     (`closingBalance`, verde si ≥ 0, rojo si < 0).
   - Meses futuros deshabilitados. Tocar un mes llama a `changeMonth` y cierra.
   - Datos: `BudgetRepository.getAllBudgets()` al abrir la hoja.
   - Estilo propio de la app (paleta oscura de `AppTheme`, casillas redondeadas,
     mes seleccionado resaltado con `primary`), no el `showDatePicker` estándar.
2. **Solo lectura para meses cerrados** (opción A elegida por el usuario):
   un mes pasado abierto sigue editable hasta cerrarlo; uno cerrado no.
   - UI: viendo un mes cerrado se ocultan el botón + de gasto, la edición de
     gastos (tocar un gasto abre en modo vista o no hace nada), configurar
     presupuesto, ingresos/transferencias y pagar esperados.
   - Respaldo en `AppProvider`: las escrituras (agregar/editar/borrar gasto,
     presupuesto, ingresos, transferencias) que caen en un mes cerrado se
     rechazan; la UI muestra "Ese mes está cerrado". Cubre el caso de elegir con
     el selector de fecha un día de un mes cerrado.

## No objetivos
- Reabrir un mes cerrado (no se pidió).
- Cambiar la lógica de cierre ni el arrastre de saldo.

## Enfoques considerados
- **Hoja inferior propia con cuadrícula de meses (elegido)**: encaja con las
  demás hojas de la app y permite mostrar el estado de cada mes.
- `showDatePicker`/paquete de calendario: es de días, no de meses, y no permite
  mostrar saldo ni estado — descartado.
- Pantalla completa de historial: más pesada de lo necesario para elegir un mes.

## Para quien construye
Detalles visuales finos, textos exactos y cómo se ve un gasto en modo vista.
