# NUTRI-012: Objetivo con fecha — modelo de datos

- **Área:** backend / arquitectura · **Tipo de rama:** `arch`
- **Prioridad:** 🟠 media (es un cambio estructural: cuanto más tarde, más caro)

## Contexto

`docs/10-decision-objetivos/coach-semanal-vs-planificador-meta.md` recoge una
decisión **ya tomada**: los objetivos con meta y fecha (*"un 10K el 30 de agosto"*)
se consideran **centrales al producto**, no un extra. El commit `edab3d2`
("decision to add goal-with-date planning (after the mobile app)") lo confirma,
y sitúa el trabajo después de la app móvil.

Hoy el modelo asume objetivo **permanente y sin fecha**: `PROFILE.goal` es un
enum (perder grasa, fuerza, salud) y los planes son semanales (`week`), sin
noción de horizonte ni de fase.

El documento observa que el modelo con meta es un **superconjunto** del actual:
el objetivo genérico pasa a ser el caso "sin fecha".

## Objetivo

Preparar el modelo de datos para planificación hacia una fecha, sin romper lo
que ya funciona.

## Alcance

### Dentro
- Entidad de objetivo con fecha (evento, distancia/meta, fecha, nivel de partida).
- Noción de **fase** en el plan (base / build / peak / taper) — el patrón
  universal que documenta la investigación del doc.
- Relación plan ↔ objetivo, manteniendo el caso "sin fecha" funcionando.
- Migraciones **aditivas y reversibles** (`CLAUDE.md`: nada destructivo).
- Actualizar `docs/02-datos/esquema-bd.md` y `docs/03-api/contrato-api.md`.
- Registrar la decisión en `context/decisions/` (`/write-decision`).

### Fuera
- La lógica de fases y viabilidad → NUTRI-013.
- UI de la app → ticket posterior.

## Criterios de aceptación
- Se puede modelar "10K el 30/08 partiendo de X" sin romper perfiles existentes.
- Los usuarios sin objetivo con fecha siguen funcionando igual.
- El esquema documentado coincide con el real.

## Notas
- ⚠️ Es el ticket con más impacto estructural del backlog. Hacerlo **antes** de
  acumular más funcionalidad encima del modelo semanal reduce mucho el coste.
  Conviene `/nova-spec` con calma y una decisión escrita.
