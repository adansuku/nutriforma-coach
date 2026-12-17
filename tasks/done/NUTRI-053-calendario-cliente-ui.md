# NUTRI-053: Calendario del cliente en el panel (aplicar bloques)

- **Área:** backend (backoffice) · **Tipo de rama:** `feature`
- **Prioridad:** 🔴 crítica · **Depende de:** NUTRI-048, NUTRI-051, NUTRI-052, NUTRI-073
- **Épica:** [Plataforma del entrenador](epics/mvp4-plataforma-entrenador.md) · visión en `docs/11-plataforma-entrenador/vision.md`

> **Cambio del 2026-12-17 (decisión del propietario):** el panel del entrenador vive en el
> backoffice web **`/admin`** (ERB + Hotwire, NUTRI-073), no en la app Expo. Todo lo que
> este ticket diga «en el panel» se construye ahí, con escritorio primero y adaptado a
> móvil. La app es solo del deportista. Ver `vision.md` § Dónde vive cada interfaz.

## Problema

Falta la pieza que hace productivo al entrenador: planificar a un cliente en el tiempo.

## Objetivo

Calendario semana/mes de entreno y dieta del cliente donde se aplican bloques enteros en un gesto.

## Alcance

### Dentro
- Vista semana y mes, con entreno y comidas por día; filtros entreno/dieta.
- Aplicar bloque a día/semana/rango con vista previa de conflictos; duplicar semana; mover entre días; copiar semana a…; deshacer.
- Arrastrar un bloque desde un panel lateral en escritorio (Stimulus + SortableJS por importmap) (opcional y accesible: siempre hay alternativa con botones).
- Editar una sesión/comida concreta del cliente; guardar como bloque.
- Avisos de alergias/dieta al aplicar.
- Tests; capturas y manual.

## Criterios de aceptación
- Planificar 4 semanas de entreno y dieta a un cliente nuevo usando bloques guardados en menos de 3 minutos.
- Tests en verde (request specs en RSpec; la interacción con JS se cubre con Playwright en NUTRI-066), contrato de API y esquema actualizados, textos vía i18n.
- Capítulo del manual (`docs/manual/`) y capturas actualizados (desde NUTRI-063).
