# Fotos de catálogo: URL + origen, no Active Storage

**Date**: 2026-10-25

## Decision
`recipes.image_url` y `exercises.image_url` siguen siendo una URL absoluta
`https` (≤ 500 caracteres), acompañada de `image_origin` (`stock` / `own` / `ai`)
y `image_credit`. El seed las puebla desde un pool verificado de Unsplash; el
admin solo pega URLs y declara el origen. No hay subida de ficheros ni Active
Storage. `placeholder` no se almacena: es lo que calcula `image_source` cuando
no hay foto.

## Discarded alternative
Active Storage + subida desde el admin (o un bucket propio de fotos). Se
descarta para MVP 1: exige almacenamiento, variantes, borrado y políticas de
acceso para 28 recetas y 46 ejercicios que ya vienen sembrados, y el requisito
real del ticket es **licencia y trazabilidad**, no alojar archivos.

## Why
`image_url` ya existía y lo consumen la API y las tarjetas; el seed es la única
fuente del catálogo en MVP 1. Separar `image_origin` del campo de imagen
convierte la licencia en un dato consultable (y deja `ai` listo para el MVP 3)
sin montar una infraestructura que nadie usa todavía.

## Accepted cost
Dependemos de un tercero: si Unsplash retira una foto, la app cae al monograma
(`PhotoCard.onError`) y el admin deja de mostrarla. Las fotos se reutilizan por
categoría hasta la plantilla de marca. En MVP 3 se sustituyen por la pipeline
de imágenes de marca sin migración: mismo campo, otro origen.
