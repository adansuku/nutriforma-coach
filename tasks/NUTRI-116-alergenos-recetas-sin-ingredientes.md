# NUTRI-116: Las recetas sin ingredientes no declaran alérgenos

- **Área:** backend · **Tipo de rama:** `fix`
- **Prioridad:** 🔴 alta (seguridad alimentaria)

## Contexto

Detectado al documentar NUTRI-040. Los alérgenos de una receta salen solo de sus
ingredientes (`Recipe.with_allergens`, unión sobre `recipe_foods`), y el
formulario de recetas del staff (`Backoffice::RecipesController`) no permite
añadir ingredientes. Una receta creada ahí no declara ningún alérgeno, así que
`Rules::RecipeFilter` puede servirla a un deportista alérgico y el PDF y el
calendario tampoco la bloquean.

## Objetivo

Que ninguna receta pueda llegar al plan de un deportista con alergias sin que
sus alérgenos se conozcan.

## Decisiones abiertas
- ¿Ingredientes en el formulario del staff, alérgenos declarados a mano, o
  excluir para deportistas alérgicos las recetas sin ingredientes? (La última es
  la más prudente mientras no haya otra.) Revisar también las recetas publicadas
  que hoy no tienen ingredientes.

## Criterios de aceptación
- Test de regresión: una receta sin ingredientes no se sirve a quien tiene alergias
  (o tiene sus alérgenos declarados).
- El generador, las sustituciones, el calendario y el PDF aplican lo mismo.

## Relacionado
- Los alérgenos de un alimento global son texto libre sin validar en `/admin/foods`: una errata («lactsa») hace que no se excluya nada.
