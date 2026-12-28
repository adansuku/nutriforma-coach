# Deportes como tabla sembrada desde YAML, con nombres por i18n

**Date**: 2026-12-16

## Decision
Los deportes viven en la tabla `sports` (NUTRI-049), sembrada desde
`config/sports.yml` con `SportCatalog.sync!` (`catalog:sports`, upsert
idempotente por `key`, nunca borra: un deporte se retira con `active:
false`). `Exercise#sport` y `Profile#sport` siguen siendo strings y validan
contra `Sport.active` (concern `SportReference`, solo cuando el valor
cambia). Cada deporte guarda `session_types` y `metrics` como `string[]` de
un vocabulario cerrado (`Sport::SESSION_TYPES`, `Sport::METRICS`), más
`icon`, `position` y `engine_supported`. Los nombres y etiquetas **no se
guardan**: salen de i18n (`sports.names.<key>`, `sports.session_types.<k>`,
`sports.metrics.<k>`). Se conserva la clave `road` para running, así no hay
que migrar datos. La migración que crea la tabla inserta además las 10
claves con `engine_supported` (`ON CONFLICT DO NOTHING`), para que la
validación funcione tras `db:prepare` antes del seed.

## Alternatives considered
- **Mantener constantes enum en el modelo** (`Exercise::SPORTS`,
  `Profile::SPORTS`).
  - Pros: sin tabla ni seed; cero consultas.
  - Cons: dos listas que ya divergían, sin sitio para tipos de sesión,
    métricas ni `engine_supported`, y sin `GET /v1/sports` del que tire la
    app. Cada deporte nuevo es un cambio de código en varios sitios.
- **Nombres en una columna jsonb** (`name: { es:, en: }`).
  - Pros: editable sin desplegar.
  - Cons: duplica el sistema de i18n del proyecto (CLAUDE.md: todo texto
    visible va por `I18n.t`), un idioma nuevo obliga a tocar datos y no
    locales, y los nombres de deporte son vocabulario de producto, no
    contenido.
- **CRUD de deportes en el backoffice ya.**
  - Pros: el staff añade deportes sin desarrollador.
  - Cons: un deporte nuevo necesita sus etiquetas i18n y, para el motor,
    metodología en código; un formulario daría una falsa sensación de que
    basta con crear la fila. Fuera de alcance hasta que haya demanda real.

## Consequences
- Añadir un deporte = una entrada en `config/sports.yml` + sus claves en
  `config/locales/{es,en}.yml` + `catalog:sports`. Un spec
  (`spec/config/sports_i18n_spec.rb`) comprueba que no falte ninguna
  traducción.
- Nunca renombrar una `key`: perfiles y ejercicios la guardan sin FK.
- `engine_supported` separa catálogo y motor: hoy solo trail, road y
  strength generan entreno automático; el resto lo planifica el entrenador
  (ver `docs/05-reglas/motor-reglas.md` §4.4).
- Coste aceptado: validar `sport` hace una consulta por guardado (solo si el
  valor cambia), y el entorno de test depende de sincronizar el catálogo en
  `before(:suite)`.
