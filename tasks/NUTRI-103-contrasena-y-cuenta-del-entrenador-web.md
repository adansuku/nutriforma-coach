# NUTRI-103: Contraseña y cuenta propia del entrenador en la web

- **Área:** backend (backoffice) · **Tipo de rama:** `feature`
- **Prioridad:** 🟠 media · **Depende de:** NUTRI-033 (envío de email real)
- **Origen:** revisión QA con Chrome (2026-12-17)

## Problema

`/admin/sign_in` es la puerta única de staff y entrenadores («Panel de Nutriforma
para entrenadores, centros y equipo»), pero la gestión de la cuenta solo existe
para el staff:

- **«¿Has olvidado tu contraseña?»** (`/admin/password/new`) es el flujo de
  Devise del modelo `Admin` (`devise_for :admins`). Un entrenador o asistente es
  un `User`, así que al escribir su email nunca recibirá nada: o ve «email no
  encontrado» o un mensaje de éxito que no se cumple. NUTRI-033 solo cubre la
  recuperación desde la app (API + pantallas Expo), y los entrenadores ya no usan
  la app.
- Con `config.paranoid` desactivado, ese formulario además revela si un email es
  de un administrador.
- Dentro del panel no hay **ninguna pantalla de cuenta**: el entrenador no puede
  cambiar su contraseña, su nombre ni su email. El bloque de usuario del menú
  (nombre y rol) no es un enlace.
- El propietario tampoco puede **renombrar la organización**: Ajustes muestra
  «Estudio Vidal Trail» sin opción de editar.

## Alcance

### Dentro
- El formulario de recuperación de `/admin` atiende a los dos tipos de cuenta:
  busca primero `Admin` y, si no, `User` con alguna membresía, y envía el enlace
  correspondiente. Respuesta siempre neutra («Si el email existe, te hemos
  enviado un enlace»).
- Página web para fijar la nueva contraseña de un `User` (sirve también como
  destino del email de NUTRI-033 si allí se elige «página web»).
- Pantalla «Mi cuenta» en el panel (enlazada desde el bloque de usuario del
  menú): nombre, email y cambio de contraseña pidiendo la actual.
- En Ajustes, el propietario puede cambiar el nombre de la organización
  (`OrganizationPolicy#update?`).
- **Consentimiento RGPD en el alta web** (pendiente detectado en la revisión de
  NUTRI-034, PR #84): el alta de entrenador (`/admin/sign_up`) y el registro de
  un miembro invitado (`/admin/invitations/:token`) piden la misma casilla
  obligatoria que la app, con enlace a la política de privacidad, y guardan
  `users.consented_at`. Sin la casilla, el formulario muestra el error en el
  campo y no crea la cuenta. Un usuario que ya existe y acepta una invitación
  con su cuenta no vuelve a consentir si ya tiene `consented_at`.
- «Mi cuenta» muestra la fecha del consentimiento y enlaza a la exportación de
  datos y a la baja de NUTRI-034, o explica cómo pedirlas si allí solo existen
  en la app.
- Manual del entrenador y capturas.

### Fuera
- Proveedor de email y plantillas base (NUTRI-033).
- Baja de la cuenta y exportación de datos (NUTRI-034).
- Verificación de email.

## Criterios de aceptación
- Un entrenador pide el enlace desde `/admin/password/new`, lo recibe (en
  `letter_opener` en desarrollo) y entra con la contraseña nueva.
- El formulario responde igual para un email existente y uno inexistente.
- Un miembro cambia su nombre y su contraseña desde «Mi cuenta»; con la
  contraseña actual incorrecta ve el error en el campo.
- El propietario renombra la organización y el nombre nuevo aparece en el menú;
  un entrenador o asistente no ve la opción (403 si fuerza la petición).
- Crear una cuenta de entrenador o de miembro invitado en la web sin marcar el
  consentimiento no crea la cuenta; marcándolo, el usuario queda con
  `consented_at`. Specs de request de los dos formularios.
- Tests en verde, textos vía i18n (`es`).
