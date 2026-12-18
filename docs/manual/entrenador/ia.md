# Generar ejercicios y recetas con IA

La IA te prepara **borradores** de ejercicios y recetas para tu biblioteca a partir
de una descripción corta. Tú los revisas, los editas y decides cuáles publicas: la IA
solo propone, **nada llega a tus clientes** hasta que lo publicas.

Puedes pedirlo desde la sección **IA** del menú o desde el botón **Generar con IA**
de la [Biblioteca](biblioteca.md) (en las pestañas Ejercicios y Recetas).

![Sección IA: formulario, uso del mes y últimas generaciones](../img/entrenador-ia-desktop.png)

## Cómo pedir una generación

1. Pulsa **IA** en el menú.
2. En **Qué quieres generar**, elige **Ejercicios** o **Recetas**.
3. Indica la **Cantidad**, entre 1 y 10 (por defecto 5).
4. Rellena los detalles según lo que pidas:
   - **Ejercicios**: el **Deporte** (obligatorio), el **Nivel** y el **Material**.
   - **Recetas**: la **Comida** (desayuno, comida…), la **Dieta** (vegetariano,
     vegano, sin gluten, sin lactosa) y los alérgenos que quieres evitar en **Sin
     estos alérgenos**.
5. Si quieres, escribe el **Objetivo** (por ejemplo, «fuerza de tren inferior») y
   **Notas para la IA** con lo que deba tener en cuenta.
6. Pulsa **Generar**.

Verás un aviso de que la generación ha empezado. Puedes seguir trabajando en otra
sección: te avisaremos cuando termine.

## El medidor de uso

Encima del formulario, **Uso de IA** muestra los tokens que ha gastado tu
organización este mes frente a su límite («X de Y tokens este mes»). Es el tamaño de
lo que se envía y se recibe de la IA, no un número de peticiones. El límite se
renueva el día 1 de cada mes. Si lo alcanzas, el formulario te lo dice y no deja
generar hasta el mes siguiente.

## Qué pasa mientras se genera

Cada generación aparece en **Últimas generaciones** (las 20 más recientes de tu
organización) como una tarjeta con su estado:

| Estado | Qué significa |
|---|---|
| **En cola** | Está esperando su turno. |
| **Generando** | La IA está trabajando. La tarjeta se actualiza sola cada pocos segundos. |
| **Terminada** | Todos los borradores se han creado. |
| **Terminada en parte** | Se han creado algunos y otros se han descartado porque no pasaban la validación. |
| **Fallida** | No se ha creado ninguno. La tarjeta explica el motivo (límite alcanzado, encargo rechazado, servicio no disponible…) y puedes volver a probar. |

Cuando termina recibes un aviso **Generación terminada** en
[Avisos](avisos.md).

## Revisar, editar y publicar

1. En la tarjeta de una generación terminada verás sus **borradores**. Pulsa uno para
   abrirlo en la biblioteca.
2. Revísalo como cualquier ejercicio o receta tuya: cambia lo que haga falta y
   guarda. Los borradores de IA llevan la etiqueta **IA** y **Borrador**.
3. Cuando esté bien, cambia el estado a **Publicado**. Hasta entonces no puedes
   usarlo con tus clientes.

Si la tarjeta indica **propuestas descartadas por la validación**, ábrela para ver
el motivo de cada una (por ejemplo, un alérgeno excluido o un alimento que no está
en tu biblioteca).

## Qué cuida la IA y qué no

- Las **recetas** se montan solo con alimentos que ya están en tu biblioteca, sin
  los alérgenos que hayas excluido, y las calorías y macros las calcula Nutriforma.
- La etiqueta **vegetariano** o **vegano** sale de lo que tú pides: revísala al
  publicar.
- La IA **no diagnostica, no pauta dietas low-FODMAP ni promete curar nada**. Lo que
  incluya algo así se descarta. Aun así, tú eres la revisión final de todo lo que
  publicas.

## Quién puede generar

El propietario y los entrenadores generan y publican. Un **asistente** también
puede generar, pero sus resultados quedan siempre como borrador para que los publique
otra persona.
