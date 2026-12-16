# NUTRI-071: Admin sin valores internos en inglés

- **Área:** backend · **Tipo de rama:** `fix`
- **Prioridad:** 🟡 baja · **Depende de:** —

## Problema

Al capturar el manual (NUTRI-063) el panel `/admin` enseña valores internos en
inglés donde el usuario espera español. Incumple la regla de textos visibles vía
i18n con `es` por defecto. Las etiquetas sí están traducidas; los valores, no:

- Ficha de usuario (`/admin/users/:id`), tarjeta «Perfil»: `performance`,
  `trail`, `intermediate`, `gym`.
- Insignia de suscripción: «FREE» mientras el selector dice «Gratis»
  (`backoffice.shared.subscription.*` en `es.yml` vale `free`/`pro`/`elite`).
- Etiquetas del catálogo: recetas (`vegetarian`, `high_fiber`, `fermented`,
  `gluten_free`…), ejercicios (`legs`, `gym`, `strength`, `full_body`…) e
  insignia de origen de alimentos («OWN»).

## Alcance

### Dentro
- Traducir en las vistas los valores cerrados de perfil, suscripción, etiquetas
  y origen desde `es.yml`.
- Request specs que comprueben que esas páginas enseñan los valores en español.
- Regenerar las capturas `staff-*` con `tools/screenshots/run.sh`.

### Fuera
- Cambiar los valores almacenados o la API (siguen en inglés).
- Login del admin (NUTRI-069).

## Criterios de aceptación
- Ninguna página del admin enseña un valor interno en inglés.
- RSpec, RuboCop y Brakeman en verde; capturas del manual regeneradas.
