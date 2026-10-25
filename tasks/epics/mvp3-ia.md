# Épica MVP3 — IA

- **Fase:** MVP 3 · **Estado:** 🔵 planificada
- **Bloqueada por:** histórico real de usuarios (ajuste adaptativo) · proveedor
  de imágenes por decidir (catálogo visual)

## Qué es

`documento-maestro.md §12`: *"IA con feedback automático y ajustes semanales +
chat IA + IA generativa de catálogo (recetas/ejercicios e imágenes, con revisión
humana) — personalización adaptativa real y escalado de contenido."*

Los docs separan **cuatro capacidades distintas**. No mezclarlas: tienen dueño,
riesgo y dependencias diferentes.

## Restricciones permanentes (líneas rojas)

De `stack-tecnologico.md §57-70`, `diseno-y-ux.md` y `CLAUDE.md`:
- **IA dentro de las reglas validadas.** La IA propone; el experto y las reglas
  validan. Nunca generación libre para el usuario final.
- **Contenido IA = `status: draft` + traza de origen**, y solo lo `published`
  llega al generador. Revisión humana obligatoria antes de publicar.
- **Claude no genera imágenes** — eso es un modelo texto-a-imagen aparte.
- Provider: **API de Claude vía gema `anthropic`** (Haiku por coste, ~céntimos
  por usuario/mes según §stack).

## Las 4 capacidades → candidatos a ticket

### A) Chat IA de coaching
- Capa que llama a la gema `anthropic`, **sin tocar el motor** (`stack §55`).
- Consume histórico `CHECKIN`/`AJUSTE` para dar contexto al coach.
- Gating por plan: es valor PRO/ELITE (§13). Tickets: integración `anthropic` +
  endpoint de chat + UI móvil + límites por suscripción.
- Dependencia: ninguna dura; se puede empezar en cuanto haya presupuesto de fase.

### B) IA generativa de catálogo (herramienta interna del admin)
- **Visión del producto (2026-10-25):** la IA **genera automáticamente platos
  y ejercicios con su foto** (p. ej. un job periódico que rellena huecos del
  catálogo por deporte, nivel, material, grupo muscular o etiqueta de
  microbiota). Todo entra en el backend como **borrador**; desde "Revisar IA"
  el equipo los **clasifica** (corrige deporte, nivel, material, grupo
  muscular, etiquetas, alérgenos) y los marca **disponibles (publicados) o
  no**. Solo lo publicado llega al generador y a la app. B + C forman un único
  flujo de revisión, igual para recetas y ejercicios.
- Candidatos a ticket cuando se active la fase: (1) servicio de generación con
  la gema `anthropic` + job Sidekiq programado, (2) generación de imagen con el
  proveedor texto-a-imagen elegido, (3) cola "Revisar IA" con edición de
  clasificación y aprobar/descartar en lote, (4) métricas de la cola
  (pendientes, aprobados, descartados) en el Inicio del backoffice.
- Genera recetas/ejercicios desde un prompt (deporte, objetivo, restricciones).
- Entran como `draft` con traza de origen; un experto aprueba en el admin.
- Campos **ya en el esquema**: `status` (draft/published) y `source`/`source_ref`
  en exercises/foods/recipes. ⚠️ el doc los llama `origen_ia`/`estado`; el código
  usa inglés. No hay migración, es lógica + UI de admin.
- Tickets: servicio de generación + cola de revisión en el backoffice.

### C) Imágenes de catálogo
- Texto-a-imagen (**proveedor por decidir** — Claude NO), plantilla de marca:
  prompt base fijo + parámetros por ítem, entran como `draft` y se revisan.
- Campo ya existente: `image_url` en `recipes` y `exercises` (verificado
  2026-10-25). NUTRI-035 fija el formato/encuadre y el registro de origen de
  imagen con imágenes provisionales; las de IA reutilizan ese mismo campo y
  flujo (borrador → revisión → publicado), sin migración nueva.
- La cola `Backoffice::AiReviewController` ya existe como placeholder (lista
  borradores con `ai_origin`); NUTRI-030 le da el diseño nuevo.
- Plantilla visual: `docs/08-diseno/` (pendiente de definir estilo/encuadre).
- **Bloqueada** hasta decidir proveedor de imágenes y cerrar la plantilla.

### D) Ajuste adaptativo (motor que aprende del histórico)
- `documento-maestro.md §9`: *"un motor de aprendizaje usa el histórico de cada
  usuario para afinar la personalización, siempre dentro de las reglas validadas."*
- Consume `CHECKIN`/`AJUSTE`/`SUSTITUCION` (la señal de rechazos —
  `decisiones-modelado.md §50` la describe como el vector de preferencias).
- **Bloqueada** por lo obvio: necesita histórico real de usuarios, que no existe
  hasta que el MVP 1 lleve meses en producción. Es lo último de esta épica.
- Nota stack (§45): **no es ML propio** ni Python — sigue siendo reglas +
  posiblemente Claude sobre el histórico. Si algún día hiciera falta ML, sería
  un microservicio aislado, decisión futura.

## Orden interno sugerido
B (catálogo, desbloquea contenido y ayuda a MVP2) → A (chat, valor de pago) →
C (imágenes, cuando haya proveedor+plantilla) → D (adaptativo, cuando haya
histórico). B y A son los accionables sin esperar a nada externo.

## Coste
`stack §130`: chat con Claude Haiku ≈ céntimos por usuario/mes. La generación de
catálogo e imágenes es puntual (admin), no por usuario.
