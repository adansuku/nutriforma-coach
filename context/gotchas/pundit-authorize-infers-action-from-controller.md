# `authorize record` sin acción infiere la del controlador, no una genérica

Pundit's `authorize record` (sin segundo argumento) infiere qué predicado
llamar a partir de la **acción del controlador actual** (`params[:action]`),
no de un nombre genérico. En `PhasesController#index`:

```ruby
def index
  authorize goal
  ...
end
```

Esto intenta `GoalPolicy#index?`. `GoalPolicy` solo define
`show?`/`update?`/`destroy?` (el `index?`/`create?` de `Goal` se autorizan
contra `ProfilePolicy`, ya que no hay `Goal` todavía en esos casos — ver
`GoalsController`). Resultado: `ApplicationPolicy`'s deny-by-default
(`index? => false`) gana, y la request devuelve **403 silencioso** — no un
error, nada que salte a la vista en los logs salvo el status code.

Fix: pasar la acción explícita cuando el predicado real no coincide con el
nombre de la acción del controlador — `authorize goal, :show?`.

Ver `backend/app/controllers/v1/phases_controller.rb` y
`backend/app/policies/goal_policy.rb`.
