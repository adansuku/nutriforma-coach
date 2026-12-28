# Deuda de lint preexistente: arreglarla, no silenciarla

**Date**: 2026-07-23

## Decision
Al activar por primera vez un linter/regla en un paquete que nunca lo tuvo (mobile
CI, NUTRI-003) y aparecer errores en código preexistente ajenos al ticket, la
opción por defecto es **arreglar el código de verdad**, no silenciarlo.

## Discarded alternative
- `eslint-disable` puntual con comentario en los sitios afectados.
- Desactivar la regla globalmente en `eslint.config.js`.
- Dejar el job de lint como `continue-on-error` (no bloqueante) en CI.

Las tres opciones dejaban el CI "verde" sin resolver el problema que la regla
señalaba, y las dos primeras además apagan la señal para código futuro.

## Why
`react-hooks/set-state-in-effect` (regla nueva de `eslint-config-expo` para
React 19) detectó dos casos reales: `use-color-scheme.web.ts` usaba
`setState` en un effect para simular hidratación (patrón que
`useSyncExternalStore` resuelve sin ese problema), y `plan.tsx` llamaba
`setLoading(true)` de forma redundante al inicio de un fetch-on-mount (el
estado ya arrancaba en `true`). Ambos eran arreglables sin cambiar
comportamiento observable. Silenciar el aviso habría dejado el bug de origen
y, peor, sentado el precedente de "si la regla molesta, se apaga" para el
resto del proyecto.

## Accepted cost
El ticket de infraestructura (NUTRI-003) tocó dos ficheros de producto fuera
de su scope literal (`use-color-scheme.web.ts` de scaffold, `plan.tsx` de
NUTRI-001). Se justifica porque sin arreglarlos el job de lint de CI no podía
nacer en verde — es un prerequisito real, no un scope-creep gratuito.
