# NUTRI-069: Inicio de sesión del admin con estilo y en español

- **Área:** backend · **Tipo de rama:** `fix`
- **Prioridad:** 🟡 baja · **Depende de:** —

## Problema

`/admin/sign_in` (visto en NUTRI-068) pinta la vista por defecto de Devise:
sin layout, sin el sistema visual del backoffice (NUTRI-020) y con los textos en
inglés («Log in», «Remember me», «Forgot your password?»). Incumple la regla de
textos vía i18n con `es` por defecto. Ya pasaba antes de NUTRI-068.

## Alcance

### Dentro
- Vistas de Devise para `Admin` (sesión y recuperación de contraseña) con el
  layout y los tokens del backoffice.
- Textos de Devise en `es` (locale propio o `devise-i18n`).
- Request spec que compruebe que la página de acceso responde en español.

### Fuera
- Cambios en la autenticación JWT de la API.

## Criterios de aceptación
- `/admin/sign_in` usa el estilo del backoffice y todos sus textos salen del locale `es`.
- RSpec, RuboCop y Brakeman en verde.
