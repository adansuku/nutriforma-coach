# NUTRI-047: Bloques reutilizables de dieta (comida, día, semana)

- **Área:** backend · **Tipo de rama:** `feature`
- **Prioridad:** 🔴 crítica · **Depende de:** NUTRI-045
- **Épica:** [Plataforma del entrenador](epics/mvp4-plataforma-entrenador.md) · visión en `docs/11-plataforma-entrenador/vision.md`

## Problema

Las dietas se generan por el motor o no existen; un entrenador no puede guardar un día tipo ni una semana tipo.

## Objetivo

Bloques de nutrición componibles con totales de macros calculados en backend.

## Alcance

### Dentro
- `blocks` kinds `meal`, `nutrition_day`, `nutrition_week` + `block_recipes` (receta, ración, franja, hora orientativa).
- Totales de kcal y macros por comida, día y semana calculados en backend y devueltos en el serializer.
- Etiquetas de dieta y alérgenos derivados de las recetas (para avisar al aplicar a un cliente incompatible, NUTRI-022).
- API: CRUD, duplicar, escalar raciones a un objetivo de kcal, guardar un día del plan de un cliente como bloque.
- Specs.

### Fuera
- Editor visual (NUTRI-052).

## Criterios de aceptación
- Un día tipo de 2 400 kcal se escala a 2 000 kcal y los totales cuadran con ±2 %.
- Tests en verde (RSpec / Jest según área), contrato de API y esquema actualizados, textos vía i18n.
