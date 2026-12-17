# NUTRI-074: Borrar de la app el panel del entrenador (sin código muerto)

- **Área:** mobile + backend · **Tipo de rama:** `refactor`
- **Prioridad:** 🔴 crítica · **Depende de:** NUTRI-073
- **Épica:** [Plataforma del entrenador](epics/mvp4-plataforma-entrenador.md) · visión en `docs/11-plataforma-entrenador/vision.md`

## Problema

**Decisión del propietario (2026-12-17):** el entrenador trabaja en la web
`/admin` (NUTRI-073) y la app es solo del deportista. Lo que NUTRI-050 construyó
para el entrenador dentro de la app Expo se queda sin uso. El propietario pidió
expresamente que **no quede código muerto** en la app.

## Alcance

### Dentro
- **Borrar de `mobile/`** todo lo que solo usaba el panel del entrenador:
  - `src/app/(coach)/` entero (rutas `/panel/…`);
  - `src/features/coach-panel/` entero, con sus tests;
  - el enrutado por rol hacia `/panel` en `src/app/_layout.tsx`, `src/app/index.tsx`,
    `src/app/(app)/_layout.tsx` y `src/auth/context.tsx`, y sus tests;
  - funciones del cliente de API, tipos y claves de i18n que solo usaba el panel.

  Para decidir qué cae, busca los usos con `grep` y deja limpios `typecheck` y `lint`.
- **Se queda (lado del deportista):** la pantalla «Tu entrenador» (`src/app/(app)/coach.tsx`,
  `src/features/coach/`), aceptar invitaciones (`src/app/join/[code].tsx`) y todo lo que use el deportista.
- **Una cuenta de entrenador que abre la app** ve una pantalla sencilla: «Tu panel de
  entrenador está en la web», con un enlace a `/admin` y un botón para cerrar sesión. Ni el
  formulario inicial ni el plan del deportista.
- **Backend:** los endpoints de la API que **solo** consumía el panel de la app (p. ej. el
  resumen del inicio del entrenador, `03-api/contrato-api.md` §14) se borran si ya no tienen
  consumidor. Los service y query objects que usa el backoffice se quedan. Contrato de API
  actualizado. Sin cambios en la BD.
- **Docs:**
  - `vision.md` deja de describir el panel en Expo y pasa a describir el panel en `/admin`;
  - `docs/manual/` sin capturas ni capítulos del panel en la app;
  - `tools/screenshots/screens.json` sin las pantallas `/panel`.
- `context/` (servicios y decisiones) sin referencias al panel Expo como algo vigente.

### Fuera
- Cualquier cambio en lo que ve el deportista.

## Criterios de aceptación
- `grep -rn "coach-panel\|(coach)\|/panel" mobile/src` no encuentra nada, salvo el texto del enlace al panel web.
- Un deportista (con y sin entrenador) usa la app igual que antes; un entrenador ve la pantalla con el enlace a la web.
- `npm run typecheck`, `npm run lint`, `npm run test:ci` y `npx expo export --platform web` en verde, sin exports ni ficheros sin uso del panel.
- RSpec, RuboCop y Brakeman en verde si se tocó el backend; contrato de API actualizado.
