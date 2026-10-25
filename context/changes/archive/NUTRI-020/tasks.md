# Plan + tasks: NUTRI-020

## Strategy
Primero los tokens (base que consumen todas las vistas) y las fuentes,
después la migración mecánica de las vistas existentes (de abajo arriba:
layout → dashboard → catálogos → usuarios), luego i18n de lo migrado, y al
final el buscador global como pieza nueva e independiente.

## Files to touch
- `backend/app/assets/tailwind/application.css` — tokens `@theme` renombrados
  a los del doc + `@font-face` Barlow/Barlow Condensed.
- `backend/app/assets/fonts/` — woff2 de Barlow/Barlow Condensed (nuevos).
- `backend/app/views/layouts/backoffice.html.erb`,
  `layouts/backoffice/_rail.html.erb` — tokens nuevos + campo de búsqueda en
  cabecera.
- `backend/app/views/backoffice/{dashboard,recipes,foods,exercises,users,ai_review}/**`,
  `backoffice/shared/_*.html.erb` — rename de variables CSS + i18n.
- `backend/config/locales/es.yml` — claves `backoffice:` nuevas.
- `backend/config/routes.rb` — ruta `get "search", to: "search#index"` dentro
  del namespace `backoffice`.

## New files
- `backend/app/controllers/backoffice/search_controller.rb`
- `backend/app/queries/backoffice_search_query.rb`
- `backend/app/views/backoffice/search/index.html.erb`
- `backend/spec/queries/backoffice_search_query_spec.rb`
- `backend/spec/requests/backoffice/search_spec.rb`

## Safety net
- Reversibility: rama única `refactor/NUTRI-020-*`; revert = `git revert` del PR.
- What can break: cualquier vista del backoffice que use una variable CSS
  antigua (`--color-rail`, `--color-green-deep`...) y quede huérfana tras el
  rename; páginas de catálogo que dejen de mostrar imagen.
- Rollback plan: los request specs existentes (`screens_spec.rb`,
  `recipes_spec.rb`, `dashboard_spec.rb`, `users_spec.rb`,
  `catalog_images_spec.rb`) corren tras cada tarea de migración; si algo se
  rompe, se arregla antes de seguir.

## Characterization tests (or verification)
Antes de modificar código existente:
- [x] Baseline: `bundle exec rspec spec/requests/backoffice` en verde (23
      ejemplos, 0 fallos). Nota: el contenedor `web` tenía un cache de
      bootsnap obsoleto que rompía la carga de `shoulda-matchers`
      ("uninitialized constant Shoulda"); se evita con `DISABLE_BOOTSNAP=1`
      (no es un bug de este ticket, es infraestructura compartida del
      contenedor — no se repara aquí, solo se documenta el workaround).
- [x] Inventario `grep -rohE "var\(--color-[a-z0-9-]+" app/views/backoffice app/views/layouts/backoffice*`:
      78 usos, 11 nombres únicos — `canvas, draft, draft-soft, green,
      green-deep, green-soft, hair, ink, ink-mute, ink-soft, inset`. Ninguno
      debe quedar tras la tarea 3.

## Tasks (15–60 min)
- [x] 1. Descargar Barlow 400/500/600/700 y Barlow Condensed 700 en woff2 y
      colocarlos en `app/assets/fonts/` — `app/assets/fonts/` (convertidos
      desde los `.ttf` de `@expo-google-fonts` ya usados en `mobile/` con
      `fontTools.ttLib.woff2`, mismo binario fuente que la app)
- [x] 2. Renombrar tokens en `@theme` a los del doc (`background`, `surface`,
      `border`, `track`, `ink`, `ink-muted`, `green`, `green-text`,
      `green-soft`/`green-soft-strong`, `on-green`, `draft-bg`/`draft-chip`/
      `draft-text`) + `@font-face` Barlow/Barlow Condensed, quitar Space
      Grotesk — `application.css`. Mapeo del nombre antiguo: `canvas`→
      `background`, `inset`→`surface`, `hair`→`border`, `rail*` eliminado (el
      rail ya es claro), `green-deep`→`green-text`, `ink-soft`/`ink-mute`→
      `ink-muted` (unificados, el doc solo define un texto secundario),
      `draft`→`draft-text`, `draft-soft`→`draft-bg`. Quitado `box-shadow`/
      `transform` del botón primario (el doc no lleva sombras salvo la barra
      flotante, no existe en el backoffice).
- [x] 3. Migrar mecánicamente todas las vistas y layouts a los nombres de
      variable nuevos (21 ficheros); quitar las 19 ocurrencias de
      `box-shadow` (el doc no lleva sombras salvo barra flotante, que no
      existe aquí) sustituidas por `border: 1px solid var(--color-border)`;
      quitar `hover:-translate-y-1` (ligado a la sombra) por
      `hover:border-[var(--color-green)]`; quitar los 2 `linear-gradient`
      decorativos de los placeholders de foto (el doc solo permite velo
      oscuro bajo texto sobre foto, no degradados) por `var(--color-surface)`
      plano. Verificado: `bundle exec rspec spec/requests/backoffice` sigue
      en 23/23 verde — `views/layouts/backoffice*`, `views/backoffice/**`
- [x] 4. Mover los strings hardcodeados de las vistas tocadas a
      `config/locales/es.yml` bajo `backoffice:` y sustituir por `t()` —
      `es.yml`, `views/backoffice/**`. Incluye también los `notice:`/`alert:`
      hardcodeados en los 4 controllers (`recipes`, `foods`, `exercises`,
      `users`) — son texto visible para el usuario (mensajes flash), fuera
      del alcance literal de "vistas" pero dentro de la regla general de
      i18n del proyecto. Verificado: `grep -rnP "[áéíóúñÁÉÍÓÚÑ]"` sobre las
      vistas sin resultados fuera de `t(...)`; `YAML.load_file` válido;
      claves resuelven (`I18n.t`); `bundle exec rspec spec/requests/backoffice`
      27/27 verde (subió de 23 a 27 por los specs del buscador de la tarea 6,
      hecha en paralelo).
- [x] 5. Query object `BackofficeSearchQuery`: recibe un término, devuelve
      `{ recipes:, exercises:, foods:, users: }` (`unaccent(name) ILIKE
      unaccent(?)`; recipes/exercises solo `published`; foods sin filtro de
      estado; users por `name`/`email`) + test (7 ejemplos, verde) —
      `app/queries/backoffice_search_query.rb`,
      `spec/queries/backoffice_search_query_spec.rb`. **Decisión no prevista
      en la spec**: el seed real (`lib/tasks/catalog.rake`) usa nombres con
      tildes ("Salmón", "Plátano"...) y `ILIKE` no las normaliza — sin
      corregirlo, buscar "salmon" no encontraría "Salmón" (bug de producto
      real, no solo de test). Se habilita la extensión nativa `unaccent` de
      Postgres (migración aditiva y reversible
      `20261025143954_enable_unaccent_extension.rb`, aplicada en `development`
      y `test`) en vez de añadir una dependencia de búsqueda nueva.
- [x] 6. `Backoffice::SearchController#index` + ruta `GET /admin/search` +
      vista con resultados agrupados por tipo (estado vacío si no hay
      coincidencias o el término está vacío) + request spec (4 ejemplos,
      verde) — `search_controller.rb`, `routes.rb`,
      `views/backoffice/search/index.html.erb`,
      `spec/requests/backoffice/search_spec.rb`. Claves i18n ya vía `t(".x")`
      bajo `backoffice.search.index.*` en `es.yml` (coherente con el trabajo
      de i18n de la tarea 4, en curso en paralelo).
- [x] 7. Campo de búsqueda en la cabecera del rail (`_rail.html.erb`,
      `form_with url: backoffice_search_path, method: :get`, `<label
      class="sr-only">`, foco visible `focus:ring-[var(--color-green)]`).
      **Hallazgo adicional** (fuera de las tareas 1-3 porque no usaba
      `var(--color-*)`): 4 formularios (`exercises/_form`, `recipes/_form`,
      `foods/_form`, `users/show`) tenían `focus:ring-2` sin color — el
      navegador caía al azul por defecto de Tailwind, inconsistente con el
      verde del sistema y con el criterio de aceptación "foco visible" del
      ticket. Normalizado a `focus:ring-[var(--color-green)]` en los 4 —
      `layouts/backoffice/_rail.html.erb`, los 4 ficheros anteriores
- [x] 8. Verificación final: `bundle exec rspec spec/requests/backoffice spec/queries`
      34/34 verde; RuboCop limpio (`app/controllers/backoffice`,
      `app/queries/backoffice_search_query.rb`); Brakeman sin warnings de
      seguridad nuevos (solo el EOL de Rails 8.0.5.1, preexistente, ajeno al
      ticket); barrido de `var(--color-` sin nombres antiguos; barrido de
      emoji sin resultados reales (el "✓" de `ai_review/index` es un
      checkmark decorativo del estado vacío, no un emoji con contenido
      semántico, se mantiene). **Hallazgo y fix**: 2 hex sueltos fuera de
      `@theme` (`color: #fff` en `_status_badge`/`recipes/_card`, texto sobre
      el badge "Borrador") — se añade el token `--color-on-draft: #ffffff`
      (no estaba en el doc, es el equivalente de `onGreen` para `draftText`)
      y se sustituyen ambos sitios. Build de Tailwind regenerado
      (`bin/rails tailwindcss:build`) para confirmar que no quedan tokens
      antiguos ni Space Grotesk en el CSS compilado (gitignored, no se
      commitea, se regenera en cada build/deploy). **Revisión final propia**:
      quedaba un `#fff` suelto en `.chip-on` dentro del propio
      `application.css` (fuera de `@theme` en sentido estricto); se añade
      `--color-on-ink` y se sustituye. Verificado de nuevo tras el ajuste:
      34/34 verde, RuboCop limpio, Brakeman sin warnings nuevos, sin hex
      sueltos en vistas (`grep -rn "color: #\|background: #"` vacío).
