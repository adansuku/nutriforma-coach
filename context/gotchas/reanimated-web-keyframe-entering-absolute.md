# En web, una entrada con `Keyframe` propio deja el elemento en `position: absolute`

Un `Animated.View` con `entering={new Keyframe({...})}` se ve bien al montarse
en la web, pero entre uno y dos segundos después Reanimated (4.5.0) le escribe
en línea `position: absolute` con `top`/`left`/`width`/`height` fijos. El
elemento sale del flujo y lo que viene detrás sube y se le monta encima.

Síntoma real: en `/checkin` el botón «Siguiente» saltaba de y≈322 a y≈100 y
tapaba la pregunta «¿Cuánto pesas?». Lo mismo le pasaba a cualquier pantalla
con el preset `slideUp` o `pop` de `hooks/use-motion.ts`. En iOS y Android no
ocurre: es solo la implementación web.

Causa: en `layoutReanimation/web/componentUtils.ts`, `setElementAnimation`
programa una limpieza para las animaciones que no son de las predefinidas
(`if (!(animationName in Animations))`). Esa limpieza elimina la regla CSS
generada para el keyframe y, como las entradas se lanzan con
`shouldSavePosition = true`, llama a `setElementPosition`, que fija el
elemento en absoluto. El retardo es la duración × 5 (220 ms → 1,1 s), por eso
no se ve al momento. Las animaciones predefinidas (`FadeIn`, `FadeInDown`,
`SlideInDown`…) no pasan por esa rama. El código sigue igual en la rama `main`
de Reanimated a 2026-12-28.

Fix/patrón: en web, no usar `Keyframe` propio en `entering`. `useMotion`
devuelve en web la predefinida más parecida (`FadeInDown` para `slideUp`,
`FadeIn` para `pop`) y mantiene el keyframe exacto de 8 px en nativo. Si se
añade un preset nuevo con `Keyframe`, darle también su alternativa web.

Cómo comprobarlo: exportar la web (`npx expo export --platform web --clear`),
abrir la pantalla y mirar pasados dos segundos que el contenedor animado
sigue en `position: relative`. Jest no lo detecta: el mock manual de
Reanimated no ejecuta animaciones
(ver `reanimated-jest-mock-manual.md`).

Ver `mobile/src/hooks/use-motion.ts` y su test.
