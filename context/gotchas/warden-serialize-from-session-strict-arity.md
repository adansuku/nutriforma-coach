# Warden: el bloque de `serialize_from_session` recibe la clave entera

Warden convierte el bloque de `Warden::Manager.serialize_from_session(:scope)`
en un método (`define_method`), así que la aridad es estricta. Lo que guardó
`serialize_into_session` (para un modelo de Devise, `[[id], salt]`) llega como
**un solo argumento**. Un bloque `{ |key, salt| ... }` lanza `ArgumentError` al
leer la sesión, aunque con un proc normal funcionaría.

Fix (NUTRI-073, scope `:coach` del panel del entrenador): desempaquetar a mano.

```ruby
Warden::Manager.serialize_from_session(:coach) { |key| User.serialize_from_session(*key) }
```

Ver `backend/config/initializers/warden_coach_scope.rb`.
