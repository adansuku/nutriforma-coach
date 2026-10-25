# NUTRI-025: Rediseño de bienvenida, login y onboarding

- **Área:** mobile · **Tipo de rama:** `refactor`
- **Prioridad:** 🟠 media · **Depende de:** NUTRI-024

## Problema

La primera impresión de la app (login + formulario inicial en
`src/features/onboarding/wizard.tsx`) es un formulario largo y denso. Para un
público de todas las edades, el onboarding tiene que sentirse corto y obvio.

## Objetivo

Aplicar el sistema visual claro a la entrada en la app: una pantalla de
bienvenida con foto, login limpio y un onboarding de **una pregunta por
pantalla** con barra de pasos.

## Alcance

### Dentro
- Pantalla de **bienvenida** (foto, propuesta de valor en una frase, 3
  beneficios con icono, "Empezar" / "Ya tengo cuenta · Entrar").
- **Login** con el nuevo estilo (campos grandes, errores claros vía i18n).
- **Onboarding paso a paso**: cada paso del wizard actual en su propia
  pantalla, con `StepBar`, botón atrás y botón "Continuar" deshabilitado hasta
  responder. Opciones como tarjetas grandes; deporte (Trail / Asfalto / Fuerza)
  como tarjetas con foto.
- Fotos de las tarjetas de deporte como assets estáticos de la app (con
  licencia que permita uso comercial — anotar origen).
- Mantener el contrato actual con `POST /profiles` (sin cambios de API).
- Tests: navegación entre pasos, "Continuar" bloqueado sin respuesta, envío final.

### Fuera
- Nuevos campos del perfil (NUTRI-022/023, épica MVP1).
- Recuperar contraseña (NUTRI-018).

## Criterios de aceptación
- El onboarding muestra una pregunta por pantalla con progreso visible.
- Se puede volver atrás sin perder respuestas.
- Un usuario nuevo completa el alta y llega a "Hoy" con el plan generado.

## Referencias
- Canvas de diseño: artboards **Bienvenida** y **Onboarding: deporte**.
- `docs/08-diseno/diseno-y-ux.md` (§Sistema visual claro).
