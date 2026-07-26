# Ruby Data.define no soporta valores por defecto

Añadir un campo nuevo a un `Data.define` existente (p. ej. `Rules::Adjustment`,
`Rules::CheckinContext`) rompe **todo** call site que no pase esa keyword —
`Data.define` no tiene equivalente a `Struct.new(default: ...)` ni a los
keyword args con default de un método normal:

```ruby
Point = Data.define(:x, :y, :z)
Point.new(x: 1, y: 2) # => ArgumentError: missing keyword: :z
```

No hay forma de declarar un default dentro del propio `Data.define`. La
solución usada en este repo: un factory method en la clase base compartida
(`CheckinRules::Base#build_adjustment`) que sí acepta el campo nuevo con
default y delega en `Adjustment.new` con todos los campos. Las subclases que
no necesitan el campo nuevo no se enteran del cambio.

Ver `context/decisions/data-define-shared-factory-for-defaults.md` y
`backend/app/domain/rules/checkin_rules/base.rb`.
