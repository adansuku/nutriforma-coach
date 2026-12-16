# NUTRI-066: Tests end-to-end de los flujos del entrenador y del cliente

- **Área:** tests · **Tipo de rama:** `test`
- **Prioridad:** 🟠 media · **Depende de:** NUTRI-053, NUTRI-063
- **Épica:** [Plataforma del entrenador](epics/mvp4-plataforma-entrenador.md) · visión en `docs/11-plataforma-entrenador/vision.md`

## Problema

Los flujos críticos cruzan backend y web; los tests unitarios no los cubren de punta a punta.

## Objetivo

Suite Playwright e2e sobre la web (reutilizando `tools/screenshots`) en CI.

## Alcance

### Dentro
- Flujos: registro de entrenador → invitar cliente → crear bloques → aplicar al calendario → el cliente lo ve y marca hecho → check-in → revisión del entrenador.
- Job de CI que levanta backend (servicios Postgres/Redis) y la web exportada.
- Datos de prueba propios (no los de demo).

## Criterios de aceptación
- El job e2e corre en verde en GitHub Actions.
- Tests en verde (RSpec / Jest según área), contrato de API y esquema actualizados, textos vía i18n.
