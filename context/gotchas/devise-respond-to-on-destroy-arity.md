# Devise 5 llama a respond_to_on_destroy con un argumento

Override de `Devise::SessionsController#respond_to_on_destroy` (usado para el
`DELETE /v1/auth/logout` con JWT) definido sin parámetros:

```ruby
def respond_to_on_destroy
  head :no_content
end
```

Devise 5.0.4 lo invoca como `respond_to_on_destroy(non_navigational_status:
:no_content)` — un keyword argument. Resultado: `ArgumentError: wrong number
of arguments (given 1, expected 0)` en cada logout, **500 Internal Server
Error** para el cliente. No aparece en local a simple vista si nadie hace
logout durante el desarrollo — solo se detecta al probarlo en la app real.

Fix: aceptar cualquier argumento con `def respond_to_on_destroy(*)`.

Ver `backend/app/controllers/v1/auth/sessions_controller.rb` y el test de
regresión en `backend/spec/requests/v1/auth_spec.rb` ("DELETE /v1/auth/logout").
