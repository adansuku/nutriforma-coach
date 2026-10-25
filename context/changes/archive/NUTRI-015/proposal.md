# NUTRI-015: Detalle de entreno y comida del día

## Story
Como usuario quiero abrir mi entreno o mi comida del día y, si algo no me
encaja, cambiarlo con toques grandes y una foto, sin desplegables.

## Goal
Dos pantallas de detalle con el sistema visual claro y la sustitución como hoja
inferior (3 toques + confirmar), sin tocar el backend.

## Context
Hoy redirige al detalle con `training/[id]`, que era un placeholder. La
sustitución vivía en línea en la pantalla Plan hasta NUTRI-014; el canvas la
mueve aquí (`canvas.md §4–5`). `GET /training-plans/:id` y
`GET /nutrition-plans/:id` ya existen y los serializers anidan el ejercicio
completo (material incluido) y la receta con macros.

## Scope
### In scope
- **Entreno:** foto de cabecera, duración / intensidad (RPE en palabras) /
  material, lista numerada con «series × reps», «Cambiar» por ejercicio y el
  consejo fijo.
- **Comida:** anillo de kcal, barras de Proteína / Hidratos / Grasas, tarjetas
  con foto, kcal, proteína y etiquetas de microbiota traducidas, «Cambiar».
- **Hoja de cambio** reutilizable: alternativas con foto, motivo opcional en
  chips, «Confirmar cambio»; registra el motivo (misma API de NUTRI-019).
- Tipos de la API: `equipment`/`type` del ejercicio y macros de la receta.
- Tests: pintado y flujo de cambio con motivo en ambas pantallas.

### Out of scope
- Marcar hecho (`NUTRI-024`), selector L–D (`023`), receta completa (`026`).

## Closed decisions
- **Sin endpoint nuevo:** el detalle recibe `planId` + `sessionId` (o `planId`)
  y busca la sesión/comida en el plan. Hoy pasa ambos. Un deep link antiguo
  muestra «no encontrado», no rompe.
- **Intensidad:** media de los RPE de la sesión en palabras (≤4 suave, ≤7
  moderada, >7 alta).
- **Material:** el del primer ejercicio de la sesión (el generador usa un
  material por bloque).
- **Macros:** barras planificado / objetivo, igual que el anillo, porque no hay
  registro de comidas hasta 024.
- **«Ver receta» y «Empezar»** se omiten: sus destinos son 026 y 024.
- **Etiquetas:** 9 tags conocidos traducidos; un tag nuevo se muestra tal cual.

## Expected behavior
- Normal: se ve el entreno/comida del id pedido y «Cambiar» abre la hoja.
- Edge: sesión de carrera sin ejercicios → «Sesión continua…», sin lista.
- Edge: sin alternativas → mensaje; no se puede confirmar sin elegir.
- Failure: el plan no existe → texto de no encontrado; el cambio falla → error
  en la hoja y el plan no se recarga.

## Success criteria
- Cambiar un ejercicio y una comida con ≤ 3 toques + confirmar, con motivo.
- El evento de sustitución se registra (`substituteExercise`/`substituteMeal`).
- Sin abreviaturas; textos vía `t()`.
- `npm test`, `typecheck`, `lint` en verde.

## Architectural impact
- Affected services: mobile only.
- Referenced decisions: `plan-day-computed-in-mobile`
- Requires a new decision?: no

## Verification without automated tests
1. Hoy → tarjeta de entreno → detalle con métricas y lista.
2. Cambiar un ejercicio: hoja con fotos, elegir, motivo, confirmar; vuelve
   cambiado.
3. Comida: anillo y barras; cambiar una comida con foto.
4. Abrir `/training/x` con un id inexistente: «No encontramos este entreno».

## Risks
- El detalle depende de `planId` en la URL; al regenerar el plan, un enlace
  guardado deja de resolver (aceptable hasta 023).
- La hoja no tiene gesto de arrastre; se cierra con Cancelar o el fondo.
