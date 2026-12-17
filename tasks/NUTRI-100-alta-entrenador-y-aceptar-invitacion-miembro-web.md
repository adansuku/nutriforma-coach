# NUTRI-100: Alta de entrenadores y aceptación de invitaciones de miembro en la web

- **Área:** backend (backoffice) · **Tipo de rama:** `feature`
- **Prioridad:** 🔴 alta · **Depende de:** —
- **Origen:** revisión QA con Chrome (2026-12-17)

## Problema

Desde la decisión del 2026-12-17 el entrenador trabaja solo en la web `/admin` y la
app es solo del deportista, pero **no hay ninguna pantalla para entrar en el
producto como entrenador o como miembro de un equipo**:

1. **No existe registro de entrenador.** `/admin/sign_in` solo tiene «Iniciar
   sesión» y «¿Has olvidado tu contraseña?». La app (`/login` → «Regístrate») crea
   siempre una cuenta de deportista. Hoy una organización solo nace llamando a la
   API a mano (`POST /v1/auth/register` con `role: coach`) o con la herramienta de
   capturas.
2. **La invitación de miembro no se puede aceptar.** En Ajustes → «Invitar a un
   miembro» (cuenta `manual.entrenador@nutriforma.dev`, propietaria) se crea la
   invitación y aparece un **«Token de invitación»** en crudo con el texto
   «Todavía no enviamos emails: comparte este token con … para que se una». Ese
   token no tiene dónde usarse: no hay página web para aceptarlo y la app no llama
   a `POST /v1/invitations/:token/accept` ni manda `invitation_token` al
   registrarse (`mobile/src` no lo referencia). El manual
   (`docs/manual/entrenador/ajustes.md`) dice «cuando la acepte, entrará en esta
   web», pero el paso de aceptar no existe.
3. **El token solo se ve una vez** (justo después de crear la invitación). La
   lista «Invitaciones pendientes» muestra email, rol y caducidad, sin enlace ni
   forma de volver a copiarlo: si el propietario recarga, tiene que revocar y
   crear otra.

Resultado: un entrenador nuevo no puede darse de alta y un propietario no puede
incorporar a su equipo sin ayuda técnica. Bloquea cualquier prueba con usuarios
reales y el flujo E2E de NUTRI-066 («registro de entrenador → …»).

## Alcance

### Dentro
- Página pública de **registro de entrenador** en la web (enlazada desde
  `/admin/sign_in`): nombre, email, contraseña y nombre de la organización. Usa
  `RegisterUser` (crea usuario `coach` + organización de una persona) y deja la
  sesión iniciada en `/admin/panel`.
- Página pública **`/admin/invitations/:token`** para aceptar una invitación de
  miembro: muestra organización, rol y quién invita; si el invitado no tiene
  cuenta, la crea ahí mismo (`RegisterUser` con `invitation_token`); si ya la
  tiene, inicia sesión y acepta (`AcceptInvitation`). Estados de error con texto
  claro: caducada, revocada, ya aceptada, email distinto.
- En Ajustes, sustituir el «token» por un **enlace de invitación** con botón
  «Copiar» (mismo componente que las invitaciones de cliente), disponible también
  en cada fila de «Invitaciones pendientes».
- Actualizar `docs/manual/entrenador/` (alta y ajustes) y sus capturas.

### Fuera
- Envío de la invitación por email (NUTRI-059).
- Verificación de email y cobro de planes de entrenador (NUTRI-062).
- Recuperación de contraseña del entrenador (NUTRI-103).

## Criterios de aceptación
- Una persona sin cuenta se registra como entrenador en la web y llega a
  `/admin/panel` con su organización creada.
- Un propietario crea una invitación, copia el enlace (también después de
  recargar la página) y el invitado, con o sin cuenta previa, la acepta en la web
  y entra al panel con el rol indicado.
- Una invitación caducada, revocada o de otro email muestra un mensaje claro, no
  un error genérico.
- Ningún texto de la interfaz habla de «token».
- Tests en verde, textos vía i18n (`es`).
