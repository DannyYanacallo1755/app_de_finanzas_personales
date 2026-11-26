# Base compartida, transiciones fluidas y tarjeta de saldo

## Por qué
El usuario (usa la app en iOS) quiere que toda la app se sienta tan fluida como
la pantalla de nuevo gasto, quitar código repetido y pulir la parte superior del
Dashboard conservando colores y estilo.

## Decisiones del usuario
- Tarjeta de saldo = mockup **B** (tarjeta con brillo turquesa/violeta, efectivo
  y banco dentro, acciones como botones redondos tipo Wallet).
- Presupuesto = **el actual** (número grande, "Configurar", barra, texto y
  píldoras), solo con la letra pequeña de las píldoras de 9 → 10 px.
- iOS: se conserva el deslizamiento para volver atrás en todas las pantallas
  (transiciones Cupertino nativas; nada de container transform).
- Botón "Deber" llega con la función de deudas (siguiente ronda).

## Objetivos
1. **Kit de movimiento** en `lib/ui/core/motion/`: tiempos/curvas únicos,
   `Pressable` (rebote + háptica, sale del `_BounceTap` del gasto),
   `FadeSlideIn` (entrada escalonada), `AnimatedAmount` (monto que cuenta),
   `AnimatedProgressBar`. Respeta "Reducir movimiento" de iOS.
2. **Componentes compartidos** en `lib/ui/core/widgets/`: `showAppSheet`
   (las 10 hojas iguales, con animación de entrada más suave), `SheetHandle`,
   `SectionLabel` (hoy duplicado 4 veces).
3. **Transiciones**: Inicio ↔ Historial con fundido (conservando estado);
   cambio de mes con fundido en lugar del círculo de carga; el contenido de
   Dashboard y hojas entra escalonado; montos y barras animados.
4. **Tarjeta de saldo B** + presupuesto actual pulido (toques ≥ 44 px, rebote).

## No objetivos
- Rediseñar otras pantallas. Función "Deber" (ronda C).

## Enfoques
- Kit propio sin dependencias (elegido, por iOS: mantiene el swipe-back).
- Paquete `animations` (container transform del + a la pantalla): descartado,
  rompe el swipe-back en esa pantalla.
- `flutter_animate` en todo: dependencia nueva sin ganancia sobre lo propio.
