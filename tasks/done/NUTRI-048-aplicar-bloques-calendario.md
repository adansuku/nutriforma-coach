# NUTRI-048: Aplicar bloques al calendario del cliente

- **Área:** backend · **Tipo de rama:** `feature`
- **Prioridad:** 🔴 crítica · **Depende de:** NUTRI-023, NUTRI-044, NUTRI-046, NUTRI-047
- **Épica:** [Plataforma del entrenador](epics/mvp4-plataforma-entrenador.md) · visión en `docs/11-plataforma-entrenador/vision.md`

## Problema

Aunque existan bloques, falta llevarlos a fechas reales de un cliente.

## Objetivo

Aplicar cualquier bloque a un día, semana o rango de un cliente como instantánea con traza (`docs/11-plataforma-entrenador/vision.md §Modelo de datos`).

## Alcance

### Dentro
- `origin` (engine/coach/ai) y `source_block_id` en planes, sesiones y comidas.
- Servicio `ApplyBlock` (día, semana, rango, programa desde fecha de inicio), con modos reemplazar/añadir y vista previa (dry-run) de conflictos.
- Duplicar semana, mover sesión/comida entre días, «copiar la semana a…», deshacer la última aplicación.
- Edición puntual del plan asignado sin tocar la plantilla; «reaplicar» explícito.
- Aviso (no bloqueo) si una receta choca con alergias/dieta del cliente; bloqueo si contiene un alérgeno declarado.
- Pedir al motor un borrador para el cliente y editarlo.
- Specs exhaustivos del servicio (es el corazón del planificador).

### Fuera
- UI (NUTRI-053).

## Criterios de aceptación
- Aplicar un programa de 8 semanas a un cliente crea 8 semanas de sesiones con fecha en una sola llamada, y deshacer lo revierte.
- Tests en verde (RSpec / Jest según área), contrato de API y esquema actualizados, textos vía i18n.
