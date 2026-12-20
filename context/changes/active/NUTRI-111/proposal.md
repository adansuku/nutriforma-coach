# NUTRI-111: App — navegación y estructura de pantallas

## Story
Como deportista, quiero llegar a mensajes, avisos y ajustes sin buscar en Perfil, y que «atrás» y la pestaña marcada me digan siempre dónde estoy.

## Goal
Resolver los 25 hallazgos `111` de `docs/08-diseno/auditoria-app-2026-12.md` sin cambiar el estilo de cada pantalla (112) ni las animaciones (113).

## Scope
### In scope
- Shell: zona segura arriba y cabecera común (A2, T8, A3, C23, A7, C19, C7), pestaña padre marcada (A1, B17).
- Perfil por secciones y accesos (A6, A32, A51, A59), Avisos (C26), destinos de avisos (`coach_comment`).
- Hoy y detalles: B5, B7, B10, B18, B21, B42, B54. Check-in: C6, C8. Acceso: A15, A20.
- Tests Jest de navegación, pestaña activa, contadores y Perfil. Capturas + manual del cliente.
### Out of scope
- Estilo, tokens, margen lateral 20 px (A4/T11), texto en los iconos de Hoy (B9), estados de error/carga (112, NUTRI-118). Animaciones (113). Backend: sin cambios.

## Closed decisions
- **Sin stack**: las secundarias siguen como pestañas ocultas con `backBehavior="history"` (decisión `app-back-via-tab-history`); no se mueven rutas ni URLs → deep links `/join/<código>` intactos.
- **Pestaña padre** (mapa fijo en `tab-bar.tsx`): `edit-profile, injuries, goal, meal-times, coach, notification-preferences, legal, privacy` → Perfil; `messages, notices, training/[id], nutrition/[id], exercise/[id], recipe/[id]` → Hoy. Los detalles se declaran en `(app)/_layout.tsx` con `href: null`.
- **`ScreenHeader`** pinta la zona segura superior (contexto de safe-area; 0 sin proveedor), va fuera del `ScrollView` y tiene su propio margen lateral `Spacing.three`. Nueva prop `showBack` (default `true`): las 4 pestañas raíz usan `showBack={false}` (Check-in y Progreso pierden/no tienen flecha; Perfil usa la misma cabecera). Hoy conserva su saludo pero con la zona segura (sin `paddingTop: 60`). Carga y error también llevan cabecera.
- **Perfil**: «Mi plan» (Datos y deporte, Objetivo, Lesiones, Horario de comidas) · «Mi entrenador» (Tu entrenador; Mensajes solo con entrenador) · «Avisos y privacidad» (Avisos, Preferencias de avisos, Aviso legal, Privacidad y datos) · «Cuenta» (Cerrar sesión). Sin contadores en Perfil (no llama a la API).
- «Tu entrenador» con entrenador: acción «Escribir a tu entrenador» → Mensajes (A59).
- Avisos: «Preferencias» como icono con etiqueta en el hueco `right` de la cabecera; «Marcar todo como leído» una sola fila. Fallback de Preferencias y Privacidad → Perfil.
- `coach_comment` → `/checkin` (allí se ve la revisión).
- Hoy: la tarjeta Calorías muestra «Ver comidas ›»; la foto del entreno abre la sesión; las filas de «Tu día» se pueden pulsar (entreno → sesión, comida → comidas de ese día). Con dos sesiones el título de cada tarjeta es el de la sesión (B10 parcial, 🟡).
- B54: en descanso, la tarjeta ofrece «Ver próximo entreno» (siguiente sesión de la semana); en el detalle de entreno, selector de sesiones de la semana (día + tipo), como el de comidas.
- B18: título «Entreno de hoy» solo si la sesión es de hoy; si no, «Entreno del <día> <n>». B42: «Comidas de la semana».
- B21: con la sesión completada, aviso, «¿Cómo ha ido?» y «Desmarcar» van en el flujo, arriba; el pie fijo solo lleva la acción principal pendiente.
- C6: el resultado del check-in tiene «Volver a Hoy». C8: la revisión del entrenador va debajo de la pregunta 1 (tras los botones), no encima.
- A15: «atrás» en Acceso (fallback `/welcome`). A20: «Volver a iniciar sesión» siempre visible en Nueva contraseña.

## Expected behavior
- Normal: Hoy → 1 toque a Avisos/Mensajes con contador; Perfil → 1 toque a cada ajuste; pestaña padre marcada en toda secundaria.
- Edge: sin entrenador no hay fila Mensajes ni botón; abrir por URL sin historial → fallback del padre.
- Failure: estados de error/carga de secundarias mantienen cabecera con «atrás».

## Success criteria
- ACs del ticket; typecheck, lint, Jest y export web en verde; textos en `es`.

## Architectural impact
- Affected services: mobile. Referenced decisions: `app-back-via-tab-history`, gotcha `expo-router-custom-tabbar-hidden-routes`. New decision?: no.

## Verification without automated tests
1. `npx expo start --web`; Hoy → campana → Avisos → atrás; Perfil → cada fila → atrás; recargar `/privacy` → atrás → Perfil.
- UI: pestaña marcada, título a la misma altura en todas las secundarias. Sin dispositivo: sin verificación visual en teléfono.

## Risks
- `ScreenHeader` fuera del scroll cambia la maquetación de ~15 pantallas: capturas regeneradas y revisadas.
