# NUTRI-067: Selector cerrado de dieta y alergias en la app

## Story
Como deportista, quiero marcar mi dieta y mis alergias en una lista cerrada, para que el generador las respete de verdad.

## Goal
Lo que el usuario declara en el onboarding y en editar perfil se guarda como `string[]` de valores cerrados y llega al filtro de recetas.

## Context
Desde NUTRI-022 el backend solo acepta arrays de `Profile::DIET_PREFS` / `Profile::ALLERGIES` e ignora un string. La app sigue enviando texto libre: hoy una alergia escrita no se guarda (riesgo de seguridad alimentaria).

## Scope
### In scope
- Chips multiselección en los pasos de dieta y alergias del wizard (onboarding + editar perfil).
- `ProfileInput.diet_prefs` / `allergies` → `string[]`.
- Mostrar el mensaje del `422` del backend en onboarding y editar perfil.
- Aviso en Plan cuando `POST /nutrition-plans/generate` devuelve `unfilled_meals` no vacío.
### Out of scope
- Backend (hecho en NUTRI-022). Aversiones en texto libre (NUTRI-041).

## Closed decisions
- Valores (iguales al backend): dieta `vegetarian, vegan, gluten_free, lactose_free`; alergias `huevo, lactosa, frutos_secos, marisco, gluten`. Constantes `DIET_PREFS` / `ALLERGIES` en `mobile/src/constants/profile-options.ts`, etiquetas por i18n (`profile.diet.*`, `profile.allergy.*`).
- `marisco` se etiqueta «Pescado y marisco» (el backend agrupa ambos, decisión `diet-allergies-closed-values.md`).
- Componente nuevo `MultiOptionGroup` (`components/ui/multi-option-group.tsx`), mismo estilo que `OptionGroup`, `accessibilityRole="checkbox"` + `checked`.
- El wizard **siempre** envía ambos arrays (vacíos incluidos): así editar perfil puede quitar una alergia.
- Al precargar editar perfil se descartan valores guardados no reconocidos (no se pueden mostrar como chip; el backend los ignora al filtrar).
- Error: `ApiError` con status 422 → se muestra `e.message` (ya traducido por el backend); resto → mensaje genérico por i18n.
- Los textos hardcodeados de `edit-profile.tsx` pasan a i18n.

## Expected behavior
- Normal: el usuario marca/desmarca chips; al enviar llega `diet_prefs: ['vegan']`, `allergies: ['frutos_secos', 'gluten']`.
- Edge cases: ningún chip → arrays vacíos; perfil con valor desconocido → se omite en la precarga.
- Failure: 422 → mensaje del backend en la barra de error; el wizard no se cierra.

## Expected output
Payload `PUT/POST /profiles` con arrays; aviso en Plan si hay comidas sin receta compatible.

## Success criteria
- Elegir dieta y alergias de una lista cerrada y que se guarden.
- Editar perfil muestra seleccionadas las que ya tenía.
- Jest cubre el envío como array, la precarga, el 422 y el aviso de `unfilled_meals`.

## Architectural impact
- Affected services: mobile
- Referenced decisions: `injury-area-closed-selector.md`, `diet-allergies-closed-values.md`
- Requires a new decision?: no

## Verification without automated tests
### Manual flow
1. Onboarding nuevo → marcar «Vegana» y «Frutos secos» → crear plan.
2. Perfil → Editar → avanzar a dieta/alergias: aparecen marcadas.
### What to check
- DB: `profiles.diet_prefs = {vegan}`, `allergies = {frutos_secos}`.
- UI: aviso en Plan si alguna comida quedó sin receta.

## Risks
- Desincronización manual con `Profile::DIET_PREFS`/`ALLERGIES`: comentario en la constante apuntando al modelo.
