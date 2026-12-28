# Review: NUTRI-049

## Pre-review checks
`bash novaspec/guardrails/review-checks.sh NUTRI-049 master` → exit 0:
- ✓ Diff is non-empty.
- ℹ︎ Declared-files check skipped by the script itself: its `awk` uses the
  3-argument `match()` (gawk only) and fails under macOS BSD awk. Verified by
  hand instead: every path/glob under `## Files to touch` in `tasks.md` is in
  the working-tree diff (migrations, `sports.yml`, `sport.rb`,
  `sport_catalog.rb`, `exercise.rb`/`profile.rb`, both serializers,
  `v1/sports_controller.rb`, `routes.rb`, `generate_training_plan.rb`,
  `build_athlete.rb`, `training_plans_controller.rb`, the job, backoffice
  controller + `index`/`_form` views, `catalog.rake`, `es`/`en` locales,
  `spec/**`, the three docs, `docs/manual/`, `context/`).
- ℹ︎ No npm lint/test script at repo root — skipped. Backend gates run
  manually in the dev container:
  - `RAILS_ENV=test bundle exec rspec` → **496 examples, 0 failures** (line coverage 93.51 %).
  - `bundle exec rubocop` → 281 files, no offenses.
  - `bundle exec brakeman -q` → 0 security warnings.

## Spec compliance
- [✓] Tabla `sports` (`key` único, `icon`, `session_types`/`metrics` string[] de vocabulario cerrado, `engine_supported`, `position`, `active`): `backend/db/migrate/20261216120000_create_sports.rb`, `backend/app/models/sport.rb`.
- [✓] Nombres/etiquetas por i18n (`sports.names|session_types|metrics`, es + en) con spec de completitud (`spec/config/sports_i18n_spec.rb`).
- [✓] `config/sports.yml` → `SportCatalog.sync!` idempotente (upsert por `key`, no borra), `catalog:sports` dentro de `catalog:seed` y como prerequisito de `catalog:exercises`, `before(:suite)` en `spec/support/sport_catalog.rb`.
- [✓] La migración inserta las 10 claves + `engine_supported` con `ON CONFLICT DO NOTHING`; spec dedicado comprueba que coincide con el yml y que no pisa filas existentes (`spec/migrations/create_sports_spec.rb`).
- [✓] `Exercise#sport` / `Profile#sport` validan contra `Sport.active` vía concern `SportReference` (solo si cambia el valor); constantes `SPORTS` eliminadas; `trail`/`road`/`strength` siguen válidos.
- [✓] `exercises.metrics` (string[], default `[]`) validado ⊆ métricas del deporte; tipo `technique` añadido.
- [✓] `GET /v1/sports` (JWT) ordenado por `position`, forma `{ key, name, icon, engine_supported, session_types: [{key,name}], metrics: [{key,name}] }`; `GET /v1/exercises` devuelve `metrics`; filtro por deporte inexistente → `[]`.
- [✓] Motor: candidatos limitados a sin deporte / `general` / `engine_supported`; `UnsupportedSport` → 422 i18n en `POST /v1/training-plans/generate`; `RegenerateWeeklyPlansJob` regenera nutrición y omite entreno sin error. Specs de regresión (`generate_training_plan_sport_spec.rb`, `generate_training_plan_seed_spec.rb`, job spec, `plans_spec.rb`).
- [✓] Backoffice: select y chips desde `sports`, checkboxes de métricas (blank del hidden field eliminado), tipo `technique`; request specs en `spec/requests/backoffice/exercises_spec.rb`.
- [✓] Seed: 3 ejercicios publicados por deporte nuevo, métricas válidas, foto de fallback (`CatalogImagePool`, `technique` → foto de fuerza/movilidad).
- [✓] Decisiones cerradas respetadas: `road` = running sin migrar datos; MET fallback `strength` marcado PROVISIONAL (`build_athlete.rb:35-37`, `motor-reglas.md` §1.2 y checklist §5); perfil con deporte no soportado se guarda.
- [✓] Comportamiento esperado: normal (boxeo/pádel con métricas y filtro), edge (sport desconocido → 422, métrica fuera del deporte → inválido, filtro inexistente → `[]`), failure (perfil `boxing` → 422 `{ error }`), todos cubiertos por specs.
- [✓] Contrato API, esquema BD, motor de reglas, `context/services/backend.md`, decisión nueva `sports-catalog-table-i18n-names.md` y manual de staff (capítulo + capturas regeneradas, `screens.json`) actualizados.

## Conventions
- Código, comentarios y commits-ready en inglés; textos visibles por i18n; docs en español. Sin prints ni restos.
- Controlador fino, servicio `SportCatalog`, serializer, concern: coherente con el resto del backend.
- Dead code menor: `Sport.metrics_for` (`backend/app/models/sport.rb:37-39`) no se usa en ningún sitio (ni app ni specs); `Exercise#allowed_metrics` (`backend/app/models/exercise.rb:129-133`) reimplementa una lógica parecida con otro fallback.
- Cambios fuera de la lista de "Files to touch" pero justificados por el alcance: `app/models/concerns/sport_reference.rb`, `app/services/generate_training_plan/unsupported_sport.rb`, `views/backoffice/users/show.html.erb` (nombre i18n del deporte), `application.css` (`.chip-check`), `docs/08-diseno/imagenes.md`, `docs/11-plataforma-entrenador/vision.md`.

## Decisions
- No conflicts.
  - `sports-catalog-table-i18n-names` (nueva) describe exactamente lo implementado.
  - `e2e-specs-against-real-seed`: respetada — el spec del seed siembra el catálogo real y verifica que los ejercicios de deportes nuevos no entran en un plan del motor.
  - `catalog-images-stock-urls`: los ejercicios nuevos usan el pool de fotos existente.
  - `pundit-scope-first-then-authorize`: `GET /v1/sports` es catálogo público autenticado, igual que `/v1/exercises` (sin Pundit); no aplica.

## Risks
- Validación contra tabla vacía tras deploy: mitigado (insert en la migración + spec).
- Fugas de ejercicios de otros deportes en planes del motor: mitigado y con spec de regresión contra el seed real.
- `before(:suite)` persiste el catálogo en la BD de test fuera de transacción: intencionado y documentado; las modificaciones dentro de ejemplos (`active: false`, `delete_all`) se revierten por `use_transactional_fixtures`.
- `down` de `CreateSports` hace `drop_table :sports`: tabla nueva, sin pérdida de datos previos; `profiles.sport`/`exercises.sport` siguen siendo strings sin FK.
- Validar `sport` añade una consulta por guardado (solo si cambia); `when *Sport.keys` en el backoffice hace una consulta por petición: coste aceptado y bajo.
- Mobile: tipos `sport: string` y etiquetas de progreso con fail-open; un perfil `boxing` creado fuera de la app no rompe el cliente (cambios de mobile fuera de alcance).
- Safety net de `tasks.md` implementado (migraciones aditivas y reversibles; sync en `before(:suite)`).

## Blockers
- None.

## Suggestions
- Eliminar `Sport.metrics_for` (`backend/app/models/sport.rb:37`) o usarlo en `Exercise#allowed_metrics` para no tener dos caminos.
- Framework: `novaspec/guardrails/review-checks.sh` usa `match($0, re, m)` (solo gawk); en macOS el check de "Files to touch" se salta en silencio y reporta "no 'Files to touch' section". Conviene hacerlo portable (fuera del alcance de este ticket).

## Verdict
✓ Ready for /nova-wrap

> Aplicado en el wrap: `Sport.metrics_for` eliminado (sin usos); suite 496/0, RuboCop limpio.
