---
title: "Catálogos: recetas, alimentos y ejercicios"
category: catalog
position: 1
---

Se gestionan en **Recetas**, **Alimentos** y **Ejercicios** del menú. Es el catálogo global que usan los planes y que ven todas las organizaciones.

## Estados

Solo lo **publicado** llega a los usuarios. Un borrador no entra en ningún plan.

## Qué hay en cada uno

- **Recetas**: nombre, raciones, preparación, valores por ración escritos a mano, etiquetas e imagen.
- **Alimentos**: macros por 100 g, alérgenos, fuente y unidad casera. Los alérgenos son texto libre sin validar: escríbelos exactamente como `huevo`, `lactosa`, `frutos_secos`, `marisco` o `gluten`; una errata hace que no se excluya nada.
- **Ejercicios**: deporte, tipo, nivel, material, grupo muscular, instrucciones, métricas e imagen o vídeo.

## Reglas

- No se puede eliminar algo que esté en un plan, una receta o un bloque.
- Las imágenes deben ser enlaces https.
- Las bibliotecas privadas de los entrenadores no se ven aquí.

## Cuidados

- El formulario de recetas no permite añadir ingredientes: sin ellos no hay alérgenos declarados (ver la entrada de dietas y alergias).
- Cambiar una receta publicada afecta a los planes que ya la usan.
- El catálogo base se carga con `db:seed`.
