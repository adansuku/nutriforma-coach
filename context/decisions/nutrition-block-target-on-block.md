# Objetivo nutricional guardado en el propio bloque (`blocks.target`)

**Date**: 2026-12-17

## Context
NUTRI-052 pide un editor de días de dieta con «desviación respecto al
objetivo» y «escalar el día a un objetivo». Los bloques no tienen cliente
(son plantillas de la organización), así que no hay un objetivo del que
colgarse: había que decidir dónde vive.

## Decision
Columna aditiva `blocks.target` (jsonb, nula) con `{ kcal, protein, carbs,
fat }`, cada clave opcional (kcal entero 100–10 000, gramos 0–1 000), solo en
los tipos de dieta (`meal`, `nutrition_day`, `nutrition_week`; en uno de
entreno → 422). La normaliza y valida el PORO `Nutrition::BlockTarget`. La API
§12 la acepta y la devuelve. Escalar fija `target.kcal` al objetivo y escala
los macros en la misma proporción (o los quita si no había kcal). La
desviación (`Nutrition::TargetDeviation`) se calcula al leer: ±5 % ok, ±10 %
cerca, más allá lejos (provisional).

## Discarded alternative
- **Objetivo solo en el editor, sin guardar**: cero cambios de esquema, pero
  un «día tipo de 2 000 kcal» pierde su objetivo al recargar y la desviación
  deja de tener sentido al volver a abrirlo.
- **Objetivo del cliente** (último plan o perfil): los bloques son
  plantillas sin cliente; eso es cosa de aplicar el bloque (NUTRI-053).

## Why
El objetivo forma parte de la plantilla («día de 2 000 kcal, 140 g de
proteína») y se reutiliza con ella. Una columna jsonb es aditiva, reversible y
no necesita tabla nueva.

## Accepted cost
- Un campo más en el contrato de bloques (§12).
- No se filtra por objetivo en SQL (no hace falta todavía).
