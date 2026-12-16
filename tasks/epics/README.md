# Épicas — roadmap por MVP

Documentos de alcance por fase, **antes** de bajar a tickets. Cada épica
describe qué entra, qué hay ya preparado en el modelo de datos, qué la bloquea,
y los tickets candidatos esbozados. Cuando una fase se activa, se convierten los
candidatos en ficheros `NUTRI-NNN` en `tasks/` y se arranca con `/nova-start`.

Fuente: `docs/01-producto/documento-maestro.md §12` (roadmap) y los docs de
stack, diseño, decisiones y datos. **No es un backlog nuevo** — es el mapa para
generarlo por fases sin llenar `tasks/` de tickets que dependen de decisiones
aún abiertas (socio experto, proveedor de imágenes, histórico real de usuarios).

## Índice

| Épica | Fase | Estado | Bloqueado por |
|---|---|---|---|
| [MVP1 — huecos](mvp1-huecos.md) | MVP 1 | 🟡 abierta | — (accionable ya) |
| [MVP2 — Hyrox + CrossFit](mvp2-hyrox-crossfit.md) | MVP 2 | 🔵 planificada | Metodología del socio experto |
| [MVP3 — IA](mvp3-ia.md) | MVP 3 | 🔵 planificada | Histórico de usuarios (solo el ajuste adaptativo) |
| [MVP4 — Plataforma del entrenador](mvp4-plataforma-entrenador.md) | MVP 4 | 🟢 activa | — (las claves de IA/imágenes solo para uso real) |

> MVP 4 se activó el 2026-12-16 como objetivo principal del producto.

## Principio de arquitectura (transversal)

`documento-maestro.md §12` y `CLAUDE.md` lo repiten: **el modelo de datos ya se
diseñó pensando en MVP 2-4.** Ninguna de estas épicas debería exigir migraciones
destructivas. MVP2 amplía valores de enum; MVP3 consume histórico
(`CHECKIN`/`AJUSTE`/`SUSTITUCION`) y usa campos ya previstos (`origen_ia`,
`estado`, `imagen_url`). Si una épica pide romper el esquema, es señal de que
algo no se pensó — revisar antes de implementar.
