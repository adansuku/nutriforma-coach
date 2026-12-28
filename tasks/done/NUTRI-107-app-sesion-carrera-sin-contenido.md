# NUTRI-107: App — la sesión de carrera no dice qué hay que hacer

- **Área:** backend+mobile · **Tipo de rama:** `feature`
- **Prioridad:** 🟠 media · **Depende de:** —
- **Origen:** revisión QA con Chrome (2026-12-17)

## Problema

Con `manual.cliente@nutriforma.dev` (trail, intermedio, 4 días, 60 min) en
`http://localhost:8082`, Hoy → «Empezar entreno» abre
`/training/:id` con la sesión **«Carrera de calidad»** y esto es todo lo que
enseña:

- Duración «60 min» (dos veces: bajo la imagen y en la ficha «Duración»).
- **Intensidad «—»** y **Material «—»**.
- «Sesión continua, sin ejercicios pautados.»
- Botón «Marcar entreno como hecho».

Un deportista amateur no sabe qué es una «carrera de calidad» ni a qué ritmo
hacerla: no hay calentamiento, bloques, ritmo, zona ni sensación de esfuerzo. Es
la pantalla principal del producto para un corredor y está vacía. El motor ya
distingue sesiones suaves y de calidad (`Rules::TrainingPlanBuilder`) y asigna
una nota de intensidad por fase (`PhaseAssigner#intensity_note_for`), pero nada
de eso llega a la pantalla.

Además, la tarjeta de Hoy pone «Carrera de calidad» en pequeño y «Entreno de hoy»
como título, cuando lo informativo es el nombre de la sesión.

## Alcance

### Dentro
- Backend: cada sesión de carrera del motor lleva una **descripción estructurada**
  (calentamiento, parte principal, vuelta a la calma) y una intensidad legible
  (zona o esfuerzo percibido), según tipo de sesión, nivel y fase. Valores
  **provisionales**, marcados como pendientes de validar por el socio experto
  (`docs/05-reglas/motor-reglas.md` §5), en español vía i18n.
- API: exponer esos campos en el detalle de la sesión (contrato en
  `docs/03-api/contrato-api.md`).
- App: mostrar la estructura en el detalle; ocultar las fichas sin dato en vez de
  pintar «—»; no repetir la duración; en Hoy, el nombre de la sesión como título.
- Tests del motor (RSpec) y de la pantalla (Jest); capturas del manual.

### Fuera
- Sesiones escritas por el entrenador (NUTRI-054).
- Ritmos personalizados a partir de marcas o pulsómetro.
- Sesiones de fuerza, que ya traen ejercicios.

## Criterios de aceptación
- Una sesión de carrera generada por el motor muestra al menos calentamiento,
  parte principal e intensidad, distintos para «suave» y «de calidad».
- El detalle no muestra ninguna ficha con «—».
- El texto «Sesión continua, sin ejercicios pautados» solo aparece si de verdad
  no hay descripción.
- Los valores quedan anotados como provisionales en el documento del motor.
- Tests en verde, textos vía i18n (`es`).
