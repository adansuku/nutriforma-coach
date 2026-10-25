# GOAL/PHASE como tablas separadas (no embebido en PROFILE/TRAINING_PLAN)

**Date**: 2026-09-24

## Decision
`GOAL` (objetivo puntual con fecha) y `PHASE` (fase del macrociclo:
base/build/peak/taper) son tablas nuevas y separadas, no columnas añadidas
a `PROFILE` ni a `TRAINING_PLAN`. `TRAINING_PLAN` gana `phase_id` como FK
nullable.

## Discarded alternative
1. Columnas nuevas directamente en `PROFILE` (`goal_event`, `goal_date`,
   …): mezclaría el objetivo genérico permanente (`PROFILE.goal`, un enum)
   con el objetivo puntual con fecha en la misma fila, y no escala a
   múltiples objetivos históricos de un mismo perfil.
2. Campos de fase embebidos directamente en `TRAINING_PLAN`
   (`phase_type`, `phase_params`): no permite que NUTRI-013 consulte o
   reutilice una fase entre varios planes semanales del mismo macrociclo.

## Why
`docs/10-decision-objetivos/coach-semanal-vs-planificador-meta.md` ya fija
que el modelo con fecha es un superconjunto del actual, no un reemplazo.
Tablas separadas preservan el caso "sin fecha" intacto (sin tocar
`PROFILE` ni forzar backfill) y dejan el hueco estructural limpio para que
NUTRI-013 implemente el motor de asignación de fases sin tener que
renegociar el esquema de este ticket.

## Accepted cost
Una capa más de joins (`Profile → Goal → Phase`, `TrainingPlan → Phase`)
frente a tener todo en una sola tabla. Se acepta porque evita mezclar dos
conceptos de "objetivo" distintos en el mismo lugar.
