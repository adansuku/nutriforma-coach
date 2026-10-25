# NUTRI-018: Bienvenida, login y onboarding

## Story
Como persona que abre la app por primera vez quiero entender qué me ofrece en
una frase y darme de alta sin rellenar un formulario denso.

## Goal
Bienvenida con propuesta de valor, login limpio y onboarding de una pregunta por
pantalla con progreso visible.

## Context
El wizard tenía 4 pasos con 3–4 campos cada uno y una barra propia sin
`StepBar`. El canvas (§1–2) pide `StepBar`, una pregunta por pantalla y pie fijo.
El ticket añade una pantalla de bienvenida que el canvas no describe.

## Scope
### In scope
- **Bienvenida**: marca, propuesta de valor, tres beneficios con icono y dos
  acciones (empezar / ya tengo cuenta).
- **Login**: mismo contrato, copy vía `t()`, aviso de que no es dispositivo
  médico (canvas §1.7).
- **Onboarding**: 13 pasos (uno por campo), `StepBar`, «Siguiente» bloqueado,
  «Atrás» sin perder respuestas, validación de rangos numéricos y envío final
  con `POST /profiles`.
- El gate de entrada lleva a la bienvenida cuando no hay sesión.

### Out of scope
- Campos nuevos (041/042), recuperar contraseña (033).

## Closed decisions
- **Sin foto en la bienvenida ni en las tarjetas de deporte**: el ticket pide
  assets estáticos con licencia comercial, pero `docs/08-diseno/imagenes.md`
  solo documenta el pool Unsplash del catálogo y no hay assets ni licencia
  anotada. Se usa la marca y chips (lo que el canvas ya contempla para el
  onboarding) en vez de inventar una URL.
- **13 pasos**: el ticket pide «cada paso del wizard actual en su propia
  pantalla» y el wizard agrupaba 13 campos en 4; los tres últimos son opcionales
  y se pueden saltar.
- **Login**: el canvas describe el acceso, no la bienvenida; el aviso médico se
  añade al pie del formulario.
- **Modo registro desde la bienvenida**: `?mode=register` abre el login en alta.

## Expected behavior
- Normal: bienvenida → alta → onboarding 13 pasos → Hoy.
- Edge: un paso numérico fuera de rango mantiene «Siguiente» deshabilitado.
- Edge: los pasos opcionales se saltan sin respuesta.
- Failure: el envío falla → el wizard conserva el estado y muestra el error en
  la pantalla que lo envuelve.

## Success criteria
- Una pregunta por pantalla con progreso visible.
- Volver atrás no pierde respuestas (test).
- El alta termina en `POST /profiles` con los 10 campos obligatorios.
- `npm test`, `typecheck`, `lint` en verde.

## Architectural impact
- Affected services: mobile only.
- Referenced decisions: —
- Requires a new decision?: no

## Verification without automated tests
1. Abrir la app sin sesión → bienvenida; «Empezar» abre el alta.
2. Completar los 13 pasos; al final se genera el plan y se entra en Hoy.
3. Volver atrás en el paso 5 y comprobar que el paso 1 sigue respondido.
