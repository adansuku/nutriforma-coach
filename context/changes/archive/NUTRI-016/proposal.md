# NUTRI-016: Check-in paso a paso y resultado del ajuste

## Story
Como usuario quiero responder el check-in una pregunta cada vez, sin una lista
larga de escalas, y entender en lenguaje llano qué cambia la próxima semana.

## Goal
Flujo guiado de 6 preguntas + bloque digestivo opcional, con resultado
«antes → después» y el mismo contrato (`POST /checkins`), sin tocar backend.

## Context
El check-in de NUTRI-008 era un formulario único (peso, entrenos, 4 escalas,
2 digestivas, RPE, rendimiento, lesión). El canvas (§6) pide una pregunta por
pantalla, `StepBar` de 6 pasos y el digestivo como paso saltable aparte.

## Scope
### In scope
- Seis pasos: peso (−/+ grande con referencia de la semana pasada), adherencia,
  entrenos completados (chips 0–N con los planificados), energía, hambre y sueño.
- Paso 7 opcional: hinchazón (0–3) y tránsito (1–7), saltable; el aviso clínico
  se mantiene y aparece en cuanto una señal sale de rango.
- «Siguiente» bloqueado hasta responder; «Atrás» conserva respuestas.
- Resultado: «Tu próxima semana», frase del motor, kcal antes → después y
  variación de volumen; sin ajuste, «Todo en orden, seguimos igual» en verde.
- Copy vía `t()`.

### Out of scope
- Semántica de las escalas (§5.5, socio experto).
- Recordatorio push (038).

## Closed decisions
- **El sexto paso es «entrenos completados»**: es el único dato del contrato que
  el backend no puede calcular (`prepare.workouts_done` siempre es null) y el
  canvas no enumera los seis. Se pregunta con chips (un toque, sin teclado).
- **RPE y rendimiento salen del flujo**: el ticket fija 6 pantallas y no los
  incluye. Consecuencia: R8 (descarga) no puede dispararse. Se documenta como
  deuda; si se quiere recuperar, hace falta un séptimo paso condicionado a
  «he entrenado».
- **Lesión nueva sale del check-in**: ya existe `(app)/injuries.tsx` para
  reportarla; el ticket no la incluye y no se pierde la vía de reporte.
- **Digestivo fuera del contador**: `StepBar` de 6; el paso opcional se rotula
  «Paso opcional» y no finge ser el séptimo de seis.
- **Antes → después solo en kcal**: la API expone deltas, no valores objetivo.
  Con el plan de nutrición actual se calcula el después; el volumen no tiene
  línea base y se muestra como porcentaje.
- **Peso sin referencia**: si `prepare.weight` es null no se inventa un valor;
  se pide con un campo numérico (única excepción de teclado, junto a notas).

## Expected behavior
- Normal: 6 pantallas + envío; el resultado explica el ajuste.
- Edge: paso digestivo saltado → check-in sin señales digestivas.
- Edge: sin plan de nutrición → el resultado muestra el porcentaje, no el par.
- Failure: error al enviar → mensaje y el formulario no se pierde.

## Success criteria
- ≤ 6 pantallas obligatorias, sin teclado salvo peso sin referencia.
- El resultado no usa jerga: frase del motor + cifras.
- Líneas rojas clínicas intactas (aviso en formulario y resultado).
- `npm test`, `typecheck`, `lint` en verde.

## Architectural impact
- Affected services: mobile only.
- Referenced decisions: —
- Requires a new decision?: no

## Verification without automated tests
1. Completar el check-in tocando solo botones; volver atrás y comprobar que la
   respuesta sigue marcada.
2. Saltar el bloque digestivo y ver el resultado neutro.
3. Marcar hinchazón intensa y ver el aviso clínico antes de enviar.
4. Con ajuste: leer la frase y el par de kcal; el volumen como porcentaje.
