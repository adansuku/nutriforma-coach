# Tests end-to-end (Playwright)

Suite e2e sobre la web: el panel del entrenador (`/admin`) y la web de Expo.
Reutiliza `tools/screenshots/serve.mjs` para servir `mobile/dist`.

## Qué cubre

`tests/coach-client-flow.spec.mjs` (un flujo en serie, cada paso usa los datos del anterior):

1. El entrenador se registra (API, `role: coach`) y entra en `/admin` (formulario compartido).
2. Invita a un cliente desde el panel y obtiene el código.
3. El cliente se une con la invitación en la app web (`/join/<código>`).
   El perfil inicial se rellena por la API (el asistente tiene sus tests en `mobile/`).
4. El entrenador crea una sesión de entreno (editor del panel) y un día de dieta
   (por la API, su editor es muy pesado) en Bloques.
5. Los aplica al calendario del cliente (diálogo «Aplicar bloque», vista previa y confirmar).
6. El cliente ve la sesión y la comida de hoy y marca el entreno como hecho;
   el entrenador ve el check de «hecho» en el calendario.
7. El cliente envía el check-in semanal.
8. El entrenador lo ve en la bandeja de check-ins, lo revisa (aplica y comenta)
   y el cliente ve su comentario en la app.

`tests/access.spec.mjs`: comprobaciones sueltas de acceso (panel sin sesión,
contraseña incorrecta, deportista sin organización, API sin token).

## Ejecutar

Requisitos: backend en marcha (`bin/dev up -d`, Rails en `:5002`) y la web exportada
con la URL del backend:

```
cd mobile && EXPO_PUBLIC_API_BASE=http://localhost:5002 npx expo export --platform web
cd tools/e2e
npm ci
npx playwright install chromium
npm test                 # o: npm run e2e
```

El servidor de `mobile/dist` lo levanta Playwright solo (puerto 8091). Si ya hay
uno en esa URL, lo reutiliza.

Variables de entorno:

| Variable | Por defecto | Para qué |
|---|---|---|
| `E2E_API_BASE` | `http://localhost:5002` | Backend (API y `/admin`) |
| `E2E_CLIENT_BASE` | `http://localhost:8091` | Web de Expo |
| `E2E_RUN_ID` | aleatorio | Sufijo de los emails y nombres de la ejecución |
| `E2E_SKIP_WEBSERVER` | vacío | No levantar el servidor de `mobile/dist` |

## Datos de prueba

Cada ejecución crea sus propias cuentas `e2e.<runid>.*@e2e.nutriforma.test` y
una organización «Estudio E2E <runid>». Nunca toca las cuentas de demo ni usa
`demo:seed`. No se borran al terminar: en desarrollo, elimínalas con `rails runner`
(solo las `e2e.*`); en CI la base de datos es desechable.

## CI

- Backend con PostgreSQL y Redis, `RAILS_ENV=test`, migrado, y el servidor en marcha
  (`bin/rails server -p 5002`). La web exportada con `EXPO_PUBLIC_API_BASE` apuntando a él.
- CORS: en test, `CORS_ORIGINS` debe incluir el origen de la web (`http://localhost:8091`).
- `APP_WEB_URL` es opcional (solo añade el «Enlace web» a la invitación).
- Ningún paso necesita Sidekiq: el check-in de un cliente con entrenador queda
  «pendiente de revisión» y la decisión aplica los cambios al calendario en línea.
