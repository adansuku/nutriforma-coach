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
- Genera recetas/ejercicios desde un prompt (deporte, objetivo, restricciones).
- Entran como `draft` con traza de origen; un experto aprueba en el admin.
- Campos **ya en el esquema**: `status` (draft/published) y `source`/`source_ref`
  en exercises/foods/recipes. ⚠️ el doc los llama `origen_ia`/`estado`; el código
  usa inglés. No hay migración, es lógica + UI de admin.
- Tickets: servicio de generación + cola de revisión en el backoffice.

### C) Imágenes de catálogo
- Texto-a-imagen (**proveedor por decidir** — Claude NO), plantilla de marca:
  prompt base fijo + parámetros por ítem, entran como `draft` y se revisan.
- Campo `photo_url`/`imagen_url` previsto (verificar nombre exacto en recipes/
  exercises; en `measurements` ya es `photo_url`).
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
