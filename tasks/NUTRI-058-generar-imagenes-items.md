# NUTRI-058: Generar imágenes de recetas y ejercicios con el estilo elegido

- **Área:** backend+mobile · **Tipo de rama:** `feature`
- **Prioridad:** 🟠 alta · **Depende de:** NUTRI-057
- **Épica:** [Plataforma del entrenador](epics/mvp4-plataforma-entrenador.md) · visión en `docs/11-plataforma-entrenador/vision.md`

## Problema

Las recetas y ejercicios propios no tienen foto.

## Objetivo

Generar (individual o en lote) la imagen de un ítem con un estilo, revisarla y aprobarla.

## Alcance

### Dentro
- Job Sidekiq por ítem y en lote (todos los ítems sin foto de un filtro); reintentos y estado.
- Active Storage (disco en dev, S3 compatible en prod); al aprobar → `image_url` + `image_origin: ai` + crédito.
- Regenerar con variaciones; quedarse con la anterior.
- Costes en `ai_usages` y cuota.
- UI en ficha de ítem y acción en lote en la biblioteca; backoffice para el global.
- Tests con el proveedor falso.

## Criterios de aceptación
- Generar en lote 10 imágenes con el proveedor falso las deja en borrador y aprobar una la muestra en la app.
- Tests en verde (RSpec / Jest según área), contrato de API y esquema actualizados, textos vía i18n.
- Capítulo del manual (`docs/manual/`) y capturas actualizados (desde NUTRI-063).
