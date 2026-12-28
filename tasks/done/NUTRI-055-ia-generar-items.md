# NUTRI-055: IA: generar ejercicios y recetas para la biblioteca

- **Área:** backend (+ backoffice) · **Tipo de rama:** `feature`
- **Prioridad:** 🟠 alta · **Depende de:** NUTRI-045, NUTRI-073
- **Épica:** [Plataforma del entrenador](epics/mvp4-plataforma-entrenador.md) · visión en `docs/11-plataforma-entrenador/vision.md`

> **Cambio del 2026-12-17 (decisión del propietario):** el panel del entrenador vive en el
> backoffice web **`/admin`** (ERB + Hotwire, NUTRI-073), no en la app Expo. Todo lo que
> este ticket diga «en el panel» se construye ahí, con escritorio primero y adaptado a
> móvil. La app es solo del deportista. Ver `vision.md` § Dónde vive cada interfaz.

## Problema

Crear contenido de calidad a mano es lento; la IA debe proponerlo.

## Objetivo

Generación de ejercicios y recetas desde un brief, como borradores (`docs/11-plataforma-entrenador/vision.md §IA`). Necesita `ANTHROPIC_API_KEY` para uso real.

## Alcance

### Dentro
- Gema `anthropic`; adaptador `Ai::Client` + `Ai::FakeClient` (test y dev sin clave); modelo configurable.
- Salida estructurada validada (esquema JSON) → ejercicio o receta con alimentos y macros recalculados en backend; nada se acepta sin validar.
- Job Sidekiq; estado de la generación; `ai_usages` con tokens y coste estimado; cuota por organización.
- Panel: «Generar con IA» en la biblioteca con brief (deporte, nivel, material, objetivo, dieta, alérgenos), revisar, editar y publicar.
- Staff: la cola «Revisar IA» del backoffice para contenido global.
- Líneas rojas clínicas como validación y en el prompt; tests con el cliente falso.

### Fuera
- Bloques completos (NUTRI-056).

## Criterios de aceptación
- Con el cliente falso, generar 5 recetas sin gluten crea 5 borradores válidos sin gluten y con macros calculados.
- Tests en verde (RSpec / Jest según área), contrato de API y esquema actualizados, textos vía i18n.
- Capítulo del manual (`docs/manual/`) y capturas actualizados (desde NUTRI-063).
