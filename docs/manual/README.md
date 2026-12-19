# Manual de usuario de Nutriforma

Este manual explica, paso a paso, cómo usar Nutriforma. Está escrito para personas
sin perfil técnico: cada capítulo responde a una tarea concreta («cómo hago mi
check-in», «cómo cambio una suscripción») y enseña la pantalla real.

![Pantalla Hoy de la app del cliente](img/cliente-hoy-mobile.png)

## Quién usa Nutriforma

| Actor | Quién es | Dónde trabaja |
|---|---|---|
| **Cliente** | El deportista que sigue su plan de entreno y comidas. | La app (móvil o navegador). |
| **Entrenador** | El profesional (o su centro y su equipo) que prepara los planes de sus clientes. | El panel del entrenador, en la web `/admin` (`/admin/panel`). Algunas secciones aún están en construcción. |
| **Staff** | El equipo interno de Nutriforma: catálogo, usuarios y soporte. | El panel interno, también en `/admin`. |

Entrenadores y staff entran por la misma página, `/admin`, y cada uno ve su
menú. La app es solo para el cliente.

## Índice

### Cliente

- [Índice del cliente](cliente/README.md)
- [Primeros pasos: crear la cuenta y el formulario inicial](cliente/primeros-pasos.md)
- [Hoy: tu entreno y tus comidas del día](cliente/hoy.md)
- [Cómo hacer el check-in semanal](cliente/check-in.md)
- [Cómo ver tu progreso y registrar una medida](cliente/progreso.md)
- [Perfil, cambios en tus datos y lesiones](cliente/perfil.md)
- [Tu entrenador: unirte, ver quién es y desvincularte](cliente/entrenador.md)

### Entrenador

- [Índice del entrenador](entrenador/README.md)
- [Cómo crear tu cuenta o unirte a un equipo](entrenador/alta.md)
- [Entrar en el panel y moverte por él](entrenador/panel.md)
- [Inicio: lo que necesita tu atención esta semana](entrenador/inicio.md)
- [Tus clientes: invitar, buscar y ver su ficha](entrenador/clientes.md)
- [Ajustes de la organización: miembros e invitaciones](entrenador/ajustes.md)
- [Tu biblioteca de ejercicios y recetas: buscar, filtrar y crear los tuyos](entrenador/biblioteca.md)
- [Bloques: entreno y dieta reutilizables (sesiones, semanas, programas, comidas y días)](entrenador/bloques.md)
- [Empezar con las plantillas de tu deporte](entrenador/plantillas.md)
- [Generar con IA: ejercicios, recetas y bloques](entrenador/ia.md)
- [Estilos de imagen: cómo se verán las imágenes con IA](entrenador/estilos-imagen.md)
- [Imágenes con IA de tus recetas y ejercicios](entrenador/imagenes-ia.md)

### Staff

- [Índice del staff](staff/README.md)
- [Entrar en el panel y pantalla de inicio](staff/acceso-e-inicio.md)
- [Buscar en el panel](staff/busqueda.md)
- [Usuarios: listado, ficha y suscripción](staff/usuarios.md)
- [Organizaciones: los negocios de los entrenadores](staff/organizaciones.md)
- [Cómo abrir el panel de un entrenador para ayudarle (modo soporte)](staff/modo-soporte.md)
- [Catálogo: recetas, alimentos y ejercicios](staff/catalogo.md)
- [Revisar el contenido generado con IA](staff/revision-ia.md)
- [Estilos de imagen globales](staff/estilos-imagen.md)
- [Imágenes con IA del catálogo](staff/imagenes-ia.md)
- [Manual interno: qué hace cada parte](staff/manual-interno.md)

## Cómo se mantiene

- **Las capturas no se editan a mano.** Se generan con `tools/screenshots/run.sh`,
  que abre la app y el panel en un navegador automático y guarda cada pantalla en
  `docs/manual/img/` (versión de ordenador `-desktop` y de móvil `-mobile`).
- La lista de pantallas vive en `tools/screenshots/screens.json`. **Cada ticket que
  cambia la interfaz** actualiza su capítulo y añade ahí sus pantallas nuevas.
- `node tools/screenshots/check-manual.mjs` comprueba que todas las imágenes que
  citan los capítulos existen y que ninguna captura se queda sin usar.
- Cuentas de demo que usan las capturas (solo en desarrollo, las crea la propia
  herramienta):
  - `manual.cliente@nutriforma.dev`: **Laura Martín**, de **Gimnasio**, con perfil,
    planes automáticos de fuerza (con una sesión hoy) y medidas.
  - `manual.nuevo@nutriforma.dev`: sin perfil, para enseñar el formulario inicial.
    Tiene una invitación de miembro que nunca acepta, para enseñar la pantalla de
    quien ya tiene cuenta.
  - `manual.entrenador@nutriforma.dev`: **Marta Vidal**, entrenadora y propietaria
    de la organización «Estudio Vidal».
  - `manual.asistente@nutriforma.dev`: **Diego Santos**, asistente de esa
    organización (entró con una invitación). Tiene asignado a Javier Torres.
  - `manual.coach@nutriforma.dev`: **Sergio Navarro**, segundo entrenador de esa
    organización (entró con una invitación), para que el propietario vea el
    selector de entrenador.
  - `manual.invitado@nutriforma.dev`: solo una invitación pendiente, sin cuenta.
  - `manual.vinculado@nutriforma.dev`: **Javier Torres**, cliente de Marta Vidal
    (se registró con un código de invitación), jugador de **Pádel**. Tiene perfil,
    pesajes, un objetivo de competición, check-ins y una lesión reciente, para
    enseñar el panel del entrenador, pero no planes: los prepara su entrenadora.
    Las capturas del calendario le aplican la plantilla de Nutriforma
    «Pretemporada de pádel (4 semanas)».
  - `manual.plan@nutriforma.dev`: **Nuria Gil**, de **Gimnasio**, cliente de Marta
    Vidal con un plan de su entrenadora (bloques de gimnasio) y valoraciones.
  - `athlete@demo.nutriforma.dev`: el deportista de la demo (Álex Moreno, de
    **Running**, sin entrenador). La crea `demo:seed`; la captura de la guía de una
    sesión de carrera sale de su cuenta.
  - Marta Vidal deja además una invitación de cliente para Laura Martín (que no
    la acepta) y otra solo con código, para enseñar el enlace de invitación.
    Las capturas del panel del entrenador entran en `/admin` con la cuenta de
    Marta Vidal (y la de Diego Santos para la vista del asistente).
  - Staff: `admin@nutriforma.dev`. Las capturas del modo soporte entran en el
    panel de «Estudio Vidal» y salen, así que cada ejecución deja unas
    líneas en su **Actividad del staff**.

Este manual es distinto del **manual interno del panel de administración**, que
explica al equipo qué hace cada parte, vive dentro del propio panel (**Manuales**) y
no se edita desde estos ficheros. Cómo usarlo:
[Manual interno](staff/manual-interno.md).
