# Plan + tasks: NUTRI-011

## Strategy
Primero el modelo (columnas + validaciones), luego los datos (seed) y por último
la UI que los consume (admin y `PhotoCard`). El seed se prueba dos veces seguidas
para garantizar idempotencia antes de tocar el admin.

## Files to touch
- `backend/db/migrate/*_add_image_metadata_to_catalog.rb` — migración aditiva.
- `backend/app/models/concerns/catalog_image.rb` — validaciones y `image_source`.
- `backend/app/models/recipe.rb`, `exercise.rb` — incluir el concern.
- `backend/config/locales/es.yml` — mensaje de URL inválida.
- `backend/lib/tasks/catalog.rake` — pool y asignación determinista.
- `backend/app/controllers/backoffice/recipes_controller.rb`, `exercises_controller.rb` — params.
- `backend/app/views/backoffice/recipes/_form.html.erb`, `exercises/_form.html.erb` — origen, crédito, preview.
- `backend/app/views/backoffice/recipes/_card.html.erb` — fallback sin emoji.
- `mobile/src/components/ui/photo-card.tsx`, `photo-card.test.tsx` — monograma.

## New files
- `backend/public/images/catalog-placeholder.svg`
- `backend/spec/models/catalog_image_spec.rb`
- `backend/spec/requests/backoffice/catalog_images_spec.rb`
- `backend/spec/lib/tasks/catalog_images_spec.rb`

## Safety net
- Reversibility: migración `change` reversible (`remove_column`); seed
  idempotente; sin cambios destructivos.
- What can break: los specs de seed existentes (usan `seed_catalog!`) si el
  nuevo campo obliga a algo; el admin si un registro antiguo no tiene origen.
- Rollback plan: `git revert` del PR; `bin/rails db:rollback` si hiciera falta.

## Characterization tests (or verification)
Antes de modificar:
- [x] `bin/dev exec web bash -c "RAILS_ENV=test bundle exec rspec"` en verde.

## Tasks (15–60 min)
- [x] 1. Migración `image_origin` + `image_credit` en recipes/exercises
- [x] 2. Concern `CatalogImage` + inclusión en los modelos + mensaje i18n
- [x] 3. Specs de validación del concern (URL, origen, límite)
- [x] 4. Asset `catalog-placeholder.svg`
- [x] 5. Pool y asignación determinista en `catalog.rake`
- [x] 6. Specs del seed: cobertura, idempotencia, respeto de `own`/`ai`
- [x] 7. Params y formularios del admin con origen, crédito y preview
- [x] 8. Fallback del listado del admin (sin emoji)
- [x] 9. Specs de request del admin (preview + URL inválida)
- [x] 10. `PhotoCard` con monograma + test
- [x] 11. Verificación final: rspec completo, rubocop, typecheck mobile
