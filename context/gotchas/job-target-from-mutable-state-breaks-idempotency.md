# Un job que calcula su "siguiente valor" desde el estado que él mismo muta no es idempotente

Un job que determina su destino con algo como `records.maximum(:week) + 1`
**dentro de `perform`** parece idempotente (usa `find_or_initialize_by`
después, al persistir) pero no lo es: cada ejecución recalcula el "+1" sobre
el estado ya mutado por la ejecución anterior. Un reintento de Sidekiq tras
un primer `perform` ya exitoso no repite el mismo trabajo — avanza al
siguiente valor, generando una fila nueva cada vez en lugar de sobrescribir
la misma.

Pasó en `RegenerateWeeklyPlansJob` (NUTRI-021): la primera versión calculaba
la semana destino con `plans.maximum(:week) + 1` dentro del job. El propio
test de idempotencia (ejecutar el job dos veces y esperar que no duplique)
lo detectó: la segunda ejecución apuntaba a `week + 2`, no a `week + 1`.

Fix: derivar el valor destino de un dato **estable**, ajeno al estado que el
job muta — aquí, `checkin.week + 1` (la semana del check-in que disparó el
job), no `plans.maximum(:week)` (el propio efecto del job).

Ver `backend/app/jobs/regenerate_weekly_plans_job.rb` y
`context/decisions/first-sidekiq-job.md`.
