# Cómo crear tu cuenta o unirte a un equipo

Hay dos formas de empezar a usar el panel del entrenador, y las dos se hacen en
la web de Nutriforma, sin instalar nada:

- **Empiezas tu propio negocio** (entrenador, centro o club):
  [crea tu cuenta](#cómo-crear-tu-cuenta-de-entrenador).
- **Te unes al equipo de otra persona**:
  [acepta su invitación](#cómo-aceptar-una-invitación-a-un-equipo).

## Cómo crear tu cuenta de entrenador

1. Abre `/admin` en el navegador (en desarrollo, `http://localhost:5002/admin`).
2. Pulsa **Crear cuenta de entrenador**.

   ![Acceso a la web con el enlace para crear la cuenta](../img/entrenador-acceso-mobile.png)

3. Rellena **Tu nombre**, **Email**, **Contraseña** (mínimo 6 caracteres) y
   **Nombre de tu organización** (el de tu negocio; si trabajas solo, puede ser
   tu nombre). Los cuatro son obligatorios.
4. Marca la casilla **Acepto el tratamiento de mis datos según la política de
   privacidad**. El enlace abre la política en otra pestaña. Sin marcarla no se
   crea la cuenta.

   ![Formulario para crear la cuenta de entrenador](../img/entrenador-registro-desktop.png)

5. Pulsa **Crear cuenta**. Entras directamente en **Inicio**, como
   **Propietario** de tu organización.

Si algo falla (por ejemplo, la contraseña es corta), verás el motivo encima del
formulario y no se crea nada.

El email no puede estar ya en uso, tampoco por una cuenta de la app. Si es tu
caso, usa otro email.

## Cómo aceptar una invitación a un equipo

El propietario del equipo te pasa un **enlace de invitación** (ver
[cómo invitar a un miembro](ajustes.md#cómo-invitar-a-un-miembro)). Nutriforma
todavía no lo envía por email. El enlace caduca a los **7 días** y solo sirve
para el email al que se hizo la invitación.

Al abrirlo ves el nombre de la organización, tu rol y quién te invita. Lo que
haces después depende de si ya tienes cuenta.

> Aceptar la invitación convierte tu cuenta en una cuenta de entrenador. Si con
> ese email sigues tu propio plan en la app, al entrar en ella verás el
> [aviso del panel web](panel.md#si-entras-en-la-app-con-tu-cuenta-de-entrenador)
> en lugar de tu plan. Para conservarlo, pide que te inviten con otro email. La
> página de la invitación te avisa antes de aceptar.

### Si todavía no tienes cuenta

1. Abre el enlace.
2. Escribe **Tu nombre** y una **Contraseña**. El email ya viene puesto por la
   invitación y no se puede cambiar.
3. Marca la casilla de la **política de privacidad**.
4. Pulsa **Crear cuenta y unirme**. Entras en el panel de la organización.

![Invitación para crear la cuenta y unirse al equipo](../img/entrenador-invitacion-mobile.png)

### Si ya tienes cuenta

1. Abre el enlace.
2. Escribe la **Contraseña** de tu cuenta.
3. Si ves la casilla de la **política de privacidad**, márcala. Solo sale si
   tu cuenta aún no la había aceptado.
4. Pulsa **Entrar y aceptar**. Entras en el panel de la organización.

![Invitación para una cuenta que ya existe](../img/entrenador-invitacion-cuenta-desktop.png)

Si ya habías iniciado sesión con ese email, solo tienes que pulsar **Aceptar
invitación**.

Si no recuerdas tu contraseña, [recupérala](panel.md#si-no-recuerdas-tu-contraseña).
Al terminar puedes volver a abrir el enlace de la invitación.

## Si el enlace no funciona

| Lo que ves | Qué pasa | Qué hacer |
|---|---|---|
| **Este enlace no es válido** | El enlace está incompleto o mal copiado. | Cópialo entero o pide uno nuevo. |
| **La invitación ha caducado** | Han pasado 7 días. | Pide un enlace nuevo. |
| **La invitación se ha anulado** | La han revocado, o te han invitado otra vez y este enlace es el antiguo. | Usa el enlace más reciente o pide uno nuevo. |
| **La invitación ya se ha usado** | Alguien la aceptó. | Si fuiste tú, inicia sesión en `/admin`. |
| «…esta invitación es para otro email» | Tienes la sesión abierta con otra cuenta. | Pulsa **Cerrar sesión y continuar**. |
| «Ya formas parte de esta organización.» | No hace falta aceptar nada. | Entra en el panel. |
| «Eres cliente de esta organización…» | No puedes ser cliente y miembro a la vez. | Desvincúlate primero desde la app (ver [Tu entrenador](../cliente/entrenador.md)) y vuelve a abrir el enlace. |

![Aviso de enlace no válido](../img/entrenador-invitacion-no-valida-mobile.png)
