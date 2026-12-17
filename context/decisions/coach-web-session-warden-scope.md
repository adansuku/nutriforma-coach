# Sesión web del entrenador: scope de Warden `:coach`, no un mapping de Devise

**Fecha**: 2026-12-17 (NUTRI-073)

> Supersedes: coach-panel-route-group-under-panel.md (el panel del entrenador deja la app Expo y pasa a `/admin/panel`, decisión del propietario del 2026-12-17; el grupo `(coach)` de Expo se borra en NUTRI-074).

## Contexto
El panel del entrenador vive en el backoffice `/admin` y comparte el acceso con
el staff. El staff es `Admin` (Devise, sesión por cookie); el entrenador es un
`User` (Devise + devise-jwt para la API `/v1`).

## Decisión
`Admins::SessionsController` prueba primero el `Admin` (flujo normal de Devise) y,
si falla, un `User` con contraseña válida y al menos una membresía. Ese usuario
queda en el scope de Warden `:coach`, que **no es un mapping de Devise**: devise-jwt
solo emite tokens para mappings, así que la sesión web nunca crea un JWT ni
autentica `/v1`. La sesión guarda lo mismo que Devise (id + salt de la contraseña,
`config/initializers/warden_coach_scope.rb`), así que cambiar la contraseña la
invalida. Se lee con `warden.user(:coach)` (nunca `authenticate`). Entrar con un
tipo de cuenta cierra el otro scope; cerrar sesión limpia los dos. Mismo email en
`Admin` y `User`: gana el `Admin`.

## Alternativas
- **`devise_for :users` con un segundo mapping web** (`:coach_user`): Devise y
  devise-jwt lo tratarían como scope JWT y habría que excluir rutas a mano.
- **Login aparte para entrenadores** (`/panel/sign_in`): dos páginas de acceso para
  un mismo sitio; la visión pide una sola.
- **Reusar el JWT en una cookie**: mezcla la API sin estado con la web y complica
  la revocación.

## Consecuencias
- «Recordarme» no aplica a cuentas de entrenador (solo cookie de sesión, provisional).
- `verify_signed_out_user` de Devise no ve el scope `:coach`: el controlador lo
  incluye en `all_signed_out?` para que el entrenador pueda cerrar sesión.
- El bloque de `Warden::Manager.serialize_from_session` se define como método:
  recibe el array guardado como un único argumento (`{ |key| ...(*key) }`).
