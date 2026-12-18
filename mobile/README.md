# Nutriforma — app móvil

App de Expo (SDK 57 + expo-router + TypeScript) del cliente móvil de Nutriforma.

## Empezar

```bash
npm install
npx expo start
```

En la salida verás opciones para abrir la app en:

- **Web** (`w`) — navegador
- **Simulador iOS** (`i`) / **Emulador Android** (`a`)
- **Expo Go** en un móvil físico (escanea el QR)

El desarrollo se hace editando los ficheros de `src/app` (routing basado en
ficheros) y `src/`.

## Apuntar a otro backend

La app resuelve sola la URL del backend según el entorno
(`src/api/base-url.ts`, función pura `resolveApiBase`). El orden de prioridad es:

1. **`EXPO_PUBLIC_API_BASE`** — si está definida, gana siempre.
2. **Detección por plataforma / dispositivo** (desarrollo).
3. **Fallback** — `http://localhost:5002` (+ warning en dev si no se pudo resolver).

### Por entorno (sin `EXPO_PUBLIC_API_BASE`)

| Entorno                     | URL resuelta              | Cómo |
|-----------------------------|---------------------------|------|
| Web                         | `http://localhost:5002`   | localhost |
| Simulador iOS               | `http://localhost:5002`   | localhost (sin `hostUri`) |
| Emulador Android            | `http://10.0.2.2:5002`    | alias del host desde el emulador |
| iPhone/Android **físico**   | `http://<IP-LAN>:5002`    | IP del host derivada del `hostUri` de Expo |

Para un móvil físico, el host y el teléfono deben estar en la **misma red**.
La IP se deriva del `hostUri` de Expo (la IP de Metro), forzando el puerto
`5002` del backend.

### Forzar una URL concreta

Define la variable antes de arrancar (útil para staging/producción o para
apuntar a una IP fija):

```bash
EXPO_PUBLIC_API_BASE=https://api.nutriforma.app npx expo start
```

O en un fichero `.env` en `mobile/`:

```
EXPO_PUBLIC_API_BASE=https://api.nutriforma.app
```

Enlaces legales de la app (NUTRI-035), con valores provisionales por defecto:
`EXPO_PUBLIC_TERMS_URL` (términos de uso) y `EXPO_PUBLIC_PRIVACY_URL` (política
de privacidad).

> Las variables `EXPO_PUBLIC_*` se inyectan en el bundle en tiempo de build;
> si la cambias, reinicia Metro.

## Estructura

- `src/app/` — rutas (expo-router, ficheros = pantallas).
- `src/api/` — cliente HTTP (`client.ts`), resolución de URL (`base-url.ts`) y
  módulos por recurso (`profile.ts`, …).
- `src/auth/` — contexto de autenticación (JWT + estado de perfil).
- `src/features/`, `src/components/`, `src/constants/` — UI y dominio.

## Notas

- Expo SDK 57: consulta siempre la doc versionada
  <https://docs.expo.dev/versions/v57.0.0/> antes de escribir código.
- Los tipos de ruta de expo-router los genera Metro; si `tsc` se queja de una
  ruta recién añadida, arranca `npx expo start` una vez para regenerarlos.
