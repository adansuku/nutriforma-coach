# Plan + tasks: NUTRI-075

## Strategy
Introducir un actor de panel (`User` o `SupportActor`) y un autor (`User` o nil) en `Backoffice::Panel::BaseController`, con el modo soporte guardado en la sesión del `Admin`. Las policies piden el rol al actor. Auditoría genérica en un `after_action`. Después, UI (barra, ficha de organización) y, al final, tests de aceptación y manual.

## Files to touch
- `backend/app/policies/organization_scoped_policy.rb`, `coach_client_policy.rb` (+ otros scopes con `user.memberships`): rol vía `role_in` / `organization_roles`.
- `backend/app/models/user.rb`: `role_in`, `organization_roles`, `support?` false.
- `backend/app/models/invitation.rb`, `invitation_serializer.rb`: `invited_by` opcional.
- `backend/app/services/invite_client.rb`: `invited_by` nil + `inviter_role:`.
- `backend/app/controllers/backoffice/panel/*`: `panel_actor`/`panel_author`, modo soporte, auditoría.
- `backend/app/controllers/backoffice/organizations_controller.rb`, `admins/sessions_controller.rb`, `config/routes.rb`.
- `backend/app/views/layouts/backoffice*`, `backoffice/panel/**`, `backoffice/organizations/*`; `config/locales/*`.
- `docs/02-datos/esquema-bd.md`, `docs/11-plataforma-entrenador/vision.md`, `docs/manual/staff/`, `tools/screenshots/`.

## New files
- `backend/db/migrate/*_create_support_events.rb`, `*_allow_null_invitations_invited_by.rb`
- `backend/app/models/support_event.rb`, `backend/app/models/support_actor.rb`
- `backend/app/controllers/backoffice/support_sessions_controller.rb`, `backend/app/controllers/backoffice/panel/support_sessions_controller.rb`
- `backend/app/views/layouts/backoffice/_support_bar.html.erb`
- specs de request/model/policy correspondientes.

## Safety net
- Reversibility: migraciones reversibles; sin la clave de sesión el panel se comporta como hoy.
- What can break: pantallas del panel que llamen a `current_coach`/`current_membership`.
- Rollback plan: revertir el PR y `db:rollback` de las dos migraciones (sin datos que perder salvo eventos). Ojo: deshacer `allow_null_invitations_invited_by` falla si ya hay invitaciones enviadas por el staff (`invited_by_id` nulo); habría que resolverlas antes.

## Characterization tests (or verification)
- [x] Specs actuales del panel en verde antes de tocar (suite completa en master).
- [x] Staff sin modo en `/admin/panel` → `/admin` (spec existente).

## Tasks (15–60 min)
- [x] 1. Migraciones + `SupportEvent` + `Invitation` opcional + specs de modelo — backend
- [x] 2. `SupportActor`, `User#role_in`/`organization_roles`, policies y scopes + specs de policy — backend
- [x] 3. Entrar/salir, modo soporte en `Panel::BaseController` (`support_mode?`, `panel_actor`, `panel_author`, `current_role`), auditoría `after_action`, exit al cerrar sesión — backend
- [x] 4. Adaptar controladores/helpers/vistas del panel (biblioteca, bloques, pickers, clientes + `InviteClient`, ajustes, invitaciones, organización, favoritos 403) — backend
- [x] 5. UI: barra de soporte, cuenta del staff en el menú, selector oculto, «Abrir panel» y eventos en Organizaciones, selector de entrenador al invitar, i18n — ui
- [x] 6. Auditoría de tests contra criterios de aceptación y gates — tests
- [x] 7. Docs: manual del staff con capturas, visión, esquema BD — docs
