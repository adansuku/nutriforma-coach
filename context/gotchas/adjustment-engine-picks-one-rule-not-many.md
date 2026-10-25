# `AdjustmentEngine` elige UNA regla gobernante, no combina varias

`Rules::AdjustmentEngine#call` ordena las reglas que aplican por
`priority` y devuelve solo el `.adjustment` de la primera — las demás
reglas que también aplicaban (visibles vía `#evaluate`) nunca se combinan
con la gobernante. Esto es intencional (meta-regla: "como mucho un
ajuste calórico por semana"), pero significa que **una restricción
transversal no puede implementarse como una nueva regla con prioridad
alta**: si la regla ganara siempre que aplica, anularía el resultado de
cualquier otra regla que debería seguir aplicándose sin relación con la
restricción (ver NUTRI-013: una regla de taper con prioridad alta habría
anulado R7/R8 — fatiga/deload — en vez de dejarlas actuar y solo acotar
su volumen).

Fix/patrón: restricciones de este tipo van en `AdjustmentEngine#cap`, que
se aplica *después* de elegir la regla gobernante (mismo sitio donde ya
vive el cap de `max_calorie_adjust_pct`), no como una regla más en
`RULES`.

Ver `backend/app/domain/rules/adjustment_engine.rb` y
`context/decisions/taper-volume-cap-over-standalone-rule.md`.
