# NUTRI-002: Regla R11 — lesión/molestia nueva

- **Área:** backend · **Tipo de rama:** `feature`
- **Prioridad:** 🔴 alta (es una regla de **seguridad**)

## Problema

`docs/05-reglas/motor-reglas.md` define **R11 (molestia/lesión nueva)** y la
sitúa en lo más alto de la prioridad: *"seguridad (R11, suelos EA) > recuperación
(R7, R8) > adherencia (R2, R9) > calorías (R1, R3, R4) > confort (R5, R10)"*.

Pero en `app/domain/rules/checkin_rules/` **solo existen R1–R10**. El comentario
de `Rules::AdjustmentEngine` dice "evalúa todas las reglas (R1–R11)" y la lista
`RULES` no la incluye. Es decir: la regla de mayor prioridad clínica del motor
no está implementada, y el código afirma lo contrario.

## Objetivo

Implementar R11 para que un check-in que declare dolor/molestia en una zona
excluya del plan los ejercicios que la comprometen, y que se marque derivación
si el dolor persiste.

## Alcance

### Dentro
- `Rules::CheckinRules::RuleR11` como PORO, siguiendo el patrón de las demás.
- Registrarla en `AdjustmentEngine::RULES` **en primera posición** (seguridad).
- Contexto: el check-in debe poder declarar zona molesta. **Este ticket crea el
  campo/migración aditiva en `CHECKIN`** (backend puro); NUTRI-008 (check-in
  móvil) solo lo consume. Así R11 no queda bloqueada por la app.
- Exclusión de ejercicios por zona en la generación del plan + trabajo de movilidad.
- Bandera de derivación si la molestia persiste (definir "persiste" con el experto).
- Specs exhaustivas: la regla aislada, su prioridad sobre las demás, y su efecto
  sobre `TrainingPlanBuilder`.

### Fuera
- Diagnosticar o dar consejo clínico — **línea roja permanente** (`docs/06-microbiota/`).
- UI de la app para declarar la molestia (va con NUTRI-008, el check-in móvil).

## Decisiones cerradas
- R11 es la primera regla evaluada; puede coexistir con un ajuste calórico
  (es de seguridad, no de calorías), respetando el meta-tope de un solo ajuste de kcal.
- Ante duda, la regla es **conservadora**: excluir antes que arriesgar.

## Abierto — requiere al socio experto
- Umbral de "molestia" que dispara la exclusión (¿escala 1–5? ¿a partir de cuánto?).
- Cuántas semanas seguidas = "persistente" para la bandera de derivación.
- Mapa zona → grupos musculares / ejercicios a excluir.

> Se puede implementar con defaults provisionales **marcados como tales**
> (igual que el resto del motor), pero no cerrar el ticket como validado.

## Criterios de aceptación
- Un check-in con molestia declarada produce un `Adjustment` que excluye la zona.
- La exclusión se refleja en el siguiente `TRAINING_PLAN` generado.
- R11 gana en prioridad a cualquier otra regla que se dispare a la vez.
- El comentario de `AdjustmentEngine` deja de mentir sobre el rango de reglas.

## Referencias
- `docs/05-reglas/motor-reglas.md` (§ tabla de reglas, línea 124; prioridad, línea 130)
- `app/domain/rules/adjustment_engine.rb`
