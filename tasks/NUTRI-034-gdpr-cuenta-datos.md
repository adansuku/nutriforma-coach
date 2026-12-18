# NUTRI-034: GDPR — borrar cuenta, exportar datos, consentimiento

- **Área:** backend + mobile · **Tipo de rama:** `feature`
- **Prioridad:** 🔴 alta (**bloquea el lanzamiento en la UE**)

## Problema

Nutriforma trata datos de **salud** (peso, medidas, lesiones, hábitos): categoría
especial del art. 9 GDPR. Hoy no existe ninguna de las capacidades que el
reglamento exige antes de recoger un solo dato de un usuario real:

- No se puede **borrar la cuenta** ni sus datos (derecho al olvido, art. 17).
- No se puede **exportar** los datos del usuario (portabilidad, art. 20).
- No hay **consentimiento** registrado ni base legal explícita.

Lanzar sin esto no es una mejora futura: es una infracción.

## Objetivo

Que un usuario pueda dar consentimiento al registrarse, exportar sus datos y
eliminar su cuenta con todos sus datos, de forma autoservicio.

## Alcance

### Dentro
- **Borrar cuenta**: endpoint `DELETE /v1/users/me` que elimina el `USER` y todo
  lo dependiente (perfil, planes, check-ins, medidas, sustituciones, ajustes)
  vía `dependent: :destroy` (revisar que TODAS las asociaciones lo tengan).
  Confirmación explícita en la app (irreversible).
- **Exportar datos**: `GET /v1/users/me/export` → JSON con perfil, planes,
  check-ins, medidas del usuario. Descargable desde la app.
- **Consentimiento**: checkbox obligatorio en el registro (app) que enlaza a la
  política de privacidad; registrar `consented_at` en `USER` (migración aditiva).
- **Aceptación del aviso médico**: NUTRI-035 la guarda solo en el dispositivo
  (`mobile/src/features/legal/legal.ts`, versión y fecha por cuenta). Registrarla en
  el backend junto al consentimiento y enviar la que ya esté guardada en local.
- Pantalla "Privacidad y datos" en la app: exportar / eliminar cuenta.
- Tests de ambos endpoints (borrado en cascada real, export completo).

### Fuera
- Redactar el texto legal de la política de privacidad (lo aporta el equipo/abogado; el ticket enlaza a una URL).
- Anonimización para analítica — no la hay todavía.

## Decisiones cerradas
- Borrado = **hard delete** con cascada (no soft-delete): más simple y cumple el
  art. 17 sin ambigüedad. Si en el futuro se necesita retención legal, se revisa.
- El export es sincrónico (los volúmenes por usuario son pequeños en el MVP).

## Criterios de aceptación
- `DELETE /v1/users/me` elimina el usuario y NO deja registros huérfanos (verificar en BD).
- `GET /v1/users/me/export` devuelve todos los datos del usuario en JSON.
- El registro exige consentimiento y guarda `consented_at`.
- La app tiene pantalla de privacidad con exportar y eliminar cuenta.

## Referencias
- GDPR arts. 9 (datos de salud), 17 (olvido), 20 (portabilidad).
- `app/models/user.rb` (revisar `dependent: :destroy` en todas las asociaciones).
- `docs/06-microbiota/` (líneas rojas ya definidas — coherente con esto).
