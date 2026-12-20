# NUTRI-112: App — coherencia visual y estados de todas las pantallas

## Story
Como deportista, quiero que todas las pantallas de la app se vean y se comporten igual (mismas piezas, mismos márgenes, estados de carga, vacío, error y sin conexión cuidados), para entender siempre qué pasa y qué puedo hacer.

## Goal
Cerrar los 44 hallazgos 🔴/🟠 asignados a 112 en `docs/08-diseno/auditoria-app-2026-12.md` y los 🟡 que caigan de paso; los 🟡 que queden, anotados en la auditoría.

## Context
Las pantallas usan estilos sueltos; un fallo de la API se pinta como «no hay datos» (B1, C1, C12, B16, B36, B38, B47); no hay esqueletos ni tiempo límite (T9, T10). NUTRI-118 (mismo fallo funcional, «antes de 112») sigue pendiente: este ticket lo absorbe.

## Scope
### In scope
- Tokens nuevos en `constants/theme.ts`: `Spacing.screen` (20), `Type.step` (instrucciones), color `missed` (no cumplido, distinto de `danger`), `Type.badge` (14, solo globos).
- `api/client.ts`: tiempo límite 20 s (AbortController) y error tipado `offline` / `timeout` / `server` / `http`; `common.*` con textos que dicen qué hacer.
- Componentes nuevos en `components/ui/` con test: `ErrorState` (variante sin conexión), `EmptyState`, `Skeleton`, `InlineNotice`, `Tag`, `Checkbox`, `MetricTile`, `SettingsSection`+`SettingRow`, `ConfirmBlock`, `IconButton` con contador, `EffortScale`, `MessageBubble`, `BrandMark`; `Button` variante `danger`; hook `useResource` (carga/ok/error/reintentar).
- Cada pantalla con datos: esqueleto, vacío, error + Reintentar, sin conexión. Nunca «Generar»/«Crear» ante un error.
- Hallazgos por pantalla (acceso, Hoy, entreno, ejercicio, comidas, receta, check-in, progreso, avisos, mensajes, perfil y ajustes, multideporte, T6, T9–T11).
- NUTRI-118 completo (incluida la recarga de Lesiones que no debe parecer fallo al guardar).
- Docs: `docs/08-diseno/` (componentes nuevos), auditoría marcada, capturas y manual del cliente.
### Out of scope
- Dirección visual nueva, tema oscuro, navegación (111), animaciones/accesibilidad (113: T1–T5, T7, A8, A9, C2…).
- Agregados de backend para métricas por deporte (carga, desnivel, partidos): ticket nuevo NUTRI-119.

## Closed decisions
- 118 se absorbe aquí: los mismos hallazgos están asignados a 112 y el ticket pide estados de error; se marca hecho con este PR.
- Pauta en lenguaje llano (B23, B49–B51): la app traduce por `key` de `PrescriptionItem` con un mapa i18n `prescription.<key>` (valor + unidad); si la clave no está, usa `label: value` del backend. Sin cambio de API.
- Tipos de sesión (B53): los 18 de `Sport::SESSION_TYPES` en `session.*`; desconocido → «Entreno».
- B20: completar una sesión no marca sus ejercicios en el backend; la app muestra «Sesión completada» en vez de «0 de N» y no ofrece «Ahora» (B19) en sesiones cerradas.
- Casilla de hecho a la derecha en entreno y comidas (B39).
- Objetivo con fecha (A45/B48): pruebas de correr solo para running/trail; el resto ve «Otra prueba o competición».
- C18: Progreso destaca la cifra disponible por deporte (sesiones hechas con el nombre del deporte) además del peso; las métricas propias quedan para NUTRI-119 (🟡 parcial, anotado).
- Destructivo siempre con `ConfirmBlock` y `Button` `danger` (A44, A55).

## Expected behavior
- Normal: pantallas con los componentes base y tokens; sin hex ni tamaños sueltos en `app/`.
- Edge cases: 404 → vacío/«no existe»; lista vacía → `EmptyState` con acción si aplica.
- Failure: 5xx/timeout → `ErrorState` «Inténtalo dentro de un rato» + Reintentar; sin red → variante «Comprueba tu conexión».

## Success criteria
- `grep` en el diff de `mobile/src/app` sin `#hex`, `fontSize:` ni radios sueltos.
- Capturas `cliente-estado-{carga,error,sin-conexion}-*` muestran esqueleto, error y sin conexión distintos.
- Typecheck, lint, Jest y export web en verde; textos en `es.ts`.

## Architectural impact
- Affected services: mobile
- Referenced decisions: `app-back-via-tab-history`
- Requires a new decision?: maybe (error tipado del cliente)

## Verification without automated tests
### Manual flow
1. `tools/screenshots/run.sh` con `api: error|loading|offline` y revisar `cliente-estado-*`.
### What to check
- API/UI: Hoy con 500 no ofrece «Generar mi plan»; Progreso no ofrece «Crear objetivo».

## Risks
- Muchas pantallas a la vez: agentes con ficheros disjuntos; `es.ts` compartido solo con Edit por namespace.
