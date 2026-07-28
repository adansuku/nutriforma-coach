<!-- Keep this spec ≤ 60 lines. Bullets and tables, not prose. It's loaded on every nova-build turn. -->
# NUTRI-005: Políticas Pundit reales

## Story
Como responsable de seguridad del producto, quiero autorización explícita y auditable en API y admin, para que "quién puede qué" no dependa solo de que cada controlador recuerde scopear por `current_user`.

## Goal
`app/policies/` con `ApplicationPolicy` + políticas por recurso, `authorize`/`verify_authorized` en los controladores relevantes, `role` (`superadmin`/`operator`) restringiendo al menos una acción real del backoffice, specs de request para los casos denegados.

## Context
Pundit instalado, cero políticas (`rails g pundit:install` nunca corrido). Cada recurso user-owned de la API v1 ya está scopeado manualmente (`current_user.checkins`, joins explícitos) — funciona, pero sin capa auditable. `Backoffice::BaseController` hereda de `WebController`, no de `ApplicationController`: no tiene el `rescue_from Pundit::NotAuthorizedError` hoy. `Admin#superadmin?` existe pero no se llama en ningún sitio. Valor real de `role`: `"operator"` (inglés), no `"operador"`.

## Scope
### In scope
- `ApplicationPolicy` (patrón estándar Pundit: `user`, `record`, `scope`) + políticas para: `Profile`, `Injury`, `Checkin`, `Measurement`, `TrainingPlan`, `NutritionPlan`, `Substitution`, `Adjustment`, `SessionExercise` (substitute), `Meal` (substitute) — todas con la misma regla base: `record.user_id == user.id` (o vía `profile`/`checkin`/plan según el recurso).
- `authorize` añadido en los controladores v1 de esos recursos, **manteniendo el scope manual existente como primera línea** (`current_user.checkins.find(id)`) — un ID ajeno sigue sin existir en ese scope → sigue dando 404. `authorize` es una segunda capa explícita y auditable, no un reemplazo del scope. Ningún test existente cambia de código de estado.
- Catálogos de solo lectura (`Exercise`, `Recipe` en v1): `Pundit.policy_scope` o política simple que permite `index`/`show` a cualquier usuario autenticado — formalidad, sin cambio de comportamiento.
- `Backoffice::BaseController`: añadir `include Pundit::Authorization` + `rescue_from Pundit::NotAuthorizedError` (con redirect+flash, patrón web, no JSON) — hoy no existe esa capa ahí.
- `AdminPolicy` con distinción `superadmin`/`operator`: **`Backoffice::UsersController#subscription` pasa a requerir `superadmin`** (cambiar la suscripción de un usuario es una acción de facturación, con más peso que ver/dar soporte). `operator` sigue pudiendo ver usuarios y gestionar catálogos sin restricción nueva.
- `verify_authorized` (`after_action`) en los controladores v1 tocados por este ticket, para que olvidarse de `authorize` en una acción nueva sea un fallo ruidoso (`Pundit::AuthorizationNotPerformedError`), no un agujero silencioso. No se aplica retroactivamente a controladores fuera de scope (auth, catálogos de solo lectura sin toque).
- Specs de request nuevos: cross-user denial (patrón `user_a`/`user_b`, no solo el factory default) para al menos 3-4 recursos representativos (checkins, measurements, session-exercises substitute, meals substitute); `operator` vs `superadmin` en `Backoffice::UsersController#subscription`.

### Out of scope
- Gating de funcionalidad por `User.subscription` (free/pro/elite) a nivel producto — decisión de negocio pendiente, NUTRI-010.
- Rol `entrenador` (MVP 4).
- `Backoffice::AdminsController` (gestión de cuentas Admin) — no existe hoy, no hay controlador al que enganchar la política "solo superadmin gestiona Admins"; se deja para cuando ese controlador se construya.
- Restringir CRUD de catálogo (`Exercise`/`Recipe`/`Food` en backoffice) por rol — sin restricción documentada explícita, no se inventa una ahora.
- Cambiar el código de estado de ningún endpoint existente (404 se mantiene donde ya era 404).

## Closed decisions
- **404 se mantiene, no se migra a 403** en accesos cross-user: el scope manual (`current_user.x.find`) sigue siendo la primera barrera; Pundit se añade como capa explícita encima, no como sustituto. Cero cambios de comportamiento observable en la API existente.
- **Acción superadmin-only elegida: `Backoffice::UsersController#subscription`** — ya existe el controlador/acción, es la más defendible como "más restringida que soporte" (dinero/facturación), y satisface el criterio de aceptación sin inventar infraestructura nueva.
- `role` en las políticas se compara contra el valor real `"operator"` (no `"operador"`).

## Expected behavior
- Normal: un usuario autenticado accede a sus propios recursos exactamente igual que hoy (sin cambio observable).
- Edge: un usuario intenta acceder al recurso de otro → sigue 404 (scope manual lo previene antes de llegar a `authorize`).
- Edge: un `operator` intenta cambiar la `subscription` de un usuario → 403 con el mensaje i18n existente (`errors.not_authorized`), vía backoffice (redirect+flash).
- Failure: una acción nueva en un controlador con `verify_authorized` que olvide llamar `authorize` → `Pundit::AuthorizationNotPerformedError` en desarrollo/test (falla ruidoso, no en silencio).

## Expected output
`app/policies/` poblado y testeado; `authorize`/`verify_authorized` en los controladores v1 relevantes; `Backoffice::BaseController` con manejo de Pundit; una acción real restringida por rol; specs de denegación nuevos.

## Success criteria
- Un usuario no puede leer ni modificar recursos de otro (test que lo demuestre, con dos usuarios nombrados, no solo el factory default).
- Un `operator` no puede ejecutar `Backoffice::UsersController#subscription` (reservada a `superadmin`).
- Existe `app/policies/` con cobertura de test (policy specs + request specs de los casos denegados).

## Architectural impact
- Affected services: backend.
- Referenced decisions: none.
- Requires a new decision?: no.

## Verification without automated tests
### Manual flow
1. Login como usuario A, intentar `GET /v1/checkins` de un recurso de usuario B por ID → 404 (igual que hoy).
2. Login admin `operator`, `PATCH /admin/users/:id/subscription` → 403 con flash de error.
3. Login admin `superadmin`, mismo endpoint → funciona igual que hoy.
### What to check
- Ningún test existente cambia de expectativa (los que ya pasaban antes, siguen pasando con el mismo código de estado).
- `verify_authorized` no rompe ninguna acción existente por olvido — correr la suite completa tras cada controlador tocado.

## Risks
- Añadir `verify_authorized` puede romper una acción que se me pase por alto añadir `authorize` — mitigado corriendo la suite completa (que debe fallar ruidosamente ahí, no en producción) tras cada controlador.
- `Backoffice::BaseController` no tenía manejo de Pundit — verificar que el `rescue_from` ahí no interfiera con el flujo de sesión/redirect existente (`require_admin!`).
