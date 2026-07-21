# NUTRI-005: Políticas Pundit reales

- **Área:** backend · **Tipo de rama:** `feature`
- **Prioridad:** 🟠 media (seguridad)

## Problema

Pundit está **instalado pero no usado**. `ApplicationController` hace
`include Pundit::Authorization` y captura `Pundit::NotAuthorizedError`, pero
`find app -name "*policy*"` no devuelve **ni un solo fichero**: no existe
`app/policies/`. Ninguna acción llama a `authorize`.

Hoy la autorización depende de que cada controlador consulte por el usuario
actual (`@user.checkins`, etc.). Funciona, pero:
- no hay una capa explícita que audite quién puede qué,
- `ADMIN.role` (`superadmin`/`operador`) no restringe nada en el backoffice,
- `USER.subscription` (`free`/`pro`/`elite`) no limita ninguna funcionalidad.

`docs/09-implementacion/plan-arranque.md` § Fase 1 pedía "políticas Pundit base".

## Objetivo

Autorización explícita y testeada en API y admin, con `role` y `subscription`
como base.

## Alcance

### Dentro
- `ApplicationPolicy` + políticas por recurso (profile, plan, checkin, catálogos…).
- `authorize` en las acciones de la API que tocan datos del usuario.
- Backoffice: `superadmin` vs `operador` (p. ej. solo superadmin cambia suscripciones).
- `verify_authorized` en los controladores donde aplique, para que olvidarse
  de autorizar sea un fallo ruidoso y no un agujero silencioso.
- Specs de request para los casos denegados (403), no solo los permitidos.

### Fuera
- Rol `entrenador` (MVP 4).
- Gating de funcionalidad por `subscription` a nivel producto — decidir antes
  qué es free vs pro vs elite (ver NUTRI-010).

## Criterios de aceptación
- Un usuario no puede leer ni modificar recursos de otro (test que lo demuestre).
- Un `operador` no puede ejecutar acciones reservadas a `superadmin`.
- Existe `app/policies/` con cobertura de test.

## Referencias
- `app/controllers/application_controller.rb:4,9`
