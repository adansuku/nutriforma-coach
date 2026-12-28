# NUTRI-057: Panel de estilos de imagen (proveedor, modelo, prompt base)

- **Área:** backend (+ backoffice) · **Tipo de rama:** `feature`
- **Prioridad:** 🟠 alta · **Depende de:** NUTRI-073
- **Épica:** [Plataforma del entrenador](epics/mvp4-plataforma-entrenador.md) · visión en `docs/11-plataforma-entrenador/vision.md`

> **Cambio del 2026-12-17 (decisión del propietario):** el panel del entrenador vive en el
> backoffice web **`/admin`** (ERB + Hotwire, NUTRI-073), no en la app Expo. Todo lo que
> este ticket diga «en el panel» se construye ahí, con escritorio primero y adaptado a
> móvil. La app es solo del deportista. Ver `vision.md` § Dónde vive cada interfaz.

## Problema

Las imágenes de IA deben tener una identidad visual coherente y controlada.

## Objetivo

Configurar estilos de imagen a nivel global (staff) y por organización (owner) según `docs/11-plataforma-entrenador/vision.md §Imágenes con API de pago`.

## Alcance

### Dentro
- `image_styles`: proveedor, modelo, prompt base, negativo, encuadre, referencias (Active Storage), LoRA/URL de estilo, semilla, tipo de ítem, activo.
- Adaptador `Images::Provider` con fal.ai (default), OpenAI Images y un proveedor falso; claves por ENV (`FAL_KEY`, `OPENAI_API_KEY`).
- Vista previa con un ítem de muestra (job) mostrando coste estimado.
- UI en el panel (Ajustes → Estilos de imagen) y en el backoffice (estilos globales).
- Tests con el proveedor falso.

## Criterios de aceptación
- Un owner crea un estilo, lanza una vista previa con el proveedor falso y la ve en el panel.
- Tests en verde (RSpec / Jest según área), contrato de API y esquema actualizados, textos vía i18n.
- Capítulo del manual (`docs/manual/`) y capturas actualizados (desde NUTRI-063).
