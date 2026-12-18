# HZ-013: Opciones equivalentes en cada comida

- **Área:** backend (+ backoffice) + mobile
- **Tipo:** funcionalidad
- **Valor:** 🟠 medio · **Esfuerzo:** M

## Qué hace Harbiz

Cada comida de un plan de dieta puede tener **varias opciones** (opción 1, 2
y 3), cada una con sus alimentos en gramos y sus macros. El cliente elige cuál
come ese día.

## Problema para el entrenador

Sin opciones, el entrenador hace planes distintos para dar variedad, o el
cliente le escribe para pedir un cambio. Con opciones, un solo plan sirve para
semanas.

## Propuesta para Nutriforma

1. En los bloques de dieta (`meal` y `nutrition_day`), cada franja puede tener
   **alternativas**: grupos de recetas equivalentes (`block_recipes.option_group`,
   aditivo). El editor (NUTRI-052) enseña las kcal y macros de cada opción y
   avisa si una opción se aleja más de un ±10 % de la primera (provisional).
2. Botón «Generar alternativas»: propone 2 opciones de la biblioteca con kcal
   y macros parecidas, que respetan la dieta y los alérgenos del bloque (o la
   IA de NUTRI-056).
3. Al aplicar al cliente, las opciones viajan con la comida. En la app, el
   deportista elige la opción del día. Su elección queda registrada como una
   sustitución (`substitutions`, la señal de preferencias de la IA).

## Alcance

### Dentro
- Modelo aditivo, editor, aplicar al calendario, elegir en la app.
- Totales del día con la opción elegida (o la primera si no eligió).

### Fuera
- Lista de la compra.

## Criterios de aceptación
- Un desayuno con 3 opciones se ve en la app como 3 tarjetas; elegir una
  cambia las kcal del día.
- Ninguna opción con un alérgeno del cliente pasa la vista previa.

## Relación con el backlog
- Amplía NUTRI-047/052 (bloques de dieta), NUTRI-054 (la app sigue el plan)
  y NUTRI-019 (sustituciones).
