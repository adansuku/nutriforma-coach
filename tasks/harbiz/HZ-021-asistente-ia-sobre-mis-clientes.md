# HZ-021: Asistente de IA que responde sobre mis clientes

- **Área:** backend (backoffice)
- **Tipo:** funcionalidad
- **Valor:** 🟠 medio · **Esfuerzo:** L

## Qué hace Harbiz

Tiene un panel lateral de chat con IA disponible en todo el panel. Se puede
mencionar a uno o varios clientes con `@`, y propone tareas: crear un entreno,
generar un informe de un cliente, preguntar quién no ha entrenado en 7 días, o
que explique lo que sabe hacer. Lo anuncian como «agentes» a los que se les
encargan tareas desde el chat y que dejan el trabajo listo para revisar.

## Problema para el entrenador

Las preguntas sobre la cartera de clientes («¿quién tiene el plan a punto de
acabar?», «¿quién ha subido de peso este mes?») exigen abrir fichas una a una.

## Propuesta para Nutriforma

1. Panel «Pregunta a la IA» en `/admin/panel` con herramientas (tool use) de
   **solo lectura** sobre las queries que ya existen y respetan el alcance del
   usuario: cumplimiento y riesgo (HZ-005), fin del plan (HZ-001), check-ins,
   peso y medidas, sesiones hechas y no hechas.
2. Acciones solo como **propuesta**: «aplica la semana X a estos 3», «prepara
   un mensaje para…». El modelo devuelve la acción y la interfaz abre el flujo
   normal (vista previa del calendario, borrador de mensaje) para que el
   entrenador confirme.
3. A la IA no le llegan el nombre ni el email de los clientes: se usan
   identificadores opacos que el panel traduce al enseñar el resultado. Coste y
   cuota como en NUTRI-055.

## Alcance

### Dentro
- Chat con historial corto por usuario, herramientas de lectura acotadas por
  Pundit y propuestas de acción que abren pantallas existentes.

### Fuera
- Acciones que escriben sin confirmación humana.
- Chat de IA para el deportista (épica MVP 3, parte A).

## Criterios de aceptación
- «¿Quién no ha entrenado en 7 días?» devuelve solo clientes al alcance del
  usuario (el asistente, solo los asignados).
- Ninguna petición al modelo lleva nombres ni emails (test que inspecciona el
  payload del `FakeClient`).

## Relación con el backlog
- Usa NUTRI-055/056 (adaptador y cuota) y la épica `mvp3-ia`. Depende de
  HZ-001 y HZ-005 para tener buenas herramientas.
