# Verificar generadores con specs E2E contra el catálogo sembrado real

**Date**: 2026-07-25

## Decision
Para verificar que `GenerateTrainingPlan`/`GenerateNutritionPlan` (y, por extensión,
cualquier servicio que dependa del catálogo publicado) producen un resultado
correcto, los specs siembran el catálogo real (`catalog:seed`, dentro de la
transacción del test) e invocan el servicio real — en vez de mockear/factory-ar
`Exercise`/`Recipe` a mano con datos mínimos ad-hoc.

## Discarded alternative
Testear con factories artesanales por spec (p. ej. crear 5 `Exercise` sueltos
solo para ese test). Es más rápido de escribir por test individual, pero no
detecta si el catálogo *real* (el que corre en producción/demo) es realmente
suficiente — que es justo lo que NUTRI-007 necesitaba probar.

## Why
El riesgo real de NUTRI-007 no era "¿el código del builder funciona?" (ya
tenía specs unitarios con factories) sino "¿el catálogo que vamos a sembrar
en dev/demo es *suficiente* para que el builder no devuelva un plan vacío?".
Solo un test que siembra los datos reales y corre el servicio real responde
a esa pregunta. Ya destapó un bug real de Rake (ver
[[rake-reenable-not-transitive]]) que un test con factories nunca habría
encontrado.

## Accepted cost
Estos specs son más lentos que un unit test con factories (siembran ~90 filas
por ejemplo) y acoplan el test al contenido del seed — si se cambia
`catalog.rake`, hay que revisar que estos specs sigan teniendo suficientes
candidatos. Se acepta porque es exactamente la garantía que se buscaba.
