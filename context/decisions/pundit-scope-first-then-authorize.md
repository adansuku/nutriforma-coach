# Pundit: scope manual primero, authorize después (nunca al revés)

**Date**: 2026-07-27

## Decision
Al introducir `authorize` de Pundit sobre un recurso que ya está scopeado
manualmente por el usuario propietario (`current_user.checkins.find(id)`,
`SessionExercise.joins(session: :training_plan).where(training_plans:
{ user_id: current_user.id }).find(id)`, etc.), el scope manual se mantiene
como **primera barrera**. `authorize` se añade encima como capa explícita y
auditable, no como sustituto del scope.

## Discarded alternative
Migrar a `Model.find(params[:id])` sin scope de usuario, dejando que
`authorize` decida — patrón Pundit más "puro" (`policy_scope` + `find` +
`authorize`), pero el acceso a un recurso ajeno pasaría de 404 ("no existe")
a 403 ("existe, pero no es tuyo").

## Why
El único test cross-user existente antes de este ticket
(`substitutions_spec.rb`) ya esperaba 404, y cambiarlo habría sido un cambio
de comportamiento observable de la API sin que nadie lo pidiera. Revelar
mediante 403 que un ID de otro usuario *existe* es una fuga de información
menor pero real (permite enumerar recursos ajenos por descarte), y no había
ninguna razón de producto para asumir ese riesgo solo por "hacerlo más
idiomático Pundit".

## Accepted cost
`authorize` queda "redundante-pero-seguro" en varios controladores: el scope
manual ya impide que un ID ajeno llegue a `authorize`, así que la política
casi nunca deniega en la práctica (el 404 ya cortó antes). El valor no es
evitar el acceso — es que `verify_authorized` fuerza que cualquier acción
nueva declare explícitamente su regla de autorización, en vez de confiar
solo en que alguien recuerde escribir el scope correcto a mano.
