# Generar con IA: ejercicios, recetas y bloques

La IA te prepara **borradores** de ejercicios y recetas para tu biblioteca, o bloques
completos (sesiones, semanas, programas, días de dieta), a partir de una descripción
corta. Los bloques están en [Generar bloques con IA](#generar-bloques-con-ia). Tú los revisas, los editas y decides cuáles publicas: la IA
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

## Generar bloques con IA

Además de ejercicios y recetas, la IA puede montarte un **bloque completo** con lo que
ya hay en tu biblioteca publicada. Todo llega como **borrador** al editor de
[Bloques](bloques.md): tú lo revisas, lo editas y decides si lo publicas.

### Cómo pedir un bloque

1. Pulsa **IA** en el menú. En **Qué quieres generar** elige un tipo:
   - **Bloques de entreno**: **Sesión**, **Semana** o **Programa**.
   - **Bloques de dieta**: **Día** o **Semana**.
2. Si es para un cliente, elígelo en **Cliente (opcional)**. La IA usa sus lesiones,
   alergias, dieta y calorías, y rellena lo que falte con su perfil. **El nombre del
   cliente no se envía a la IA.**
3. Rellena los detalles.
   - **Entreno**: **Deporte** (obligatorio), **Nivel**, **Material**, **Semanas** (solo
     programas, de 2 a 16), **Días por semana**, **Minutos por sesión** y **Zonas
     lesionadas**: no se usarán ejercicios que las carguen.
   - **Dieta**: **Kcal diarias**, **Comidas al día**, **Dieta** y **Sin estos
     alérgenos**. Si lo dejas vacío y eliges un cliente, se usan sus calorías actuales.
4. Escribe el **Objetivo** y las **Notas para la IA** si quieres, y pulsa **Generar**.

![Formulario para generar un programa de entreno con IA](../img/entrenador-ia-bloques-desktop.png)

![Formulario para generar un día de dieta con IA](../img/entrenador-ia-dieta-desktop.png)

### El resultado

Cuando termina, la tarjeta de **Últimas generaciones** enseña el resumen (por ejemplo,
«Programa de 4 semanas · Gimnasio»), el cliente para el que se hizo y el botón **Abrir en
el editor**. También recibes el aviso **Generación terminada**.

![Tarjeta de un programa generado con IA](../img/entrenador-ia-bloque-resultado-desktop.png)

- Si la tarjeta dice **Revisar: N diferencias con el encargo**, ábrela para ver en qué
  se aparta de lo que pediste (por ejemplo, un salto grande de volumen entre semanas,
  más series de las habituales para el nivel o unas calorías que no llegan al
  objetivo). El borrador se guarda igualmente: ajústalo en el editor.
- La tarjeta también cuenta si ha creado **elementos nuevos** (como mucho 5) porque
  faltaba algo en tu biblioteca. Son borradores: revísalos y publícalos en la
  [Biblioteca](biblioteca.md).
- Si ha tenido que descartar propuestas, lo indica como en los ejercicios y recetas.

### Dónde queda el bloque

También puedes empezar desde **Bloques**: el botón **Generar con IA**, junto a **Nuevo
programa** (o el que toque en cada pestaña), abre el formulario con ese tipo elegido.

![Lista de programas con el botón Generar con IA y un programa con la etiqueta IA](../img/entrenador-bloques-ia-desktop.png)

Los bloques de IA llevan la etiqueta **IA** y **Borrador** en la lista y en el editor,
con el aviso «Generado con IA: revísalo antes de publicarlo».

![Programa generado con IA en el editor](../img/entrenador-bloque-ia-desktop.png)

1. Abre el bloque, revisa las semanas y las sesiones y cambia lo que haga falta.
2. Cuando esté bien, cambia el **Estado** a **Publicado** y guarda.
3. Aplícalo a un cliente desde su [Calendario](calendario.md).

Las semanas y programas **apuntan** a sus sesiones, como en cualquier bloque: si una
sesión se repite en varias semanas, al editarla cambian todas.

### Qué cuida la IA en los bloques

- **Lesiones**: no usa ejercicios que carguen las zonas lesionadas (las del encargo
  y las del cliente).
- **Alérgenos y dieta**: no usa recetas con los alérgenos excluidos ni que no
  encajen con la dieta (sin gluten, vegana…).
- **Calorías**: las raciones de cada día se **ajustan a las kcal** que pides; no las
  calcula la IA.
- Solo usa tu biblioteca publicada; las propuestas con pautas fuera de rango o con
  texto clínico (diagnósticos, low-FODMAP, «curar») se descartan.
- Lo que no es una regla de seguridad (volumen, series, días por semana) sale como
  aviso en **Revisar**, no lo descarta.

Aun así, **tú eres la revisión final**: nada llega a tus clientes hasta que lo
publicas y lo aplicas.

## Quién puede generar

El propietario y los entrenadores generan y publican. Un **asistente** también
puede generar, pero sus resultados quedan siempre como borrador para que los publique
otra persona.
