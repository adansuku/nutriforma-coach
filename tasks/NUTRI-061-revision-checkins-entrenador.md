# NUTRI-061: Revisión de check-ins y ajustes por el entrenador

- **Área:** backend+mobile · **Tipo de rama:** `feature`
- **Prioridad:** 🟠 alta · **Depende de:** NUTRI-044, NUTRI-050
- **Épica:** [Plataforma del entrenador](epics/mvp4-plataforma-entrenador.md) · visión en `docs/11-plataforma-entrenador/vision.md`

## Problema

Con entrenador, el ajuste semanal no debe aplicarse a ciegas.

## Objetivo

El entrenador ve el check-in, la propuesta del motor y decide: aplicar, modificar o descartar.

## Alcance

### Dentro
- Para clientes con entrenador, el ajuste del motor queda `proposed` hasta que el entrenador decide.
- Bandeja de check-ins pendientes en el panel con resumen, tendencias y propuesta del motor.
- Aplicar/modificar/descartar con comentario al cliente; el cliente ve el resultado.
- Tests (el flujo del atleta en solitario no cambia: regresión).

## Criterios de aceptación
- Un check-in de un cliente con entrenador no cambia su plan hasta que el entrenador lo aprueba.
- Tests en verde (RSpec / Jest según área), contrato de API y esquema actualizados, textos vía i18n.
- Capítulo del manual (`docs/manual/`) y capturas actualizados (desde NUTRI-063).
