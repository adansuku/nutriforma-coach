# NUTRI-039: Cerrar el bucle semanal — aplicar el ajuste y generar la semana siguiente

- **Área:** backend+mobile · **Tipo de rama:** `feature`
- **Prioridad:** 🔴 crítica (sin esto la promesa "se ajusta cada semana" no se cumple)

## Problema

Verificado en el código (2026-10-25):
- `ProcessCheckin` guarda el check-in y calcula/persiste un `Adjustment`, pero
  **no regenera nada**.
- `GenerateNutritionPlan` / `GenerateTrainingPlan` **no leen ningún
  `Adjustment`**: las kcal salen siempre de `CalorieCalculator` con el ajuste
  fijo por objetivo (`goal_energy_adjustment`), y el volumen del builder.
- La app solo ofrece "Generar mi plan" cuando no hay plan; nadie crea la semana 2.

Resultado: el usuario hace el check-in, ve "Ajustamos tu plan"… y su plan no
cambia nunca. Es el núcleo del producto y lo primero que se enseña en una demo.

## Objetivo

Tras cada check-in, la semana siguiente se genera aplicando el ajuste
acumulado, y la app la muestra sin que el usuario tenga que hacer nada.

## Alcance

### Dentro
- Hacer que la generación consuma los ajustes: kcal objetivo = base + deltas
  acumulados de `Adjustment` (con los límites/suelos del motor), volumen de
  entreno según el ajuste de volumen. Lógica en el dominio (POROs), servicios
  como puente — misma disciplina que el resto del motor.
- Tras `POST /checkins` con éxito: generar los planes de la semana siguiente
  (síncrono o job; decidir en la spec) y devolver en la respuesta que hay plan nuevo.
- Regenerar también cuando cambia algo que lo exige: perfil editado, lesión
  nueva o eliminada (R11 debe aplicarse sin esperar al check-in). Acción
  "Regenerar mi plan" en Perfil.
- Semana caducada sin check-in: mantener el último plan y avisar (se coordina
  con NUTRI-031), no generar a ciegas.
- Mobile: tras enviar el check-in, el resultado (NUTRI-028) enlaza a la semana
  nueva; Hoy carga el plan activo más reciente.
- Specs exhaustivas: ajustes acumulados, suelos de kcal, sin ajuste, lesión
  nueva, idempotencia (doble envío no crea dos semanas).
- Actualizar `docs/05-reglas/motor-reglas.md` y `docs/03-api/contrato-api.md`.

### Fuera
- Cambiar los valores del motor (pendientes del socio experto).
- Ajuste adaptativo con IA (MVP 3 · D).

## Criterios de aceptación
- Un check-in con ajuste de +100 kcal produce una semana siguiente con +100 kcal objetivo.
- Tras el check-in, Hoy muestra la semana nueva sin pasos manuales.
- Declarar una lesión regenera el entreno excluyendo esa zona.

## Referencias
- `app/services/process_checkin.rb`, `generate_nutrition_plan.rb`, `generate_training_plan.rb`.
- `app/domain/rules/adjustment_engine.rb`, `calorie_calculator.rb`.
