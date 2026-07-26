# NUTRI-022: Perfil — aversiones alimentarias en texto libre

- **Área:** backend+mobile · **Tipo de rama:** `feature`
- **Prioridad:** 🟡 baja

## Problema

`PERFIL` solo tiene `diet_prefs`/`allergies` como campos de texto simples,
pensados para categorías (vegetariano, sin gluten...). No captura aversiones
concretas del tipo "no le gusta el pescado guisado, solo crudo" o "no le
gustan la coliflor, el pepino, las habichuelas" — el nivel de detalle que el
socio experto sí recoge hoy a mano al hacer planes manualmente (ver ejemplo
real referenciado en `docs/05-reglas/motor-reglas.md §4.5`, recibido
2026-07-26).

Sin este dato, el generador nunca podrá evitar recetas con ingredientes que
el usuario rechaza explícitamente, aunque no sea alergia ni preferencia
dietética categórica.

## Objetivo

Capturar aversiones alimentarias en texto libre en el perfil, visibles para
quien revise el plan (admin/usuario), aunque el generador del MVP 1 aún no
las use automáticamente para filtrar.

## Alcance

### Dentro
- Backend: columna nueva en `profiles` (p. ej. `food_aversions`, texto libre)
  — migración aditiva, sin tocar `diet_prefs`/`allergies` existentes.
- Mobile: campo de texto libre en el wizard de onboarding y en editar perfil
  (`(app)/edit-profile.tsx`), tipo `ProfileInput` ampliado.
- Mostrar el dato en el admin (`Backoffice::Profiles`) para que quien revise
  manualmente un plan (hoy, hasta que MVP3 automatice esto) lo tenga a mano.

### Fuera
- Que el generador (`NutritionPlanBuilder`) filtre automáticamente recetas
  por este campo — requeriría NLP/matching de ingredientes, es trabajo de
  MVP3 con IA. Este ticket es solo captura y visibilidad del dato.

## Criterios de aceptación
- El usuario puede escribir sus aversiones en texto libre al crear/editar su
  perfil.
- El dato es visible en el admin junto al resto del perfil.
- No rompe perfiles existentes (migración aditiva, campo opcional).

## Referencias
- `docs/05-reglas/motor-reglas.md §4.5` — ejemplo real del nivel de detalle
  del socio experto.
- `docs/02-datos/esquema-bd.md` → PROFILE.
