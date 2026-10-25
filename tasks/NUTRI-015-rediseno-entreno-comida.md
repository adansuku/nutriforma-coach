# NUTRI-015: Detalle de entreno y comida del día (rediseño + cambio)

- **Área:** mobile · **Tipo de rama:** `refactor`
- **Prioridad:** 🟠 media · **Depende de:** NUTRI-010, NUTRI-014

## Problema

Hoy el entreno y las comidas viven en la misma pantalla Plan, y la sustitución
(NUTRI-019) se abre como un formulario en línea con desplegables. Funciona, pero
para un usuario mayor o con prisa "Sustituir → Alternativa → Motivo →
Confirmar" no es evidente.

## Objetivo

Dos vistas de detalle con el nuevo sistema visual y un flujo de **"Cambiar"**
visual, con fotos y opciones grandes.

## Alcance

### Dentro
- **Entreno de hoy**: foto de cabecera, datos clave en tarjetas (duración,
  intensidad, material), lista de ejercicios numerada con series × reps y
  descanso en texto llano, botón "Cambiar" por ejercicio, consejo visible
  ("¿Te molesta algo? Toca Cambiar").
- **Comida de hoy**: anillo de kcal + barras de Proteína / Hidratos / Grasas
  con nombre completo, selector de día L–D (solo con NUTRI-023; hasta entonces, el día actual del plan), tarjetas de comida con
  foto, kcal, proteína y etiquetas de microbiota (`recipes.tags`), botones "Ver
  receta" y "Cambiar".
- **Cambiar** (ejercicio o comida): panel/hoja con alternativas como tarjetas
  con foto y kcal, motivo como chips opcionales (mismo enum que NUTRI-019),
  "Confirmar cambio". Reutiliza `api/substitutions.ts`; sin cambios de backend.
- Tests: abrir/cerrar cambio, elegir alternativa y motivo, refresco tras confirmar.

### Fuera
- Marcar ejercicios/comidas como hechos (NUTRI-024) — se integra cuando exista.
- Pantalla de receta/ejercicio completa (NUTRI-026); "Ver receta" navega allí cuando exista.

## Criterios de aceptación
- Se puede cambiar un ejercicio y una comida con un máximo de 3 toques + confirmar.
- El evento `SUBSTITUTION` se sigue registrando con motivo (sin regresión de NUTRI-019).
- Etiquetas sin abreviaturas.

## Referencias
- Canvas de diseño: artboards **Entreno de hoy** y **Comida de hoy**.
- `tasks/done/` NUTRI-019 (lógica de sustitución existente).
