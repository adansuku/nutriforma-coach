# NUTRI-111: App — navegación y estructura de pantallas

- **Área:** mobile · **Tipo de rama:** `feat`
- **Prioridad:** 🔴 alta · **Depende de:** NUTRI-110
- **Origen:** petición del propietario (2026-12-18): pasada de diseño y usabilidad de la app, puliendo el sistema visual claro v2.

## Problema

La app tiene 4 pestañas (Hoy · Check-in · Progreso · Perfil) y casi todo lo
añadido después cuelga de Perfil como pantalla oculta (`href: null` en
`mobile/src/app/(app)/_layout.tsx`): mensajes, avisos, «Tu entrenador»,
objetivo, lesiones, horario de comidas, preferencias de avisos y aviso legal.
El deportista que tiene un mensaje de su entrenador o un aviso nuevo no tiene
por qué encontrarlo en Perfil.

## Alcance

### Dentro
- Resolver los hallazgos de **navegación y estructura** de
  `docs/08-diseno/auditoria-app-2026-12.md` (NUTRI-110).
- Decidir y aplicar el acceso a lo que hoy está escondido, manteniendo 4
  pestañas (regla del sistema visual). Default propuesto, a confirmar con la
  auditoría:
  - en la cabecera de **Hoy**: acceso a **avisos** y a **mensajes**, con un
    contador de no leídos;
  - **Perfil** ordenado por secciones: «Mi plan» (objetivo, lesiones, horario
    de comidas, deporte), «Mi entrenador», «Avisos y privacidad» y «Cuenta»;
  - un aviso o un mensaje lleva directamente a la pantalla a la que se refiere.
- Cabecera con «atrás» y título coherentes en todas las pantallas secundarias.
  Pestaña activa correcta al entrar en una pantalla secundaria.
- Si las pantallas ocultas encajan mejor en un stack que como pestañas ocultas,
  moverlas sin romper los deep links (`/join/<código>`) ni la navegación atrás de
  NUTRI-105.
- Tests de Jest de la navegación y de los contadores. Capturas y capítulo del
  manual del cliente actualizados.

### Fuera
- Estilo de cada pantalla (NUTRI-112) y animaciones (NUTRI-113).
- Pantallas del entrenador: viven en `/admin`, nunca en `mobile/`.

## Criterios de aceptación
- Desde Hoy, un toque lleva a avisos y a mensajes, y se ve si hay algo sin leer.
- Perfil agrupa sus accesos por secciones con títulos.
- «Atrás» vuelve siempre a la pantalla anterior (web, gesto y botón de Android).
- Typecheck, lint, Jest y export web en verde; textos vía i18n (`es`).
