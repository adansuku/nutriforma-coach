# La guía de una carrera se calcula al leer el plan

**Date**: 2026-12-17

## Decision
`sessions[].guide` (NUTRI-107) no se guarda: `Rules::RunSessionGuide` la calcula
en cada respuesta a partir del tipo y los minutos de la sesión, el nivel del
perfil y la fase del objetivo en la fecha de la sesión.

## Discarded alternative
- **Columna `jsonb` en `sessions`**, rellenada al generar: exige migración y
  arrastrarla por copiar, mover y deshacer en el calendario; los planes ya
  generados quedarían sin guía.

## Why
Los valores son provisionales: al validarlos el experto, cambian todos los
planes sin regenerarlos. A cambio, un plan pasado muestra la guía con los
valores y el nivel actuales, no con los de entonces.
