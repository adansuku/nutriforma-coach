# NUTRI-019: Sustituir comida/ejercicio desde la app

## Story
Como usuario de la app, quiero sustituir un ejercicio o una comida de mi plan
de hoy eligiendo una alternativa y el motivo, para adaptar el plan a mi
realidad sin perder la sesión ni la comida completa.

## Goal
Desde la pantalla Plan (día 1, lo único que hoy se muestra), el usuario puede
sustituir cualquier ejercicio o comida visible: elige una alternativa del
catálogo y un motivo, confirma, y el plan se actualiza al instante.

## Context
El backend ya soporta sustituciones (`POST /session-exercises/:id/substitute`,
`POST /meals/:id/substitute`, `ApplySubstitution` service) — sobrescriben la
fila y registran un evento `Substitution` (señal de preferencia para la IA
del MVP 3). `plan.tsx` solo muestra el plan, sin ninguna acción sobre él.

Dos discrepancias encontradas al planificar, ambas resueltas leyendo el
código backend real (no solo el ticket/contrato):

1. **`reason`**: el ticket usa español (un enum implícito),
   `docs/03-api/contrato-api.md` documenta dos enums *distintos* por tipo, y
   el modelo real `Substitution::REASONS` (fuente de verdad) es un único
   enum en inglés compartido: `disliked, no_equipment, injury,
   missing_ingredients, no_time, other`.
2. **`exercise_id`/`recipe_id`**: el ticket y el contrato dicen "si falta,
   el sistema propone uno" — **falso**. `SessionExercisesController#substitute`
   y `MealsController#substitute` usan `params.require(:exercise_id)` /
   `params.require(:recipe_id)`: es obligatorio, sin fallback en el
   controller ni en `ApplySubstitution`. La app debe obtener y enviar un id
   concreto — se resuelve mostrando alternativas del catálogo ya existente
   (`GET /exercises`, `GET /recipes`, ambos de solo lectura).

## Scope
### In scope
- `mobile/src/api/substitutions.ts`: `substituteExercise(id, { exercise_id,
  reason? })`, `substituteMeal(id, { recipe_id, reason? })` — ambos ids
  obligatorios.
- `mobile/src/api/exercises.ts` (nuevo): `listExercises({ muscle_group })`.
- `mobile/src/api/recipes.ts` (nuevo): `listRecipes()`.
- En `plan.tsx`: acción "Sustituir" en cada ejercicio y cada comida del
  día 1 (lo único ya renderizado). Abre un selector con: (a) lista de
  alternativas del catálogo — ejercicios filtrados por el mismo
  `muscle_group` del ejercicio actual, recetas sin filtrar (catálogo
  completo, el endpoint no soporta filtrar por tipo de comida/alergia); (b)
  selector de motivo, opciones filtradas por tipo:
  - Ejercicio: `disliked`, `no_equipment`, `injury`, `no_time`, `other`.
  - Comida: `disliked`, `missing_ingredients`, `no_time`, `other`.
  - Labels en español (constante nueva, patrón `INJURY_AREAS`).
- Tras sustituir con éxito: refetch completo de `latestTrainingPlan()` /
  `latestNutritionPlan()` (no mutación local), igual que el resto de la app.
- Tests de las 3 capas API nuevas y de la interacción de sustitución en la
  pantalla.

### Out of scope
- Navegación por días de la semana en `plan.tsx` — hoy solo muestra el día 1;
  ampliar eso es un cambio de UI mayor no pedido por este ticket, candidato a
  ticket aparte.
- Corregir `docs/03-api/contrato-api.md` (documenta "el sistema propone" y
  dos enums por tipo, ninguno cierto) — se usa el código backend real como
  fuente de verdad para el código de este ticket; la corrección de la
  documentación queda fuera de alcance (es mobile-only).
- Cualquier cambio en backend (el ticket es mobile-only; el catálogo
  existente ya cubre lo necesario sin tocar `ApplySubstitution` ni los
  controllers).
- Sugerencias de alternativas con IA — MVP 3.

## Closed decisions
- `reason` sigue el enum real de `Substitution::REASONS` (backend), no el
  español del ticket original ni los dos enums por tipo del contrato de API
  documentado.
- `exercise_id`/`recipe_id` son obligatorios y se obtienen mostrando
  alternativas del catálogo — no hay auto-propuesta del backend, contra lo
  que decía el ticket/contrato.
- Alternativas de ejercicio: `GET /exercises?muscle_group=<actual>` — mismo
  grupo muscular que el ejercicio a sustituir, sin depender del perfil
  completo del usuario.
- Alternativas de comida: `GET /recipes` sin filtro — el endpoint no
  distingue tipo de comida ni alergias, cualquier heurística de filtro
  (p. ej. `kcal_max`) sería poco fiable; se lista el catálogo completo.
- Alcance limitado a lo que `plan.tsx` ya muestra (día 1) — no se amplía la
  pantalla para navegar la semana completa.
- Selector de motivo filtrado por tipo (ejercicio vs comida), no las 6
  opciones siempre.
- Refetch completo del plan tras sustituir, no mutación local — mismo patrón
  que `progress.tsx`/`injuries.tsx`.

## Expected behavior
- Normal: el usuario pulsa "Sustituir" en un ejercicio o comida del día 1;
  se carga la lista de alternativas del catálogo (mismo `muscle_group` para
  ejercicio, catálogo completo para comida); elige una alternativa y
  opcionalmente un motivo; confirma; el backend aplica la sustitución; la
  app refetch el plan completo y el cambio se ve reflejado.
- Edge cases: sustituir sin elegir motivo → se envía `reason: undefined`, el
  backend lo acepta (`allow_nil: true`); catálogo de alternativas vacío
  (ej. no hay otro ejercicio publicado del mismo `muscle_group`) → mensaje
  de que no hay alternativas disponibles, sin bloquear el resto de la
  pantalla; sustituir dos veces seguidas la misma fila → permitido; sustituir
  mientras otra sustitución está en curso → deshabilitar solo la fila en
  curso (cada ejercicio/comida es independiente, a diferencia del guard de
  toda la pantalla usado en NUTRI-006 para un único formulario compartido).
- Failure: fallo de red al cargar alternativas o al sustituir → mensaje de
  error genérico en español; el plan no se modifica visualmente si falla la
  sustitución (no hay mutación local que revertir).

## Expected output
Cada ejercicio y comida del día 1 en `plan.tsx` tiene una acción "Sustituir"
funcional con selector de alternativa + motivo, 3 capas API nuevas/ampliadas
y tests cubriendo todas.

## Success criteria
- El usuario sustituye un ejercicio y una comida desde el plan, eligiendo
  alternativa y motivo (verificable end-to-end: `GET /v1/substitutions`
  lista el evento nuevo).
- El plan mostrado en `plan.tsx` refleja la sustitución tras refetch.
- `npm test`, `npm run typecheck`, `npm run lint` en verde.

## Architectural impact
- Affected services: mobile (`context/services/mobile.md`)
- Referenced decisions: ninguna decisión viva aplica directamente
- Requires a new decision?: sí — dos decisiones reales con alternativa
  descartada: (1) el enum de `reason` (backend como fuente de verdad sobre
  ticket/contrato desactualizados), (2) selección de alternativas vía
  catálogo filtrado en vez de auto-propuesta del backend (que no existe).
  Documentar ambas en `/nova-wrap`.

## Verification without automated tests
### Manual flow
1. Abrir la app con un plan ya generado, ir a Plan.
2. Pulsar "Sustituir" en un ejercicio del día 1; verificar que la lista de
   alternativas solo muestra ejercicios del mismo `muscle_group`.
3. Elegir una alternativa, motivo "No tengo material", confirmar.
4. Verificar que el ejercicio mostrado cambia tras el refetch.
5. Repetir con una comida del día 1 (lista sin filtrar), motivo "Sin
   ingredientes".
6. Verificar `GET /v1/substitutions` — debe listar ambos eventos con
   `source: "user"` y el `reason` correcto.

### What to check
- Logs: `bin/dev logs -f web` sin errores 500 al listar catálogo o sustituir.
- DB: `Substitution.where(user: user).order(:created_at)` refleja los dos
  eventos con el `reason` esperado.
- API/UI: la fila sustituida en `plan.tsx` muestra el nuevo ejercicio/receta
  tras el refetch, sin duplicados ni filas fantasma.

## Risks
- El enum de `reason` puede volver a desincronizarse si el backend cambia
  `Substitution::REASONS` sin avisar a mobile — mismo acoplamiento conocido
  ya aceptado en `injury-area-closed-selector.md` para `INJURY_AREAS`.
- Catálogo de ejercicios por `muscle_group` puede devolver muy pocas o
  ninguna alternativa si el seed es escaso para ese grupo — aceptado, cubierto
  por el edge case de "sin alternativas disponibles".
- Sin filtro real de alergias/preferencias en recetas: el usuario podría ver
  una alternativa con un alérgeno que su perfil excluye — limitación conocida
  del endpoint `GET /recipes` actual, fuera de alcance de este ticket
  (mobile-only); el backend original recomendaba respetar "alergias y
  preferencias" en la sustitución, pero eso solo aplica al flujo de
  auto-propuesta que no existe hoy.
