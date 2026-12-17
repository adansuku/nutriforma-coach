# NUTRI-109: Las carreras ignoran la fatiga, la descarga y las lesiones del check-in

- **Área:** backend · **Tipo de rama:** `feature`
- **Prioridad:** 🟠 media · **Depende de:** validación del socio experto
- **Origen:** review de NUTRI-107 (2026-12-17)

## Problema
La guía de carrera (NUTRI-107) depende de tipo, nivel, fase y minutos. R7
(fatiga) y R8 (descarga) solo reducen series de fuerza y R11 (lesión) no toca
las carreras, así que en esas semanas la app sigue pidiendo series en Z4.

## Alcance
- Decidir con el experto qué pasa con las carreras en R7, R8 y R11 (`docs/05-reglas/motor-reglas.md` §5, punto 11).
- Aplicarlo en el motor, con tests.

## Criterios de aceptación
- Con una lesión activa o una semana de descarga, la sesión de calidad no pide la misma intensidad que una semana normal.
