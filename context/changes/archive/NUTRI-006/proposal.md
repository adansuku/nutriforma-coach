# NUTRI-006: Lesiones en la app móvil

## Story
Como usuario de la app, quiero declarar y gestionar mis lesiones desde el
móvil, para que el plan de entreno generado excluya ejercicios de esa zona.

## Goal
El usuario puede añadir, ver y eliminar lesiones desde una pantalla propia,
sin salir de la app ni depender del admin.

## Context
El backend ya expone `/v1/profiles/injuries` (index/create/destroy) y el
motor de reglas (`Rules::InjuryZoneMap`, NUTRI-002) ya excluye ejercicios por
zona lesionada al generar plan. La app no usa nada de esto — NUTRI-001 dejó
lesiones explícitamente fuera del wizard. `mobile/src/api/injuries.ts` solo
tiene `createInjury` (añadido de paso en NUTRI-008), sin listar ni eliminar.

## Scope
### In scope
- `mobile/src/api/injuries.ts`: añadir `listInjuries()` y `deleteInjury(id)`
  (`createInjury` ya existe).
- Nueva ruta `/(app)/injuries`: listar lesiones activas, formulario de alta
  (zona + nota opcional), eliminar una lesión.
- Botón "Lesiones" desde `/(app)/profile.tsx` hacia la nueva ruta (mismo
  patrón que "Editar perfil").
- Selector de zona cerrado (chips, `OptionGroup`) con las 10 zonas de
  `Rules::InjuryZoneMap` (rodilla, tobillo, cadera, isquiotibial, hombro,
  muñeca, codo, lumbar, espalda, cuello).
- Aviso tras guardar/eliminar: el cambio se aplicará en la próxima
  generación de plan (sin regenerar automáticamente).
- Tests de la pantalla (patrón `progress-screen.test.tsx`) y de la capa API
  (patrón `measurements.test.ts`).

### Out of scope
- Paso opcional de lesiones en el wizard de onboarding — el ticket original
  lo incluía, pero se recorta aquí: el wizard (NUTRI-001) tiene su propio
  flujo cerrado y añadir un paso ahí amplía el riesgo de este ticket sin
  necesidad. Queda como candidato a ticket aparte si se decide más adelante.
- Lógica de exclusión de ejercicios por lesión — ya implementada en backend
  (NUTRI-002), no se toca.
- Regeneración automática del plan al cambiar lesiones.
- Texto libre para `area` sin restricción — el contrato de API lo permite,
  pero la UI restringe a las zonas conocidas para evitar el caso silencioso
  de una lesión que no excluye nada.

## Closed decisions
- Selector de zona cerrado (chips `OptionGroup`) en vez de texto libre —
  evita declarar una lesión que el motor de reglas no reconoce y no excluye
  nada, sin que el usuario lo sepa.
- Pantalla propia `/(app)/injuries`, no inline en `profile.tsx` — mantiene
  el perfil como resumen, sigue el patrón ya usado por `edit-profile`.
- Onboarding fuera de alcance de este ticket (ver Out of scope).
- Sin regeneración automática de plan; solo aviso de que se aplicará en la
  siguiente generación — coincide con el criterio de aceptación original
  ("o avisar de que se aplicará en el siguiente").
- Duplicados de zona permitidos (el modelo `Injury` no impone unicidad;
  casos legítimos como rodilla izq./der. con notas distintas).
- Estados de carga/vacío/error: mismo patrón que `progress.tsx` (spinner,
  tarjeta de estado vacío, error genérico sin limpiar el formulario).

## Expected behavior
- Normal: el usuario abre `/(app)/injuries`, ve su lista de lesiones (si
  hay), añade una nueva eligiendo zona + nota opcional, o elimina una
  existente. Tras guardar/eliminar, se refresca la lista desde el servidor
  y se muestra el aviso de aplicación en la siguiente generación de plan.
- Edge cases: lista vacía → estado vacío con CTA a añadir la primera; dos
  lesiones con la misma zona → ambas se listan sin conflicto; eliminar
  mientras se está guardando otra → deshabilitar acciones concurrentes.
- Failure: fallo de red al listar → mensaje de error, sin bloquear el resto
  de la app; fallo al guardar/eliminar → mensaje de error genérico, el
  formulario no se limpia (se puede reintentar).

## Expected output
Pantalla `/(app)/injuries` funcional, navegable desde Perfil, con capa API
completa (`listInjuries`, `createInjury`, `deleteInjury`) y tests cubriendo
ambas capas.

## Success criteria
- Se puede añadir y eliminar una lesión desde `/(app)/injuries`, persistida
  en backend (verificable con `GET /v1/profiles/injuries`).
- La zona elegida en el selector coincide 1:1 con las claves de
  `Rules::InjuryZoneMap::ZONES`.
- El plan de entreno generado después de declarar una lesión no incluye
  ejercicios de esa zona (verificación manual end-to-end, la lógica ya
  existe en backend).
- `npm test`, `npm run typecheck`, `npm run lint` en verde.

## Architectural impact
- Affected services: mobile (`context/services/mobile.md`)
- Referenced decisions: `navigation-gate-fail-open.md` (la ruta cae bajo el
  gate de `(app)/`), `clinical-logic-single-source-of-truth.md` (no aplica
  contenido clínico nuevo aquí, solo se referencia por si el aviso post-
  guardado se considera derivado clínicamente — no lo es, es puramente
  informativo sobre el ciclo de generación de plan)
- Requires a new decision?: no

## Verification without automated tests
### Manual flow
1. Abrir la app, ir a Perfil → botón "Lesiones".
2. Con lista vacía, ver el estado vacío con CTA.
3. Añadir una lesión (p. ej. zona "rodilla", nota "molestia leve").
4. Verificar que aparece en la lista tras guardar.
5. Eliminarla y verificar que desaparece de la lista.
6. Añadir una lesión de nuevo y generar un plan de entreno
   (`POST /training-plans/generar`); confirmar que no incluye ejercicios
   con `muscle_group: legs`.

### What to check
- Logs: `bin/dev logs -f web` sin errores 500 al crear/listar/eliminar.
- DB: `Injury.where(profile: profile)` refleja el estado esperado tras cada
  acción.
- API/UI: `GET /v1/profiles/injuries` devuelve el array actualizado; la UI
  no muestra duplicados ni entradas fantasma tras eliminar.

## Risks
- Selector cerrado no cubre zonas reales del usuario (p. ej. "espinilla"):
  aceptado — el `note` libre permite detalle adicional, y el mapa de zonas
  es provisional (pendiente de validación por el socio experto, igual que
  el resto del motor de reglas).
- Divergencia futura entre las zonas hardcodeadas en la UI y
  `Rules::InjuryZoneMap::ZONES` si el backend cambia la lista: mitigar
  documentándolo como acoplamiento conocido (no hay endpoint que exponga
  las zonas válidas hoy).
