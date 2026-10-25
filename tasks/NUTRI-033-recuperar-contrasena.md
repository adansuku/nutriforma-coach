# NUTRI-033: Recuperación de contraseña

- **Área:** backend + mobile · **Tipo de rama:** `feature`
- **Prioridad:** 🔴 alta (sin esto, olvidar la contraseña = perder la cuenta)

## Problema

Devise tiene el módulo `:recoverable` activo en `USER` (hay columnas
`reset_password_token`, `reset_password_sent_at`), pero **no hay flujo de
recuperación**: ni endpoint en la API JWT, ni pantalla en la app, ni envío de
email configurado (`config.mailer_sender` sigue en el placeholder por defecto de
devise). Un usuario que olvida su contraseña hoy no tiene salida.

## Objetivo

Que un usuario pueda restablecer su contraseña por email, desde la app.

## Alcance

### Dentro
- Endpoints API (JSON): `POST /v1/auth/password` (pide reset, envía email) y
  `PUT /v1/auth/password` (confirma con token + nueva contraseña).
- Configurar el envío de email real (Action Mailer + un proveedor: SMTP/Postmark/
  Resend — decidir el más simple para el MVP) y el `from` de verdad.
- Pantallas en la app: "¿Olvidaste tu contraseña?" (email) y confirmación.
- El email de reset por i18n (`es`), con enlace/deep-link a la app.
- Tests del flujo (request → token → cambio).

### Fuera
- Verificación de email al registrarse (`:confirmable`) — ticket aparte si se quiere.
- Autenticación social (Google/Apple) — futuro.

## Decisiones abiertas
- Proveedor de email (SMTP genérico vs Resend/Postmark). Elegir por coste/
  simplicidad; documentar en `context/decisions/`.
- Deep-link vs página web para el enlace de reset (móvil). Para el MVP, una
  página web simple del backend puede bastar.

## Criterios de aceptación
- Un usuario puede pedir reset, recibe el email y cambia la contraseña.
- El token caduca y no es reutilizable.
- El `from` del email ya no es el placeholder de devise.

## Referencias
- `config/initializers/devise.rb` (módulo recoverable, `mailer_sender`).
- `app/models/user.rb` (`:recoverable` ya presente).
