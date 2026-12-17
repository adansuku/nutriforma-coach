# NUTRI-067: Selector cerrado de dieta y alergias en la app

- **Área:** mobile · **Tipo de rama:** `feature`
- **Prioridad:** 🔴 alta (seguridad alimentaria)

## Problema

Desde NUTRI-022 el backend guarda `profiles.diet_prefs` y `profiles.allergies`
como **listas de valores cerrados** y el generador, el catálogo de
alternativas y las sustituciones las respetan. Pero la app sigue pidiendo
ambos campos como **texto libre** en el onboarding y en editar perfil, y
`ProfileInput` los envía como `string`. El backend solo acepta arrays de
valores cerrados e **ignora** un string suelto: lo que el usuario escribe hoy
no se guarda, así que cree haber declarado una alergia que el generador no
conoce.

## Objetivo

Sustituir el texto libre por un selector de chips (multiselección) con los
valores cerrados, mismo patrón que el selector de zonas de lesión
(`context/decisions/injury-area-closed-selector.md`).

## Alcance

### Dentro
- Onboarding (`features/onboarding/wizard.tsx`) y editar perfil
  (`(app)/edit-profile.tsx`): chips multiselección para dieta
  (`vegetarian`, `vegan`, `gluten_free`, `lactose_free`) y alergias
  (`huevo`, `lactosa`, `frutos_secos`, `marisco`, `gluten`), con etiquetas
  vía i18n.
- `ProfileInput.diet_prefs`/`allergies` pasan a `string[]`.
- Mostrar el `422` del backend si llegara un valor no reconocido.
- Opcional: avisar en la pantalla del plan cuando `POST
  /nutrition-plans/generate` devuelve `unfilled_meals` no vacío.

### Fuera
- Cambios de backend (ya hecho en NUTRI-022).
- Aversiones en texto libre (NUTRI-041).

## Criterios de aceptación
- El usuario elige dieta y alergias de una lista cerrada y se guardan.
- Al editar el perfil se ven seleccionadas las que ya tenía.
- Jest cubre el envío como array.

## Referencias
- `docs/03-api/contrato-api.md` → `PATCH /profiles`, `GET /recipes`.
- `docs/05-reglas/motor-reglas.md §2.5`.
