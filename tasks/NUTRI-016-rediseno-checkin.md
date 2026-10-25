# NUTRI-016: Check-in paso a paso y resultado del ajuste

- **Área:** mobile · **Tipo de rama:** `refactor`
- **Prioridad:** 🟠 media · **Depende de:** NUTRI-010

## Problema

El check-in (`src/app/(app)/checkin.tsx`, NUTRI-008) es un formulario único con
varias escalas 1–5 seguidas. El requisito de producto es "check-in en ~1
minuto" y para todas las edades eso pide **una pregunta por pantalla**.

## Objetivo

Rehacer el check-in como flujo guiado y presentar el resultado del motor de
ajuste en lenguaje llano.

## Alcance

### Dentro
- Una pregunta por pantalla con `StepBar` ("Pregunta 2 de 5") y botón atrás.
- **Peso** con selector −/+ grande (pre-rellenado desde `GET /checkins/prepare`)
  y referencia "Semana pasada: X kg".
- **Escalas** (cumplimiento, energía, hambre, sueño) con `ScaleOption`: texto +
  barras de nivel, opción seleccionada marcada. Etiquetas desde
  `features/checkin/scale-labels.ts` (siguen siendo provisionales).
- Bloque opcional de **señales digestivas** como paso propio y saltable,
  manteniendo el disclaimer clínico existente (`features/checkin/clinical.ts`).
- "Siguiente" bloqueado hasta responder; "Enviar check-in" en el último paso.
- **Pantalla de resultado**: qué cambia la próxima semana (calorías, volumen)
  con antes → después y una frase explicativa; "Sin ajustes" con mensaje positivo.
- Mismo contrato de API (`POST /checkins`), sin cambios de backend.
- Tests: flujo completo, atrás conserva respuestas, resultado con y sin ajuste.

### Fuera
- Cambiar la semántica de las escalas (pendiente del socio experto, §5.5).
- Recordatorio push (NUTRI-038).

## Criterios de aceptación
- El check-in completo cabe en ≤ 6 pantallas y se puede hacer sin teclado (salvo notas).
- El resultado explica el ajuste sin jerga ("Subimos un poco la comida porque…").
- Las líneas rojas clínicas de microbiota se mantienen intactas.

## Referencias
- Canvas de diseño: artboard **Check-in semanal**.
- `docs/06-microbiota/enfoque-microbiota.md` (líneas rojas).
