# frozen_string_literal: true

# Web session of organization members (owner/coach/assistant) in the /admin
# backoffice (NUTRI-073). It lives in its own Warden scope, `:coach`, which is
# deliberately NOT a Devise mapping: devise-jwt only dispatches tokens for
# Devise mappings, so this cookie session never mints a JWT and never
# authenticates /v1 (the API reads the `:user` scope from the Bearer header).
#
# The session stores what Devise stores for a mapping (id + password salt), so
# changing the password invalidates every open coach session.
Warden::Manager.serialize_into_session(:coach) { |user| User.serialize_into_session(user) }
# Warden defines this block as a method: it receives the stored array as a
# single argument.
Warden::Manager.serialize_from_session(:coach) { |key| User.serialize_from_session(*key) }
