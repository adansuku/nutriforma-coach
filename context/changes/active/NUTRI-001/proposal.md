<!-- Keep this spec ≤ 60 lines. Bullets and tables, not prose. It's loaded on every nova-build turn. -->
# NUTRI-001: Onboarding / formulario inicial (app móvil)

## Story
Como usuario recién registrado, quiero rellenar mi perfil en un formulario guiado, para recibir de inmediato un plan de entreno y nutrición hecho a mi medida.

## Goal
Que un usuario nuevo pase de "sin perfil" a "con plan generado" sin fricción, dentro de la app móvil.

## Context
Hoy el registro/login funciona, pero un usuario nuevo llega a la pantalla Plan sin perfil y no puede generar nada. Falta el formulario inicial (`PROFILE`) que alimenta el motor de reglas.

## Scope
### In scope
- Wizard de onboarding por pasos en `mobile/` con barra de progreso.
- Guardar perfil vía `POST /v1/profiles`; editar vía `PUT /v1/profiles/me` desde Perfil (reutiliza el mismo formulario).
- Redirección automática: sin perfil (`GET /v1/profiles/me` → 404) → onboarding antes de las tabs.
- Al terminar: auto-generar plan de entreno + nutrición y llevar a Plan.

### Out of scope
- Lesiones (`INJURY`) — ticket aparte.
- Cambios en el backend (los endpoints ya existen).

## Closed decisions
- Forma: wizard por pasos (datos físicos → objetivo/deporte/nivel → disponibilidad/material → nutrición opcional).
- Obligatorios: age, sex, weight, height, goal, sport, level, days_per_week, session_minutes, equipment. Opcionales: body_fat_pct, diet_prefs, allergies.
- Navegación: redirección automática sin poder saltar el onboarding.
- Tras guardar: auto-generar plan (`POST /training-plans/generate` + `/nutrition-plans/generate`), luego ir a Plan.
- Perfil editable después desde la pestaña Perfil.

## Expected behavior
- Normal: usuario completa los pasos → perfil guardado → plan generado → aterriza en Plan con su plan.
- Edge: campos opcionales vacíos se omiten; validación de enums en cliente antes de enviar.
- Failure: error de red o 422 → mensaje claro, permite reintentar sin perder lo introducido.

## Expected output
Perfil persistido en backend + plan de entreno y nutrición generados + usuario en la pestaña Plan.

## Success criteria
- Un usuario nuevo, tras registrarse, es llevado al onboarding y no puede acceder a las tabs sin perfil.
- Al completar el wizard, existe un `PROFILE` para ese usuario y un `TRAINING_PLAN` + `NUTRITION_PLAN`.
- Desde Perfil se puede reabrir el formulario y actualizar (`PUT`), reflejado en la siguiente generación.

## Architectural impact
- Affected services: mobile.
- Referenced decisions: contrato API (`docs/03-api`), diseño/UX (`docs/08-diseno`).
- Requires a new decision?: no

## Verification without automated tests
### Manual flow
1. Registrarse con un email nuevo en la app (Expo web, backend en Docker).
2. Confirmar que se llega al onboarding automáticamente (no a las tabs).
3. Completar el wizard con datos válidos y enviar.
4. Confirmar que aterriza en Plan con un plan generado.
5. Ir a Perfil → editar un campo → guardar → regenerar plan y ver el cambio.

### What to check
- API: `GET /v1/profiles/me` devuelve el perfil; `GET /v1/training-plans` y `/nutrition-plans` no vacíos.
- DB: existe `profiles` para el user; `training_plans`/`nutrition_plans` con `week=1`.
- UI: barra de progreso avanza; validación de enums; estados de carga/error.

## Risks
- Auto-generar plu­ral llamadas puede tardar: mostrar estado de carga claro tras "Finalizar".
- Enums desalineados cliente/servidor: derivar las opciones del contrato para no divergir.
