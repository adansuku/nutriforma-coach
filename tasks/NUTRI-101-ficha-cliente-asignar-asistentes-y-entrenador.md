# NUTRI-101: Ficha del cliente — asignar asistentes y cambiar de entrenador

- **Área:** backend (backoffice) · **Tipo de rama:** `feature`
- **Prioridad:** 🟠 media · **Depende de:** —
- **Origen:** revisión QA con Chrome (2026-12-17)

## Problema

El rol **asistente** no sirve para nada en el panel web porque nadie puede darle
clientes:

- Con `manual.asistente@nutriforma.dev` (Diego Santos, asistente de Estudio Vidal
  Trail), Inicio y Clientes muestran «Aún no tienes clientes asignados.
  Aparecerán aquí cuando te asignen alguno».
- Con la propietaria (`manual.entrenador@nutriforma.dev`), la ficha del cliente
  (`/admin/panel/clients/:id`) solo permite «Archivar cliente». No hay forma de
  **asignar un asistente** al cliente ni de **pasarlo a otro entrenador**, aunque
  el modelo y la API lo soportan desde NUTRI-044 (`coach_client_assistants`,
  permiso `reassign_clients` solo para el propietario, `ManageCoachClient`).
- Al invitar un cliente (`/admin/panel/clients/new`), el propietario tampoco
  puede elegir en nombre de qué entrenador invita.

Desde NUTRI-074 el panel de la app ya no existe, así que la web es la única
interfaz para esto.

## Alcance

### Dentro
- En la ficha de un cliente activo, bloque «Equipo»: entrenador responsable y
  asistentes asignados.
  - Propietario: cambiar el entrenador (lista de miembros `owner`/`coach`) y
    añadir o quitar asistentes.
  - Entrenador: añadir o quitar asistentes en sus propios clientes (misma regla
    que la API, `assign_plans`).
  - Asistente: lo ve en solo lectura.
- En «Invitar cliente», el propietario puede elegir el entrenador (por defecto él
  mismo) cuando la organización tiene más de un entrenador.
- Reutilizar `ManageCoachClient` y las policies existentes; sin lógica nueva en
  el controlador.
- Estados vacíos de Inicio y Clientes del asistente: sin el botón «Ir a clientes»
  (lleva a otra pantalla vacía) y sin la tarjeta «Invitaciones pendientes», que
  para él siempre es 0.
- Capítulo del manual y capturas.

### Fuera
- Reparto masivo de clientes y filtros por entrenador en la lista.
- Aviso al asistente o al cliente del cambio (NUTRI-059).

## Criterios de aceptación
- La propietaria asigna a Diego como asistente de un cliente y, al entrar Diego,
  ese cliente aparece en su Inicio y en Clientes, en solo lectura.
- La propietaria cambia el entrenador de un cliente; un entrenador que no es
  propietario no ve esa opción y recibe 403 si fuerza la petición.
- Un asistente no puede asignarse clientes a sí mismo (403).
- Tests en verde, textos vía i18n (`es`).
