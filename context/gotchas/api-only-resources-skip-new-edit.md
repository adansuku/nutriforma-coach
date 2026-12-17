# `api_only`: `resources` no crea las rutas `new` ni `edit`

Con `config.api_only = true`, `resources :blocks` (y `except: :show`) genera
solo las rutas de la API: `index`, `create`, `show`, `update`, `destroy`. Las
de formulario, `new` y `edit`, **no existen**, aunque el controlador las tenga y
la app sirva vistas ERB (el backoffice `/admin`). El síntoma es un 404 o un
`NoMethodError` en `new_..._path`/`edit_..._path`.

Fix (NUTRI-051, biblioteca y bloques del panel): listarlas explícitamente.

```ruby
resources :blocks, only: %i[index new create edit update destroy]
```

Ver `backend/config/routes.rb` (namespace `panel`). Pariente de
[api-only-drops-rack-method-override](api-only-drops-rack-method-override.md).
