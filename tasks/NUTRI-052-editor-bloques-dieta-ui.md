# NUTRI-052: Editor de bloques de dieta en el panel

- **Área:** mobile · **Tipo de rama:** `feature`
- **Prioridad:** 🔴 crítica · **Depende de:** NUTRI-047, NUTRI-050
- **Épica:** [Plataforma del entrenador](epics/mvp4-plataforma-entrenador.md) · visión en `docs/11-plataforma-entrenador/vision.md`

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
- Tests en verde (RSpec / Jest según área), contrato de API y esquema actualizados, textos vía i18n.
- Capítulo del manual (`docs/manual/`) y capturas actualizados (desde NUTRI-063).
