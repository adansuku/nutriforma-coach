# NUTRI-065: Datos de demo del entrenador

- **Área:** backend · **Tipo de rama:** `chore`
- **Prioridad:** 🟠 media-alta · **Depende de:** NUTRI-053
- **Épica:** [Plataforma del entrenador](epics/mvp4-plataforma-entrenador.md) · visión en `docs/11-plataforma-entrenador/vision.md`

> **Cambio del 2026-12-17 (decisión del propietario):** el panel del entrenador vive en el
> backoffice web **`/admin`** (ERB + Hotwire, NUTRI-073), no en la app Expo. Todo lo que
> este ticket diga «en el panel» se construye ahí, con escritorio primero y adaptado a
> móvil. La app es solo del deportista. Ver `vision.md` § Dónde vive cada interfaz.

## Problema

Para enseñar la plataforma hace falta un entrenador con clientes, biblioteca y bloques realistas.

## Objetivo

Ampliar `demo:seed` (NUTRI-030) con una organización de demo multideporte.

## Alcance

### Dentro
- Organización con owner, coach y assistant; 6 clientes de distintos deportes (trail, boxeo, pádel, fuerza…) con semanas de historial.
- Biblioteca propia, bloques de entreno y dieta, programas aplicados, check-ins pendientes, mensajes y avisos.
- Idempotente; solo dev/staging; cuentas documentadas en `README.dev.md` y en el manual.
- El generador de capturas (NUTRI-063) usa estos datos.

## Criterios de aceptación
- Tras `demo:seed`, el panel del entrenador de demo enseña todas las secciones con datos.
- Tests en verde (RSpec / Jest según área), contrato de API y esquema actualizados, textos vía i18n.
- Capítulo del manual (`docs/manual/`) y capturas actualizados (desde NUTRI-063).
