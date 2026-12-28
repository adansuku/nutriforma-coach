# NUTRI-063: Manual de usuario con capturas automáticas

- **Área:** docs+tooling · **Tipo de rama:** `docs`
- **Prioridad:** 🔴 alta · **Depende de:** —
- **Épica:** [Plataforma del entrenador](epics/mvp4-plataforma-entrenador.md) · visión en `docs/11-plataforma-entrenador/vision.md`

## Problema

No hay manual para entrenadores, clientes ni staff, y las capturas a mano se quedan viejas.

## Objetivo

`docs/manual/` con capítulos por actor y un generador de capturas reproducible (`docs/11-plataforma-entrenador/vision.md §Documentación y manual de usuario`).

## Alcance

### Dentro
- Estructura `docs/manual/{README,entrenador,cliente,staff}` y `docs/manual/img/`.
- Herramienta `tools/screenshots/` (Playwright, Chromium headless) que levanta/usa la web de Expo (`npx expo export --platform web` servido en local) y el backoffice, inicia sesión con cuentas de demo y captura una lista declarativa de pantallas (fichero de rutas → nombre de imagen) en escritorio y móvil.
- Comando único documentado (`tools/screenshots/run.sh`) y su uso en `README.dev.md`.
- Capítulos iniciales del cliente y del staff con lo que existe hoy, con capturas.
- Regla: cada ticket con UI actualiza su capítulo y su lista de capturas.

### Fuera
- Manual interno dentro del admin (NUTRI-040).

## Criterios de aceptación
- `tools/screenshots/run.sh` regenera todas las capturas del manual sin intervención.
- Tests en verde (RSpec / Jest según área), contrato de API y esquema actualizados, textos vía i18n.
- Capítulo del manual (`docs/manual/`) y capturas actualizados (desde NUTRI-063).
