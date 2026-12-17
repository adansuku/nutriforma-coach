# NUTRI-073: Panel del entrenador en el backoffice `/admin` (acceso, navegación y clientes)

- **Área:** backend (backoffice ERB + Hotwire) · **Tipo de rama:** `feature`
- **Prioridad:** 🔴 crítica · **Depende de:** NUTRI-069, NUTRI-050
- **Épica:** [Plataforma del entrenador](epics/mvp4-plataforma-entrenador.md) · visión en `docs/11-plataforma-entrenador/vision.md`

## Problema

**Decisión del propietario (2026-12-17):** el entrenador, el centro y su equipo
gestionan a sus clientes desde la **web `/admin`**, y el deportista usa **la app**
para marcar entrenos y comidas, hacer el check-in y recibir avisos y mensajes.

NUTRI-050 construyó el panel del entrenador dentro de la app Expo (`/panel`,
grupo de rutas `(coach)`). Eso reparte la gestión entre dos sitios: el staff en
`/admin` y el entrenador en la app. Montar dietas y programas en un móvil no
tiene sentido; el trabajo del entrenador es de escritorio.

## Objetivo

Un solo sitio web, `/admin`, para el staff y para los entrenadores, con la
navegación según quién entra. Escritorio primero, y adaptado a móvil para las
tareas rápidas: ver cómo van los clientes, revisar check-ins y contestar mensajes.

## Alcance

### Dentro
- **Acceso.** La página de acceso de `/admin` (con el estilo y los textos de NUTRI-069)
  acepta dos tipos de cuenta:
  - las cuentas de staff (`Admin`);
  - los usuarios (`User`) con una membresía de `owner`, `coach` o `assistant` en alguna organización.

  La sesión va por cookie, con un scope de Warden propio, y no toca el JWT de la API.
  Un deportista sin membresía ve un mensaje que le dice que su sitio es la app.
- **Navegación según el rol.**
  - El staff ve el menú actual: catálogo global, usuarios, organizaciones y cola de la IA.
  - El entrenador ve Inicio, Clientes, Calendario, Biblioteca, Bloques, Mensajes, IA y Ajustes.
    Lo que aún no exista sale como «Próximamente».

  Las rutas del entrenador no chocan con las del staff. Por defecto van bajo `/admin/panel/…`, como decisión provisional.
  La organización activa es la primera membresía. Si el usuario está en varias, hay un selector sencillo en la barra.
- **Permisos.** Pundit por organización y rol, según la matriz de `vision.md`. Un recurso de otra organización devuelve 404.
- **Diseño adaptable.**
  - Desde 1024 px: barra lateral con textos.
  - Tablet: solo iconos.
  - Por debajo de 768 px: barra superior con menú desplegable.

  Inicio, clientes, check-ins y mensajes quedan cómodos en el móvil. Los editores
  pesados (NUTRI-051–053) funcionan en el móvil, pero están pensados para escritorio.
  Usa los tokens del backoffice (NUTRI-020), alineados con la paleta de la app, y
  microanimaciones que respetan `prefers-reduced-motion`.
- **Pantallas de NUTRI-050 portadas al backoffice.**
  - Inicio: alertas, check-ins por revisar y sesiones no hechas.
  - Clientes: buscar, invitar y ficha del cliente.
  - Ajustes de la organización: miembros e invitaciones, que solo cambia el owner. El assistant no invita.

  Reutiliza los service y query objects de NUTRI-043/044/050, sin llamar a la API por HTTP.
- **Interactividad con Hotwire** (Turbo Frames/Streams, Stimulus), que ya está en el `Gemfile`. No se añade un framework de JS.
- **Manual.** Se reescribe `docs/manual/entrenador/` con capturas del backoffice, en
  escritorio y móvil: `tools/screenshots` entra como entrenador en `/admin`.
- **Tests.** Request specs para el acceso, el menú por rol, los permisos (404 entre organizaciones) y cada pantalla. No hay specs con navegador en el backend: la interacción con JS se cubre con Playwright (`tools/screenshots`, y NUTRI-066).

### Fuera
- Borrar el panel de la app Expo: lo hace NUTRI-074, justo después.
- Editores de bloques y calendario (NUTRI-051–053), IA (NUTRI-055–058), mensajes (NUTRI-060).

## Criterios de aceptación
- Un entrenador entra en `/admin` con su cuenta de la app y ve su inicio, sus clientes y los ajustes; no ve nada del staff ni de otras organizaciones.
- El staff sigue viendo y usando el backoffice como antes.
- A 375 px de ancho, el inicio, la lista de clientes y la ficha se leen y se usan sin scroll horizontal.
- RSpec, RuboCop y Brakeman en verde; textos vía i18n (`es`).
- Manual del entrenador y capturas actualizados.
