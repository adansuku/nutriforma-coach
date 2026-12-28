# NUTRI-014: Pantalla «Hoy»

## Story
Como usuario, al abrir la app quiero ver de un vistazo qué entreno y qué comidas
me tocan hoy, y si tengo el check-in pendiente, para no tener que leer una lista.

## Goal
`(app)/plan.tsx` deja de ser un volcado de texto y pasa a ser el panel del día
del canvas **Hoy**: entreno, calorías, agenda, comidas con foto y check-in.

## Context
El rediseño (NUTRI-010) ya tiene tokens y primitivas (`PhotoCard`, `ProgressRing`,
`Card`, `Chip`, `Button`). Las fotos existen desde NUTRI-011, pero **el contrato
de los planes no las devuelve**: `RecipeSerializer.list` no incluye `image_url`
y el tipo mobile de `Recipe` no lo declara. La composición está en
`docs/08-diseno/canvas.md §3 Hoy` y los textos en `docs/04-stack/i18n.md`.

## Scope
### In scope
- `src/i18n/` (diccionario tipado `es`, `t()` con parámetros, test de claves).
- Pantalla Hoy: saludo + fecha larga, entreno (o descanso), anillo de calorías,
  «Tu día», carrusel de comidas, tarjeta de check-in, estado vacío.
- Cálculo del día real en mobile desde `starts_on` (lunes = 1).
- Fotos en el contrato: `image_url` en `RecipeSerializer::LIST_FIELDS` y en el
  tipo mobile de receta/ejercicio (aditivo).
- Tests: con plan, sin plan, descanso, check-in pendiente/hecho.

### Out of scope
- Marcar hecho / racha (024/025): no se inventan datos; el bloque de racha no
  se pinta.
- Detalle de entreno/comida (015) y la UI de sustitución, que se mueve allí.

## Closed decisions
- **Día real:** `starts_on` es la fecha de generación y las sesiones numeran
  `day` 1–7 desde ella (`TrainingPlanBuilder`), así que
  `dayIndex = ((today - starts_on) mod 7) + 1`; si `today < starts_on`, día 1.
  Sesión = la que tenga ese `day`; sin sesión = descanso.
- **Anillo:** no hay registro de comidas (llega con 024), así que muestra
  **planificado / objetivo** (`suma de kcal de las comidas de hoy / target_kcal`)
  con la etiqueta «Planificado». No se finge un «consumido».
- **Check-in:** se muestra si no hay ningún check-in o el último tiene ≥ 7 días
  (`Checkin.date`). La ventana «falta ≤ 1 día» no es calculable sin calendario
  de semanas; se pospone a 025.
- **Tu día:** la API no tiene horas de comida; se listan los slots en orden
  (desayuno, comida, cena, tentempié) + entreno, sin estado (024). Sin horas
  inventadas.
- **Entreno:** el modelo no tiene nombre de sesión; el título es «Entreno de
  hoy» y el chip, el tipo traducido. Foto = la del primer ejercicio (la API ya
  devuelve `exercise.image_url`).
- **Sustitución:** sale de Hoy (el canvas la pone en el detalle, 015). Entre
  este PR y 015 la app no ofrece cambiar ejercicios/comidas; se asume como
  regresión temporal de la secuencia.
- **CTA entreno:** navega a `(app)/training/[id]`, que se crea como resumen
  mínimo; 015 lo completa. Resto de tarjetas, informativas hasta 015.

- **Tamaños y «Ver todas»:** las tarjetas del carrusel son 200×180 (el canvas
  pide 160×180, que corta el nombre) y el tile «Ver todas» se omite hasta 015
  para no dejar un elemento que parece pulsable y no lo es.

## Expected behavior
- Normal: con plan, se ve la sesión del día real, sus comidas y el anillo.
- Edge: sin sesión para hoy → tarjeta «Hoy toca descanso», sin botón.
- Edge: sin `image_url` → monograma de `PhotoCard`, nunca imagen rota.
- Failure: sin plan → estado vacío con «Generar mi plan»; si falla, mensaje.
- Failure: `latest*` caído → se pinta lo que haya (entreno o comidas), no crash.

## Success criteria
- La sesión mostrada es la del día real, no `sessions[0]` (test con `starts_on`
  anterior y dos sesiones).
- Todos los textos visibles salen de `t()`; sin «Prot»/«Hidr».
- Botones ≥ 56 px (primitiva `Button`).
- Tests: con plan, sin plan, descanso.
- `npm test`, `typecheck` y `lint` en verde; backend en verde tras el cambio de
  serializer.

## Architectural impact
- Affected services: mobile (pantalla + i18n), backend (campo aditivo en el
  serializer de recetas)
- Referenced decisions: `light-only-theme-mvp1`, `catalog-images-stock-urls`
- Requires a new decision?: no (i18n y canvas ya están escritos)

## Verification without automated tests
1. Sembrar catálogo y generar plan; abrir Hoy: coincide con el día real.
2. Foto de receta sin `image_url`: monograma.
3. Plan sin sesión hoy: descanso.
4. Último check-in de hace 7 días: aparece la tarjeta.

## Risks
- El contrato gana un campo (`image_url` en recetas); es aditivo, pero hay que
  actualizar `docs/03-api` si documenta la lista de campos.
- El día real se calcula dos veces (mobile ahora, backend en 023): 023 debe
  convertir este helper en la única fuente.
- Quitar la sustitución de Hoy deja la función inaccesible hasta 015.
