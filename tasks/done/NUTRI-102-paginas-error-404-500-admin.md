# NUTRI-102: Páginas de error 404 y 500 propias en `/admin`

- **Área:** backend (backoffice) · **Tipo de rama:** `fix`
- **Prioridad:** 🟠 media · **Depende de:** —
- **Origen:** revisión QA con Chrome (2026-12-17)

## Problema

El panel devuelve 404 a propósito cuando algo está fuera del alcance del usuario
(cliente de otro entrenador o de otra organización), pero no hay página para
enseñarlo:

- `http://localhost:5002/admin/panel/clients/00000000-0000-4000-8000-000000000000`
  (propietaria) y la ficha de Javier Torres abierta con la cuenta del asistente
  muestran la pantalla de depuración de Rails («ActiveRecord::RecordNotFound in
  Backoffice::Panel::ClientsController#show», con SQL y traza).
- `http://localhost:5002/admin/panel/nope` muestra «Routing Error» con la tabla
  de rutas.
- `backend/public/` solo contiene `images` y `robots.txt`: no hay `404.html`,
  `422.html` ni `500.html`. En producción el usuario verá una **página en
  blanco** (y lo mismo ante cualquier 500).
- `Backoffice::BaseController` y `Backoffice::Panel::BaseController` solo
  capturan `Pundit::NotAuthorizedError` (la página 403, que sí está cuidada).

Un enlace antiguo a un cliente archivado o reasignado es un caso normal de uso,
no un fallo raro.

## Alcance

### Dentro
- `rescue_from ActiveRecord::RecordNotFound` en los dos controladores base del
  backoffice: página 404 con el layout del panel (o del staff), mismo estilo que
  la 403 («No encontramos esta página», botón «Volver al inicio»), estado HTTP
  404.
- Ruta comodín bajo `/admin/*` para que una URL inexistente muestre esa misma
  página (con sesión) o lleve al acceso (sin sesión).
- Páginas estáticas `public/404.html`, `422.html` y `500.html` en español con la
  identidad visual, para lo que no pasa por el layout.
- Request specs: cliente de otra organización → 404 con la página propia;
  URL inexistente → 404.

### Fuera
- Errores de la API JSON (`/v1`), que ya devuelven `{ "error": … }`.
- Integración con Sentry.

## Criterios de aceptación
- Con `consider_all_requests_local = false`, un cliente inexistente o fuera de
  alcance muestra la página 404 del panel con el menú, sin traza ni SQL.
- Una URL inexistente bajo `/admin` no enseña la tabla de rutas ni una página en
  blanco.
- Un 500 muestra una página en español con el logotipo y un enlace al inicio.
- Tests en verde, textos vía i18n (`es`).
