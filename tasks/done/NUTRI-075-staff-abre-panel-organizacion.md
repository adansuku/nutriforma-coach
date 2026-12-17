# NUTRI-075: El staff abre el panel de cualquier organización (modo soporte)

- **Área:** backend (backoffice) · **Tipo de rama:** `feature`
- **Prioridad:** 🟠 alta · **Depende de:** NUTRI-073
- **Épica:** [Plataforma del entrenador](epics/mvp4-plataforma-entrenador.md) · visión en `docs/11-plataforma-entrenador/vision.md`

## Problema

**Pedido por el propietario (2026-12-17):** el staff de Nutriforma (`Admin`) debe poder
ver todo. La visión ya le da «soporte, todas las organizaciones», pero tras NUTRI-073:
- un `Admin` que abre `/admin/panel` vuelve a `/admin`;
- en **Organizaciones** solo hay un listado y una ficha.

Así no puede ver lo que ve un entrenador ni ayudarle.

## Objetivo

Desde el backoffice del staff, abrir el panel de cualquier organización y trabajar
en él con los permisos de su propietario, sin conocer su contraseña, dejando claro en
pantalla que es staff y registrando lo que hace.

## Alcance

### Dentro
- **Entrar.** En la ficha de una organización (`/admin/organizations/:id`) hay un botón
  «Abrir panel». Lleva a `/admin/panel` con esa organización activa en **modo soporte**.
  El listado de organizaciones tiene también el acceso directo.
- **Permisos en modo soporte** *(default provisional, `AUTOPILOT.md`)*: los mismos que el
  `owner` de esa organización. Ve y edita clientes, biblioteca, bloques, calendario y
  ajustes. Ninguna otra organización: un recurso de otra organización sigue dando 404.
  Las políticas de Pundit reciben un contexto que representa al staff con rol `owner`
  en esa organización, sin crear una membresía real ni un `User` falso en la BD.
- **Autoría.** Lo que crea o cambia el staff queda atribuido al staff. Si una tabla
  exige un `User` como autor (`created_by_id`), el ticket decide la opción **aditiva**:
  una columna nullable `created_by_admin_id`, o el autor queda nulo y se apunta en la
  auditoría. Se anota en `AUTOPILOT.md`.
- **Barra de soporte** fija arriba, en todas las pantallas del panel, también en el
  móvil: «Estás viendo el panel de *Estudio Vidal* como staff», con un botón «Salir» que
  vuelve a la ficha de la organización.
- **Auditoría.** Tabla nueva `support_events` (migración aditiva) con el admin, la
  organización, la acción (entrar, salir, crear, editar, borrar), el recurso y la hora.
  La ficha de la organización lista los últimos eventos.
- **Sesión.** El modo soporte vive en la sesión del `Admin`. Si el staff cierra sesión
  o sale, se acaba. No afecta a la sesión de ningún entrenador.
- **Tests.** Request specs:
  - entrar y salir;
  - permisos de owner en esa organización y 404 en las demás;
  - la barra aparece en todas las pantallas del panel;
  - cada acción de escritura deja su evento;
  - un entrenador no puede activar el modo soporte.
- **Manual** del staff (`docs/manual/staff/`) con su capítulo y capturas.

### Fuera
- Entrar como un usuario concreto (suplantación de un `User`) o como deportista en la app.
- Permisos de staff por niveles (soporte de solo lectura frente a edición): más adelante si hace falta.

## Criterios de aceptación
- Con `admin@nutriforma.dev`, Organizaciones → Estudio Vidal → «Abrir panel» muestra el panel de esa organización con la barra de soporte, y se puede crear y editar como su owner.
- «Salir» vuelve a la ficha de la organización, y la ficha lista la entrada, las acciones y la salida.
- Un entrenador no puede usar el modo soporte, y el staff en modo soporte no ve nada de otras organizaciones.
- RSpec, RuboCop y Brakeman en verde; textos vía i18n (`es`); migración aditiva y reversible.
