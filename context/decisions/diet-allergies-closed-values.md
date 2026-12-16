# Dieta y alergias como valores cerrados validados en backend

**Date**: 2026-12-16

## Decision
`profiles.diet_prefs` y `profiles.allergies` pasan a `string[]` con valores
cerrados (`Profile::DIET_PREFS`, `Profile::ALLERGIES`), validados en el
modelo solo cuando el valor cambia. `Rules::RecipeFilter` filtra el catálogo
con ellos (generador, `GET /recipes`, `ApplySubstitution`). Los alérgenos se
leen de `foods.allergens` agregados por receta (`Recipe.with_allergens`),
poblados en `lib/tasks/catalog.rake`. Al filtrar, un valor no reconocido ya
guardado se ignora (fail-open).

## Discarded alternative
Mantener texto libre y emparejarlo con el catálogo por coincidencia de
palabras ("vegetariano", "frutos secos", "sin gluten"…). Descartado: el
emparejamiento sería frágil y una alergia mal escrita quedaría ignorada sin
señal, que es justo el fallo que el ticket quiere evitar. Mismo razonamiento
que `injury-area-closed-selector.md`.

## Why
Una alergia declarada solo protege si el motor la reconoce de forma fiable.
Con valores cerrados en backend el contrato queda fijado para que la app
pase a un selector de chips (NUTRI-067).

## Accepted cost
- Hasta NUTRI-067 la app sigue enviando un string, que el backend ignora:
  lo que se escribe en el onboarding no se guarda. No empeora la seguridad
  frente a antes (el generador ya ignoraba el texto), pero el aviso al
  usuario llega con ese ticket.
- Pescado y marisco comparten el valor `marisco` (simplificación del MVP,
  pendiente del socio experto).
- `foods.allergens` se mantiene a mano en el seed (`ALLERGENS_BY_FOOD`); un
  alimento nuevo sin alérgenos declarados no se filtra.
