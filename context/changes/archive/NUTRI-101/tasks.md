# Plan + tasks: NUTRI-101

## Strategy
Dos controladores pequeños anidados en el cliente sobre `ManageCoachClient` + bloque «Equipo» en la ficha; ampliar el formulario de invitación; ajustar estados vacíos del asistente. Luego auditoría de tests y manual.

## Files to touch
- `backend/config/routes.rb`: rutas `coach` y `assistants` bajo `clients`.
- `backend/app/controllers/backoffice/panel/clients_controller.rb`: invitar en nombre de otro entrenador; datos del bloque Equipo en `show`.
- `backend/app/views/backoffice/panel/clients/show.html.erb`, `new.html.erb`, `_list.html.erb`, `dashboard/show.html.erb`.
- `backend/config/locales/*.es.yml` (claves del panel).
- `tools/screenshots/screens.json`, `docs/manual/…`.

## New files
- `backend/app/controllers/backoffice/panel/client_coaches_controller.rb`
- `backend/app/controllers/backoffice/panel/client_assistants_controller.rb`
- `backend/app/views/backoffice/panel/clients/_team.html.erb`
- request specs de ambos controladores.

## Safety net
- Reversibility: sin migraciones; revertir el PR.
- What can break: la ficha y la invitación del panel.

## Tasks
- [x] 1. Rutas + controladores coach/assistants + bloque Equipo + specs — ui-engineer
- [x] 2. Invitar en nombre de otro entrenador + specs — ui-engineer
- [x] 3. Estados vacíos del asistente (Inicio y Clientes) + specs — ui-engineer
- [x] 4. Auditoría de tests vs criterios y matriz de permisos; gates completos — test-engineer
- [x] 5. Manual (capítulo de la ficha del cliente) + capturas — docs-writer
