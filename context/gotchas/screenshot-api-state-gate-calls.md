# Captures de estado: la puerta de sesión también pide `/profiles/me`

El campo `api` de `tools/screenshots/screens.json` (NUTRI-110) simula un error,
una carga eterna o la falta de red en las llamadas a `/v1`. Si se simulara
también la puerta de sesión (`/v1/users/me`, `/v1/profiles/me`), la app
mandaría al login o al formulario inicial y la captura no enseñaría la pantalla.

Pero **excluir esas rutas siempre no sirve**: Editar perfil y Horario de comidas
vuelven a pedir `/v1/profiles/me` para pintarse, y su «error» saldría como la
pantalla normal. Por eso `capture.mjs` deja pasar solo la **primera** llamada a
cada ruta de la puerta en cada carga y simula las siguientes.

Si una pantalla nueva solo usa rutas de la puerta (Perfil), no tiene estado de
error que capturar: no se añade `cliente-estado-error-*` para ella.
