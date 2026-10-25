# NUTRI-034: Detalle de receta y de ejercicio en la app

- **Área:** mobile (+ backend si falta algún campo) · **Tipo de rama:** `feature`
- **Prioridad:** 🟠 media · **Depende de:** NUTRI-024

## Problema

El usuario ve el nombre de la receta o del ejercicio pero no **cómo hacerlo**.
El catálogo ya tiene `recipes.instructions`, ingredientes vía `recipe_foods`,
`exercises.video_url` e `image_url`, y existen `GET /v1/recipes/:id` y
`GET /v1/exercises/:id`, pero la app no los usa. El diseño incluye "Ver receta".

## Objetivo

Pantallas de detalle de receta y de ejercicio, sencillas y legibles.

## Alcance

### Dentro
- **Receta**: foto, kcal y macros por ración, ingredientes con cantidades
  (ajustadas a `meals.servings`), pasos numerados en texto grande, etiquetas
  de microbiota, botón "Cambiar" (reutiliza NUTRI-027).
- **Ejercicio**: imagen/vídeo, grupo muscular, material, cómo se hace en pasos
  cortos, series/reps de hoy, botón "Cambiar".
- Verificar que el serializer de detalle devuelve ingredientes e instrucciones;
  si falta algo, ampliarlo (solo lectura) y actualizar el contrato de API.
- Estados sin imagen / sin vídeo / sin instrucciones.
- Tests de pantalla y, si se toca, request specs.

### Fuera
- Generar instrucciones o imágenes con IA (MVP 3).

## Criterios de aceptación
- Desde una comida se llega a su receta con ingredientes y pasos.
- Desde un ejercicio se llega a su explicación.

## Referencias
- `app/serializers/recipe_serializer.rb`, `exercise_serializer.rb`.
- Canvas de diseño: artboard **Comida de hoy** ("Ver receta").
