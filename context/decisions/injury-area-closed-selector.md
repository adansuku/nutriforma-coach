# Selector cerrado de zona para lesiones, no texto libre

**Date**: 2026-07-28

## Decision
La pantalla `/(app)/injuries` restringe el campo `area` a un selector cerrado
de chips (`INJURY_AREAS` en `mobile/src/constants/profile-options.ts`) con
las 10 zonas de `Rules::InjuryZoneMap::ZONES` (backend), en vez de un input
de texto libre — aunque el contrato de API (`POST /profiles/injuries`)
acepta cualquier string en `area`.

## Discarded alternative
Texto libre sin restricción, fiel 1:1 al contrato de API. Descartado porque
`Rules::InjuryZoneMap` solo excluye ejercicios para esas 10 zonas exactas
(fail-open por diseño en el backend: una zona no reconocida no excluye nada,
sin avisar). Un usuario escribiendo "espinilla" o "rodilla derecha" habría
declarado una lesión que el generador de planes ignora por completo, sin
ninguna señal de que no tuvo efecto.

## Why
La lesión solo es valiosa si excluye ejercicios contraindicados — es el
objetivo explícito del ticket (NUTRI-006). Un selector cerrado garantiza que
toda lesión declarada desde la app sí surte efecto en el plan generado.

## Accepted cost
- Acoplamiento manual entre `INJURY_AREAS` (mobile) y
  `Rules::InjuryZoneMap::ZONES` (backend): no hay endpoint que exponga las
  zonas válidas, así que un cambio en una lista sin el mismo cambio en la
  otra las desincroniza en silencio.
- Menos expresividad para el usuario (no puede describir zonas fuera del
  mapa); mitigado con el campo `note` libre para detalle adicional, que no
  afecta al motor de reglas pero sí queda visible para el equipo.
- El propio mapa de zonas es provisional (pendiente de validación por el
  socio experto, igual que el resto del motor de reglas — ver
  `docs/05-reglas/motor-reglas.md §5`), así que este selector heredará
  cualquier cambio futuro en esa lista.
