# Pundit infiere la policy por la clase del objeto, no por la acción

`authorize record` (sin `policy_class:`) hace que Pundit busque
`"#{record.class}Policy"`. Si `record` no es el recurso "natural" de esa
acción —por ejemplo, pasar `current_user` o `current_admin` como stand-in de
"esto es sobre mí mismo" en un `index`/`generate` que no tiene un registro
individual que autorizar— Pundit intenta `UserPolicy`/`AdminPolicy`, que no
existen, y lanza `Pundit::NotDefinedError` en tiempo de ejecución (no en
tiempo de carga: solo se detecta al ejecutar esa acción).

Pasó dos veces durante NUTRI-005 (`measurements_controller.rb#index`,
`substitutions_controller.rb#index`) antes de arreglarse, porque el error no
aparece hasta correr el test de esa acción concreta.

Fix: cuando `authorize` recibe algo que no es el recurso de su propia clase
(`current_user`, `current_admin`, o cualquier objeto usado como
sustituto de "self"), pasar siempre `policy_class:` explícito:

```ruby
authorize current_user, :index?, policy_class: CheckinPolicy
```

Ver `backend/app/controllers/v1/checkins_controller.rb` y
`context/decisions/pundit-scope-first-then-authorize.md`.
