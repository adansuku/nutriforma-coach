# NUTRI-019: Sustituir comida/ejercicio desde la app

- **Área:** mobile · **Tipo de rama:** `feature`
- **Prioridad:** 🟠 media (valor directo del MVP; backend ya listo)

## Problema

El backend ya soporta sustituciones: `POST /v1/session-exercises/:id/substitute`
y `POST /v1/meals/:id/substitute` (sobrescriben la fila y registran el evento
`SUBSTITUTION` con motivo — la señal de preferencia para la IA del MVP 3). La
pantalla Plan de la app **muestra** el plan pero no permite sustituir nada.

Poder cambiar "esa comida que no me gusta" o "ese ejercicio que no puedo hacer"
es una de las promesas centrales del producto ("adaptación a tu realidad").

## Objetivo

Que el usuario sustituya una comida o un ejercicio de su plan desde la app,
indicando el motivo.

## Alcance

### Dentro
- `mobile/src/api/substitutions.ts`: `substituteExercise(id, {exercise_id?, reason})`,
  `substituteMeal(id, {recipe_id?, reason})`.
- En la pantalla Plan: acción "sustituir" en cada ejercicio/comida.
- Selector de motivo (enum del contrato: no_gusta, no_material, molestia_lesion,
  sin_ingredientes, falta_tiempo, otro) — con etiquetas ES.
- Si no se pasa `exercise_id`/`recipe_id`, el backend propone uno (ya lo hace);
  la app puede dejar que el sistema elija o mostrar alternativas.
- Refrescar el plan tras sustituir. Tests (requiere NUTRI-003).

### Fuera
- Sugerir alternativas con IA en tiempo real — MVP 3.

## Criterios de aceptación
- El usuario sustituye un ejercicio y una comida desde el plan, con motivo.
- El plan mostrado se actualiza con la sustitución.
- El evento `SUBSTITUTION` queda registrado en el backend (verificable).

## Referencias
- `docs/03-api/contrato-api.md` (endpoints substitute).
- `docs/07-decisiones/decisiones-modelado.md` (decisión 3: sobrescribir + evento).
