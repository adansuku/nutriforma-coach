# HZ-007: Cuestionarios propios (alta y periódicos) y check-in personalizable

- **Área:** backend (+ backoffice) + mobile
- **Tipo:** funcionalidad + automatización
- **Valor:** 🔴 alto · **Esfuerzo:** L

## Qué hace Harbiz

Tiene una sección de formularios propios del profesional. Un formulario se
envía **a mano**, o automáticamente pero solo en el alta del cliente. Para
pedirlo cada mes hay que programarlo como tarea en el calendario de cada
cliente. También se configura un cuestionario inicial con preguntas fijas
(objetivo, teléfono, peso…). En la cuenta revisada, uno de los formularios es
un **enlace a un formulario externo** de otra herramienta, y otro se usa como
«parámetros mensuales».

## Problema para el entrenador

Cada entrenador tiene su propia valoración inicial y su propio seguimiento
(sueño, estrés, dolor, sensaciones en pista…). Si la herramienta no lo
permite, acaba usando formularios externos, y las respuestas no quedan junto
al cliente ni se pueden comparar en el tiempo. Pedirlo cada mes es otra tarea
manual por cliente.

## Propuesta para Nutriforma

1. **Constructor de cuestionarios** por organización (`questionnaires`,
   `questionnaire_questions`): texto corto y largo, número con unidad, escala
   1–10, opción única y múltiple, sí/no, fecha y foto (cuando haya
   almacenamiento, HZ-008). Plantillas de partida por deporte (pádel, gimnasio,
   trail…), **provisionales, pendientes del socio experto**.
2. **Envío automático:** al aceptar la invitación (onboarding) y/o
   **recurrente** (cada semana con el check-in, cada mes…) por cliente,
   etiqueta (HZ-003) o para todos. Recordatorio si no lo contesta en N días.
3. **Check-in personalizable:** la organización puede añadir sus preguntas al
   check-in semanal estándar. Las preguntas del motor (adherencia, energía,
   hambre, digestión…) siguen siendo fijas, porque el motor las usa.
4. **Respuestas en la ficha**, con historial y gráfica para las preguntas
   numéricas (p. ej. «calidad del sueño» semana a semana).
5. En la app, una pantalla para contestar, enlazada desde Hoy y desde los avisos.

## Alcance

### Dentro
- Modelo, constructor en `/admin/panel/questionnaires`, asignación y
  recurrencia por job, pantalla en la app, respuestas en la ficha.
- i18n de los textos fijos; las preguntas las escribe el entrenador.
- Líneas rojas clínicas: plantillas sin preguntas de diagnóstico.

### Fuera
- Lógica condicional entre preguntas.
- Firma de consentimientos legales (si hace falta, ticket aparte con legal).

## Criterios de aceptación
- Un entrenador crea «Valoración inicial de pádel», la marca para el alta y un
  cliente nuevo la contesta en la app sin que el entrenador haga nada más.
- Un cuestionario mensual se pide solo el día 1 y se recuerda a los 3 días.
- Las respuestas numéricas se ven en una gráfica en la ficha.
- Specs de modelo, job, policy y request; tests de la pantalla de la app.

## Relación con el backlog
- Amplía NUTRI-008/016 (check-in) y NUTRI-061 (revisión). Lo disparan las
  reglas de HZ-003. Relacionado con NUTRI-041/042 (perfil).
