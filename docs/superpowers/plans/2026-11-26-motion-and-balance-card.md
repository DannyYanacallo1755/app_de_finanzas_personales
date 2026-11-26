# Base compartida, transiciones y tarjeta de saldo — Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** Kit de movimiento y componentes compartidos usados en toda la app, y la nueva tarjeta de saldo del Dashboard.

**Architecture:** Widgets sin estado global en `lib/ui/core/motion/` y `lib/ui/core/widgets/`; las pantallas solo los componen. Sin dependencias nuevas.

**Tech Stack:** Flutter (SDK ^3.11), Provider, flutter_test.

**Spec:** `docs/superpowers/specs/2026-11-26-motion-and-balance-card-design.md`

## Global Constraints
- Colores solo de `AppTheme`. iOS: rutas Cupertino (swipe-back intacto).
- Duraciones: `fast` 150 ms, `medium` 250 ms, `slow` 400 ms; entrar `easeOutCubic`, salir `easeInCubic`; escalonado 50 ms por elemento.
- Con `MediaQuery.disableAnimationsOf(context)` todo aparece sin animar.
- Toques ≥ 44 px.

## Review Focus
- Cambiar de mes rápido varias veces: no deben quedar animaciones a medias ni montos de otro mes (AnimatedAmount anima al valor final).
- Volver de Historial a Inicio conserva el filtro y el scroll (estado preservado).
- Reducir movimiento activado: nada se queda invisible (FadeSlideIn muestra el hijo de inmediato).
- Mes cerrado: los botones redondos no aparecen (sigue la solo lectura).
- Tests existentes con keys `hero-add-income`, `hero-move-money`, `hero-wallet` siguen funcionando.

---

### Task 1: Kit de movimiento
**Files:** Create `lib/ui/core/motion/motion.dart`, `pressable.dart`, `fade_slide_in.dart`, `animated_amount.dart`, `animated_progress_bar.dart`. Test `test/ui/core/motion_test.dart`.
**Produces:** `Motion.fast/medium/slow`, `Motion.enter/exit`, `Motion.stagger(int i)`; `Pressable({child, onTap, scaleTo = 0.96, haptic = true})`; `FadeSlideIn({child, index = 0, offset = 16})`; `AnimatedAmount({value, style, format})`; `AnimatedProgressBar({value, color, background, height})`.
- [ ] Tests: `FadeSlideIn shows child immediately when animations are disabled`; `AnimatedAmount ends at the target value`; `Pressable calls onTap`.
- [ ] Implementar; `add_expense_screen.dart` usa `Pressable` en lugar de `_BounceTap`.

### Task 2: Componentes compartidos
**Files:** Create `lib/ui/core/widgets/app_sheet.dart`, `section_label.dart`. Modify las 10 hojas y 4 `_SectionLabel`.
**Produces:** `Future<T?> showAppSheet<T>({required BuildContext context, required WidgetBuilder builder})`; `SheetHandle`; `SectionLabel(String text)`.
- [ ] Reemplazar las llamadas a `showModalBottomSheet` (salvo `day_detail_sheet`, que tiene fondo propio) y los `_SectionLabel` duplicados.
- [ ] `flutter test` verde.

### Task 3: Transiciones de navegación
**Files:** `home_screen.dart` (tabs), `dashboard_tab.dart` (cambio de mes y entrada escalonada).
- [ ] Tabs: pila con `AnimatedOpacity` + `IgnorePointer` + `TickerMode` (conserva estado).
- [ ] Mes: `AnimatedSwitcher` por `monthKey`/carga; secciones con `FadeSlideIn(index: i)`.

### Task 4: Tarjeta de saldo B
**Files:** `hero_section.dart`.
- [ ] Tarjeta con gradientes radiales turquesa/violeta sobre `cardBg`, `AnimatedAmount` en el saldo, chips de desglose, efectivo/banco dentro (key `hero-wallet`), botones redondos 50 px con `Pressable` (keys `hero-add-income`, `hero-move-money`).
- [ ] Presupuesto actual con `AnimatedAmount`, `AnimatedProgressBar`, "Configurar" con `Pressable`, píldoras 10 px.
- [ ] `flutter analyze` y `flutter test` verdes.
