# Movimiento de la app: tokens + `useMotion`, háptica opcional

**Date**: 2026-12-21

## Decision
Toda animación de la app pasa por `hooks/use-motion.ts` (`useMotion()`): duraciones
de los tokens `Motion` (`fast` 150, `base` 220, `slow` 250, *ease-out*) y presets de
reanimated (`fade`, `slideUp`, `pop`, `sheet`) que son `undefined` con *Reduce
Motion* (nada se anima, el feedback de texto sigue). La respuesta al pulsar usa los
tokens `Pressed` (0,7) y `Disabled` (0,4), distintos entre sí. La háptica va en
`lib/haptics.ts` (`expo-haptics`): no hace nada en la web, se traga los errores y
nunca es necesaria para entender la acción. Las hojas inferiores usan `Sheet`
(`Modal animationType="none"` + animación propia), no `animationType="slide"`.

## Discarded alternative
Duraciones a mano en cada componente y `Modal animationType="slide"` (lo que había):
la duración del `slide` nativo no se controla y no respeta *Reduce Motion* (T1, T2 de
la auditoría de 2026-12).

## Why
Un único punto garantiza el criterio de aceptación de NUTRI-113 («ninguna animación
con Reduce Motion») y la horquilla 150–250 ms de `sistema-visual.md`, y se prueba una
sola vez.

## Accepted cost
Animaciones nuevas deben usar el hook (revisión en code review). Los selectores de
fecha y hora siguen siendo campos con máscara (`lib/masks.ts`) en vez de selectores
nativos: provisional, sin soporte web del selector nativo.
