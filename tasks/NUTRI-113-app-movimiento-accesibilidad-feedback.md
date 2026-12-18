# NUTRI-113: App — microanimaciones, accesibilidad y feedback

- **Área:** mobile · **Tipo de rama:** `feat`
- **Prioridad:** 🟠 media · **Depende de:** NUTRI-112
- **Origen:** petición del propietario (2026-12-18): pasada de diseño y usabilidad de la app, puliendo el sistema visual claro v2.

## Problema

El principio de producto pide una app moderna, sencilla y con microanimaciones
donde aporten, accesible para todas las edades (`CLAUDE.md` §Diseño y UX,
`docs/08-diseno/diseno-y-ux.md` §Accesibilidad para todas las edades). Hoy el
movimiento y el feedback son desiguales entre pantallas.

## Alcance

### Dentro
- Resolver los hallazgos de **movimiento, accesibilidad y feedback** de
  `docs/08-diseno/auditoria-app-2026-12.md` (NUTRI-110).
- **Feedback:** respuesta visible al pulsar (estado presionado), al guardar
  (confirmación breve), al marcar algo como hecho (un pequeño momento de logro
  en Hoy y en la racha) y al fallar. Confirmación antes de acciones
  destructivas o difíciles de deshacer.
- **Microanimaciones** de 150–250 ms con un helper común (aparición de
  tarjetas, cambio de día, progreso que se llena, paso siguiente en los
  flujos). Todas respetan *Reduce Motion* / `prefers-reduced-motion`. Háptica
  ligera en el teléfono si Expo SDK 57 la ofrece, nunca obligatoria.
- **Accesibilidad:** objetivos táctiles ≥ 44–48 px, `accessibilityLabel` y rol
  en cada control, orden de lectura lógico, contraste AA, la app sigue usable
  con el texto grande del sistema, foco visible y teclado en la web.
- Tests de Jest de los componentes tocados (incluido que no animan con *Reduce
  Motion*). Capturas y manual al día.

### Fuera
- Navegación (NUTRI-111) y estilo (NUTRI-112).
- Notificaciones push (NUTRI-038, aparcado).

## Criterios de aceptación
- Ninguna animación se ejecuta con *Reduce Motion* activo.
- Todos los controles tienen etiqueta accesible y miden al menos 44 px.
- Marcar un entreno o una comida como hecho da feedback visible en Hoy.
- Typecheck, lint, Jest y export web en verde; textos vía i18n (`es`).
