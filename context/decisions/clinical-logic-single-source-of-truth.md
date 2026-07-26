# Lógica clínica/de seguridad en un helper puro, no duplicada inline

**Date**: 2026-07-26

## Decision
Cualquier condición derivada de datos clínicos o de seguridad (líneas rojas de
`docs/06-microbiota/enfoque-microbiota.md`, umbrales del motor de reglas) que la
UI necesite evaluar en más de un sitio debe vivir en una función pura y testeada
(p. ej. `mobile/src/features/checkin/clinical.ts`), nunca recalculada inline en
cada punto de uso.

## Discarded alternative
Calcular la condición del disclaimer clínico por separado en cada rama del
componente (formulario en curso vs resumen histórico), cada una leyendo su
propia fuente de datos (`form` local vs `Checkin` persistido).

## Why
Es exactamente lo que causó el bug real encontrado en `/nova-review` de
NUTRI-008: la condición del disclaimer se recalculaba en dos sitios de
`checkin.tsx` — una leía el `form` (correcto solo para el caso en curso), la
otra reusaba esa misma variable en la vista de resumen histórico, donde el
`form` está vacío. Resultado: un usuario con señales digestivas fuera de rango
podía ver su resumen semanal sin el disclaimer obligatorio. Con una función
pura que recibe los datos explícitamente (`{ digestBloating, digestTransit,
rule }`), cada call site pasa su propia fuente de datos y no hay forma de que
diverjan silenciosamente.

## Accepted cost
Un archivo más por cada pieza de lógica clínica reutilizada; para condiciones
usadas una sola vez no compensa la indirección — el criterio es "se usa en más
de un sitio o toca una línea roja clínica", no todo cálculo derivado.
