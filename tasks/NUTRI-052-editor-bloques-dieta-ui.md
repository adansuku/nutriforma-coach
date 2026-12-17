# NUTRI-052: Editor de bloques de dieta en el panel

- **Área:** backend (backoffice) · **Tipo de rama:** `feature`
- **Prioridad:** 🔴 crítica · **Depende de:** NUTRI-047, NUTRI-073
- **Épica:** [Plataforma del entrenador](epics/mvp4-plataforma-entrenador.md) · visión en `docs/11-plataforma-entrenador/vision.md`

> **Cambio del 2026-12-17 (decisión del propietario):** el panel del entrenador vive en el
> backoffice web **`/admin`** (ERB + Hotwire, NUTRI-073), no en la app Expo. Todo lo que
> este ticket diga «en el panel» se construye ahí, con escritorio primero y adaptado a
> móvil. La app es solo del deportista. Ver `vision.md` § Dónde vive cada interfaz.

## Problema

Los bloques de dieta no se pueden construir desde una interfaz.

## Objetivo

Editor de comida/día/semana con totales de macros en vivo (calculados por el backend) y desviación respecto al objetivo.

## Alcance

### Dentro
- Biblioteca de recetas con filtros (dieta, alérgenos, kcal, proteína, franja) y fotos.
- Editor de día por franjas con raciones; totales y barra de macros; escalar el día a un objetivo.
- Editor de semana componiendo días tipo; crear/editar recetas propias con alimentos.
- Tests; capturas y manual.

## Criterios de aceptación
- Un día tipo se monta desde recetas de la biblioteca y los totales coinciden con los del backend.
- Tests en verde (request specs en RSpec; la interacción con JS se cubre con Playwright en NUTRI-066), contrato de API y esquema actualizados, textos vía i18n.
- Capítulo del manual (`docs/manual/`) y capturas actualizados (desde NUTRI-063).
