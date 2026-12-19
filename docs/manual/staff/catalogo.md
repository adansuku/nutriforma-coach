# Catálogo: recetas, alimentos y ejercicios

El catálogo es lo que la app usa para montar los planes. **Solo lo publicado llega a
los usuarios**: un borrador no aparece en ningún plan.

Las tres secciones funcionan igual:

- Filtros arriba (**Todos**, **Publicados**, **Borradores** y, según la sección,
  otros).
- Un botón verde para crear uno nuevo.
- Pulsar un elemento abre su formulario para editarlo; dentro está **Eliminar**.

## Recetas

1. Pulsa **Recetas** en el menú. Cada tarjeta muestra la foto, el estado, las
   calorías, la proteína, la fibra y las etiquetas.
2. Filtra con **Todas**, **Publicadas**, **Borradores**, **Fermentados** o **Alta fibra**.
3. Para crear una, pulsa **Nueva receta** y rellena:
   - **Nombre**, **Raciones** y **Preparación**.
   - La imagen: **Origen de la imagen** (banco, propia o IA), **URL de la imagen**
     (solo `https`, formato 16:9) y **Crédito**.
   - **Valores nutricionales (por ración)**: calorías, proteína, hidratos, grasa y fibra.
   - **Etiquetas**: marca las que apliquen (por ejemplo, **Vegetariano**,
     **Fermentado** o **Alta fibra**).
   - **Estado**: **Borrador** o **Publicado**.
4. Pulsa **Crear receta** (o **Guardar cambios** si estás editando).

![Catálogo de recetas](../img/staff-recetas-desktop.png)

## Alimentos

Los alimentos son los ingredientes de las recetas, con sus macros por 100 g.

1. Pulsa **Alimentos** en el menú. La tabla muestra calorías, proteína, hidratos,
   grasa, fibra y estado.
2. Para crear uno, pulsa **Nuevo alimento** y rellena **Nombre**, **Fuente** (USDA,
   BEDCA, Open Food Facts o propia), los **Macros (por 100 g)**, **Alérgenos**,
   **Unidad casera** (por ejemplo, «1 huevo = 60 g») y **Estado**.
3. Pulsa **Crear alimento**. Para editar uno existente, pulsa su nombre.

![Catálogo de alimentos](../img/staff-alimentos-desktop.png)

## Ejercicios

1. Pulsa **Ejercicios** en el menú. Cada tarjeta muestra el deporte, el grupo
   muscular, el nivel y el material.
2. Filtra por estado (**Todos**, **Publicados**, **Borradores**) o por deporte:
   **Gimnasio**, **Trail**, **Running**, **Fuerza**, **Boxeo**, **Pádel**,
   **Hyrox**, **CrossFit**, **Ciclismo**, **Natación** y **General**. El filtro
   **Gimnasio** enseña también los ejercicios de **Fuerza**: los dos deportes
   comparten ese catálogo, sin duplicar nada. El filtro **Fuerza**, en cambio, solo
   enseña los de fuerza.

![Catálogo de ejercicios con los filtros por deporte](../img/staff-ejercicios-desktop.png)

3. Para crear uno, pulsa **Nuevo ejercicio** y rellena:
   - **Nombre**, imagen o **URL del vídeo**.
   - **Tipo**: fuerza, cardio, movilidad o **técnica** (para ejercicios técnicos,
     como combinaciones de saco o golpes de pádel).
   - **Deporte**: elige uno de los once de la lista, o déjalo vacío si sirve para
     cualquiera.
   - **Nivel**, **Material** y **Grupo muscular / patrón**: elige cada uno en su
     desplegable (por ejemplo, **Pierna** o **Cuerpo completo**).
   - **Instrucciones**: cómo se hace, un paso por línea. La app los numera en el
     detalle del ejercicio.
   - **Métricas de prescripción**: marca cómo se pauta el ejercicio. Por ejemplo,
     en boxeo **Asaltos / rondas**, **Trabajo (s)** y **Descanso (s)**; en fuerza
     **Series**, **Repeticiones** y **Peso (kg)**. Puedes no marcar ninguna.
   - **Estado**: **Borrador** o **Publicado**.
4. Pulsa **Crear ejercicio** (o **Guardar cambios** si estás editando).

![Formulario de un ejercicio nuevo, con el deporte y las métricas](../img/staff-ejercicio-nuevo-desktop.png)

> Cada deporte solo admite sus métricas. Si marcas una que no le corresponde (por
> ejemplo, **Potencia (W)** en boxeo), al guardar verás un aviso y tendrás que
> quitarla.

### Qué ejercicios usa la app para crear planes

La app crea planes de entreno automáticos solo para **Gimnasio**, **Trail**,
**Running** y **Fuerza**. **Gimnasio** se planifica igual que **Fuerza** (sesiones de
fuerza, con series, repeticiones y descanso) y usa los mismos ejercicios. A quien
practica otro deporte y no tiene entrenador le crea un plan general de fuerza. Para
esos planes elige ejercicios publicados de esos cuatro deportes, de **General** o sin
deporte. Los ejercicios de boxeo, pádel, Hyrox, CrossFit, ciclismo y natación están en
el catálogo para que los entrenadores planifiquen a mano, pero no entran en los
planes automáticos.
