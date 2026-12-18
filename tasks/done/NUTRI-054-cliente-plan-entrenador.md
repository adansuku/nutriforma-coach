# NUTRI-054: El cliente ve y sigue el plan de su entrenador

- **Área:** mobile+backend · **Tipo de rama:** `feature`
- **Prioridad:** 🔴 alta · **Depende de:** NUTRI-048, NUTRI-024
- **Épica:** [Plataforma del entrenador](epics/mvp4-plataforma-entrenador.md) · visión en `docs/11-plataforma-entrenador/vision.md`

## Problema

La app del atleta solo muestra planes del motor.

## Objetivo

Hoy, Entreno y Comida muestran el plan asignado por el entrenador, con sus notas, y el cliente marca lo hecho y da feedback.

## Alcance

### Dentro
- Mostrar plan con `origin: coach` (notas del entrenador, métricas por deporte: rondas, desnivel, RIR…).
- Marcar hecho/omitido con RPE y comentario por sesión (sobre NUTRI-024).
- Las sustituciones del cliente respetan la configuración del entrenador (permitidas o no por bloque).
- Tests; capturas y manual del cliente.

## Criterios de aceptación
- Un cliente vinculado ve el plan que el entrenador aplicó y su feedback llega a la ficha del entrenador.
- Tests en verde (RSpec / Jest según área), contrato de API y esquema actualizados, textos vía i18n.
- Capítulo del manual (`docs/manual/`) y capturas actualizados (desde NUTRI-063).
