# api_only quita Rack::MethodOverride: los formularios PATCH/PUT/DELETE del admin no llegan

La app es `config.api_only = true`. Para el panel `/admin` se añadieron a mano
cookies, sesión y flash, pero no `Rack::MethodOverride`. Los formularios HTML
solo envían GET/POST: Rails manda PATCH/PUT/DELETE como POST con un campo
oculto `_method`. Sin el middleware, ese POST va a la ruta POST (o da 404):
«Cerrar sesión» fallaba, el formulario de nueva contraseña se trataba como
«olvidé mi contraseña», y los borrados de catálogo no funcionaban.

Los request specs no lo detectan porque llaman a `delete`/`put` directamente.
Para cubrirlo, enviar `post ... params: { _method: "delete" }`.

Fix (NUTRI-069): `config.middleware.insert_after ActionDispatch::Flash,
Rack::MethodOverride` en `backend/config/application.rb`. Solo lee cuerpos
form-encoded, así que la API JSON no cambia.
