# Cap de volumen en taper en el AdjustmentEngine, no una regla standalone

**Date**: 2026-10-25

## Decision
"Un taper no se arregla subiendo volumen" (AC de NUTRI-013) se implementa
como un cap sensible al contexto dentro de `AdjustmentEngine#cap`
(`cap_taper_volume`), el mismo mecanismo que ya usa `max_calorie_adjust_pct`
— no como una nueva `CheckinRules::RuleR12` registrada en `RULES`.

## Discarded alternative
Una `RuleR12` independiente que se dispara cuando `ctx.current_phase ==
"taper"` y suprime el ajuste de volumen. No funciona con la arquitectura
actual de `AdjustmentEngine`: el motor elige **una única regla
gobernante** por prioridad (no combina resultados de varias reglas). Si
R12 tuviera prioridad alta, anularía incorrectamente reducciones de
volumen legítimas de R7 (fatiga) o R8 (deload) durante un taper. Si
tuviera prioridad baja, nunca se dispararía porque ninguna regla R1-R10
emite hoy un `delta_volume_pct` positivo que pudiera "ganar" y necesitar
supresión.

## Why
El cap opera *después* de que el motor ya eligió la regla gobernante,
igual que el cap de calorías — es un ajuste transversal a cualquier
resultado, no una regla que compite por prioridad. Esto preserva R7/R8
intactos (siguen reduciendo volumen en taper, que es correcto) y deja
protegido el caso en que una futura regla sí emita volumen positivo.

## Accepted cost
La protección no tiene hoy un caso real que la dispare (ninguna regla
actual sube volumen) — es una guarda para un caso futuro/no detectado,
documentada como tal en el código (`adjustment_engine.rb`) para que no se
lea como comportamiento observado en producción.
