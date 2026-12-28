# NUTRI-020: Rediseño visual del backoffice (sistema claro + buscador)

## Story
Como equipo interno (admin/operador), quiero un panel con el mismo sistema
visual claro que la app y un buscador global, para no tener que aprender dos
lenguajes visuales ni navegar manualmente para encontrar un registro.

## Goal
El panel `Backoffice::` (ERB + Tailwind) usa los tokens exactos de
`docs/08-diseno/diseno-y-ux.md §Sistema visual claro` (Barlow/Barlow
Condensed, nombres y valores de color del doc), sus textos visibles pasan por
i18n, y existe un buscador global que encuentra recetas, ejercicios,
alimentos y usuarios por nombre.

## Context
El ticket original describía un rail oscuro solo-iconos y emoji en los
textos; el código actual (desde NUTRI-006) ya tiene un rail claro con
icono+texto y sin emoji — ese problema ya no existe. Lo que sí queda
desalineado con el doc de diseño:
- `app/assets/tailwind/application.css` usa Space Grotesk y nombres/valores
  de color propios (`--color-rail`, `--color-green-deep`...), no los tokens
  canónicos (`background #ffffff`, `surface #f4f6f5`, `ink #121a16`, Barlow).
- Los textos de las vistas están en español hardcodeado, no vía `I18n.t`.
- No existe ningún buscador: cada catálogo se navega por su propio índice.

## Scope
### In scope
- Tokens Tailwind (`@theme`) renombrados a los del doc + fuentes Barlow /
  Barlow Condensed (ya usadas en mobile, mismo paquete de fuentes vía
  `rails-assets`/self-hosted como ya se hace con Space Grotesk).
- Migración mecánica de las vistas existentes (`layouts/backoffice*`,
  `backoffice/{dashboard,recipes,foods,exercises,users,ai_review}/**`) a los
  nombres de token nuevos. Sin redseñar la composición: el rail ya es
  claro/icono+texto y se mantiene.
- Buscador global: campo en la cabecera del layout, `GET /admin/search`,
  query object (`BackofficeSearchQuery`, mismo estilo top-level que
  `RecipesQuery`/`ExercisesQuery`) dentro de `Backoffice::SearchController <
  Backoffice::BaseController` (mismo `require_admin!` que el resto del
  panel — los controllers de catálogo actuales no usan `authorize` por
  recurso, solo el role gate de `subscription`; el buscador no introduce
  autorización nueva), resultados agrupados por tipo (recetas, ejercicios,
  alimentos, usuarios por nombre/email).
- i18n: mover los strings hardcodeados de las vistas tocadas a
  `config/locales/es.yml` bajo `backoffice:` (estructura ya usada por
  `rules:`/`goals:`).
- Request specs de las vistas tocadas siguen verdes; foco visible en
  navegación por teclado (rail, buscador, filtros).

### Out of scope
- Manual interno (NUTRI-040).
- Rediseñar la composición del rail o del dashboard (ya son claros e
  icono+texto; solo se retocan los tokens que consumen).
- Imagen para `Food` (el modelo no tiene `image_url`; no se añade en este
  ticket).
- Limpieza de emoji: no se encontró ninguno en el código actual
  (verificado con grep); se deja como criterio de no-regresión.

## Closed decisions
- **Alcance real vs. ticket original**: el rail oscuro-solo-iconos y los
  emoji que describe el ticket ya no existen en el código; el trabajo real
  es tokens + i18n + buscador (ver Context). Se corrige la descripción del
  ticket en esta spec en vez de rehacer trabajo ya hecho.
- **Imágenes de catálogo**: `recipes`/`exercises` ya muestran `image_url` o
  el placeholder SVG (`_card.html.erb`, `exercises/index.html.erb`); no hay
  trabajo nuevo, solo verificar que sobrevive el rename de tokens.
- **Fuente**: Barlow/Barlow Condensed self-hosted igual que Space Grotesk
  hoy (`@font-face` en `application.css`), sin dependencia nueva.
- **Buscador — alcance de datos**: solo `status: "published"` para
  recetas/ejercicios (lo no publicado no es relevante para soporte/catálogo
  público); usuarios por `name`/`email` sin filtro de estado.
- **Buscador — implementación**: un query object simple
  (`BackofficeSearchQuery`) con `ILIKE` por campo relevante de cada modelo;
  sin dependencia de búsqueda full-text (pg_search, Elasticsearch) — el
  volumen de catálogo es pequeño (NUTRI-007: ~55 alimentos, ~46 ejercicios,
  ~28 recetas).
- **Buscador — autorización**: ningún `authorize` nuevo; mismo gate que el
  resto del panel (`require_admin!` en `Backoffice::BaseController`). Los
  controllers de catálogo existentes no usan Pundit por recurso.

## Expected behavior
- Normal: cualquier vista del backoffice usa los tokens del doc (sin hex
  sueltos nuevos); el buscador devuelve resultados agrupados en <1s con
  datos de seed.
- Edge: buscar con query vacía no ejecuta ninguna consulta ni muestra
  resultados; buscar un término sin coincidencias muestra un estado vacío
  por grupo (no una página rota).
- Failure: si un admin sin rol suficiente accede a una ruta restringida
  (p. ej. `users#subscription`), sigue la autorización ya existente
  (403/redirect), el buscador no expone nada fuera del scope autorizado.

## Expected output
Cambios en `backend/app/assets/tailwind/application.css`,
`backend/app/assets/fonts/` (Barlow/Barlow Condensed woff2),
`backend/app/views/layouts/backoffice*`, `backend/app/views/backoffice/**`,
`backend/app/controllers/backoffice/search_controller.rb` (nuevo),
`backend/app/queries/backoffice_search_query.rb` (nuevo),
`backend/app/views/backoffice/search/index.html.erb` (nuevo),
`backend/config/locales/es.yml`, `backend/config/routes.rb`.

## Success criteria
- Ningún hex ni string suelto fuera de `@theme`/i18n en las vistas tocadas.
- El buscador encuentra una receta, un ejercicio y un usuario por nombre
  (criterio de aceptación del ticket).
- Contraste ≥ 4.5:1 en todo el texto tocado; cero emoji (ya cumplido, se
  valida como regresión).
- `bundle exec rspec spec/requests/backoffice`, RuboCop y Brakeman en verde.

## Architectural impact
- Affected services: backend
- Referenced decisions: `backoffice-erb-propio.md`, `catalog-images-stock-urls.md`
- Requires a new decision?: no

## Verification without automated tests
### Manual flow
1. `bin/dev` levantado, entrar en `http://localhost:5002/admin` con
   `admin@nutriforma.dev` / `adminpass123`.
2. Navegar Inicio → Recetas → Ejercicios → Alimentos → Usuarios → Revisar IA;
   comprobar tipografía Barlow, colores del doc, imágenes de catálogo donde
   aplica.
3. Usar el buscador de la cabecera: una receta, un ejercicio, un usuario por
   nombre; confirmar agrupación por tipo y estado vacío si no hay coincidencias.

### What to check
- Logs: sin warnings de fuente no encontrada ni N+1 evidentes en el buscador.
- API/UI: foco visible al tabular por rail/buscador/filtros; contraste
  legible en texto secundario.

## Risks
- Rename de tokens toca todas las vistas: se hace por mecánica (buscar y
  reemplazar nombres de variable CSS) y se valida con los request specs
  existentes (`screens_spec.rb`, `dashboard_spec.rb`, etc.) como red.
- Buscador con `ILIKE` sin índice puede ser lento a futuro: aceptable al
  volumen actual del catálogo (documentado en los closed decisions); no se
  añade índice trigram en este ticket salvo que el volumen lo justifique.
