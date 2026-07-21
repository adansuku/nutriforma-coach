# NUTRI-013: Objetivo con fecha — fases y regla de viabilidad

- **Área:** backend · **Tipo de rama:** `feature`
- **Prioridad:** 🟠 media · **Depende de:** NUTRI-012

## Contexto

Con el modelo de datos listo (NUTRI-012), toca la lógica: repartir las semanas
entre hoy y la fecha objetivo en fases, y decidir qué hacer cuando no da tiempo.

`docs/10-decision-objetivos/` documenta el patrón de las apps de referencia:
planificar **hacia atrás** desde la fecha en base → build → peak → taper.

Y marca duraciones mínimas (benchmark Runna):

| Distancia | Semanas mínimas |
|---|---|
| 5K | 8+ |
| 10K | 10+ |
| Media | 12+ |
| Maratón | 16+ |

## Objetivo

Generar un plan multi-semana por fases hacia la fecha, con una **regla de
viabilidad** explícita cuando el plazo es corto.

## Alcance

### Dentro
- Cálculo de fases hacia atrás desde la fecha objetivo, como **POROs puros** en
  `app/domain/rules/` (misma disciplina que el resto del motor: sin Rails).
- **Regla de viabilidad** — el documento la señala como necesaria: si faltan
  pocas semanas para el nivel del usuario, avisar (*"te preparo para terminarla,
  no para tu mejor marca"*) o proponer alternativa (mover fecha, 5K intermedio).
- Integrar con el check-in: un ajuste semanal debe respetar la fase en curso
  (un taper no se "arregla" subiendo volumen).
- Cobertura de test exhaustiva, como el resto del motor.

### Fuera
- IA generando planes. El documento es tajante y es un hallazgo clave:
  *"Las apps líderes NO generan planes con IA libre"* — Runna diseña con
  entrenadores y la IA solo monitoriza. Nutriforma sigue ese modelo: **reglas
  validadas por el experto**, IA dentro de esas reglas.

## Decisiones abiertas — requieren al socio experto
- Reparto exacto de semanas por fase según distancia y nivel.
- Umbral de viabilidad por distancia (¿el suelo de ~6 semanas de Runna?).
- Cómo se pide el punto de partida. Runna pide el **tiempo actual, no el
  objetivo**, para fijar ritmos seguros — decidir si se adopta.

## Criterios de aceptación
- Dado un objetivo con fecha, se genera un plan por fases hasta esa fecha.
- Un plazo insuficiente produce un aviso claro o una alternativa, nunca un plan
  silenciosamente irreal.
- El ajuste del check-in respeta la fase.

## Referencias
- `docs/10-decision-objetivos/coach-semanal-vs-planificador-meta.md`
- `docs/05-reglas/motor-reglas.md`
