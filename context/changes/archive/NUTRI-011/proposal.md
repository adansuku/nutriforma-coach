# NUTRI-011: Imágenes del catálogo (recetas y ejercicios)

## Story
Como usuario, quiero ver una foto en cada comida y cada ejercicio del catálogo,
para reconocer de un vistazo qué me toca y que la app no parezca una lista.

## Goal
El seed publica recetas y ejercicios **con imagen** y con su origen registrado;
la app y el admin nunca se rompen si falta la foto.

## Context
`image_url` existe en ambas tablas y el admin permite pegarla, pero el seed no
la rellena y no hay criterio de origen ni de formato. El rediseño (014/015/020)
usa fotos en todas las tarjetas, así que hoy saldrían vacías. La decisión de
origen está cerrada en `docs/08-diseno/imagenes.md`: Unsplash provisional, pool
verificado, 16:9, y fallback de marca.

## Scope
### In scope
- Migración aditiva: `image_origin` + `image_credit` en `recipes` y `exercises`.
- Concern `CatalogImage`: origen válido, origen obligatorio si hay URL, URL
  `https` ≤ 500 caracteres, `image_source` (origen o `placeholder`).
- Admin: origen, crédito y vista previa en ambos formularios; fallback SVG
  también en la tarjeta del listado.
- Seed: pool de Unsplash documentado, mapa determinista receta→foto
  (tags) y ejercicio→foto (tipo + material), idempotente, sin pisar `own`/`ai`.
- Fallback de marca: `backend/public/images/catalog-placeholder.svg` y
  monograma en `PhotoCard` de la app.
- Tests: modelo, seed idempotente, admin (preview + validación).

### Out of scope
- Active Storage y subida de archivos.
- Generación de imágenes con IA (MVP 3); solo se deja el origen `ai` listo.

## Closed decisions
- **Origen:** Unsplash (`stock`), licencia libre, crédito `Unsplash` por fila.
  Ver `docs/08-diseno/imagenes.md`.
- **Formato:** 16:9, 1600×900, `?w=1600&h=900&fit=crop`.
- **Reutilización:** el pool tiene 10 fotos; se reutilizan por categoría hasta
  la plantilla de marca. La unicidad por ítem no bloquea el MVP.
- **Sin foto:** `image_url` y `image_origin` quedan nulos (no se guarda
  `placeholder`); la UI decide el fallback con `image_source`.
- **Datos existentes:** no hay filas con `image_url` sin origen; si apareciera
  alguna, el admin obliga a elegir origen al guardar.

## Expected behavior
- Normal: tras `db:seed`, toda receta/ejercicio publicado tiene URL https,
  origen `stock` y crédito `Unsplash`.
- Edge: dos ejecuciones del seed dejan exactamente las mismas URLs.
- Edge: una fila con origen `own` o `ai` conserva su imagen al re-sembrar.
- Failure: URL `http://` o vacía con origen → error de validación en el admin;
  sin URL → se pinta el placeholder, nunca una imagen rota.

## Expected output
Migración, concern, cambios en seed/admin, asset SVG, `PhotoCard` con monograma
y specs.

## Success criteria
- 0 recetas publicadas y 0 ejercicios publicados sin `image_url`/`image_origin`.
- El seed es idempotente y respeta `own`/`ai` (specs).
- El admin muestra vista previa y rechaza URLs no https.
- `PhotoCard` sin imagen muestra el monograma y no la foto rota.

## Architectural impact
- Affected services: backend (catálogo + admin), mobile (fallback de `PhotoCard`)
- Referenced decisions: `docs/08-diseno/imagenes.md`, `catalog-status-draft-published`
- Requires a new decision?: no

## Verification without automated tests
### Manual flow
1. `bin/dev exec web bash -c "bin/rails db:seed"`
2. Abrir `/admin/recipes`: todas las tarjetas con foto; borrar la URL de una y
   ver el placeholder.
3. Pegar `http://ejemplo.com/x.jpg` y guardar: error de validación.
4. App sin conexión de imagen: la tarjeta muestra la «N», no un hueco roto.

### What to check
- DB: `Recipe.published.where(image_url: nil).count == 0`.
- API: `/v1/recipes` devuelve `image_url` https en todos los ítems.
- UI: admin con preview; app con fallback.

## Risks
- Fotos de stock genéricas poco fieles al plato: se sustituyen por ítem sin
  migración (mismo campo `image_url`).
- Unsplash cambia una foto: el pool está verificado y el fallback cubre el 404.
