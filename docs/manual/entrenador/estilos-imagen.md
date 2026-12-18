# Estilos de imagen: cómo se verán las imágenes con IA

Un **estilo de imagen** es la «receta visual» con la que se generarán las fotos de
tus recetas y ejercicios: qué proveedor y modelo las dibuja, cómo describes el
ambiente y qué encuadre llevan. Con un estilo activo, todas tus imágenes comparten
la misma identidad. Aquí lo defines y lo pruebas con una **vista previa** antes de
usarlo.

> Con un estilo activo ya puedes generar las imágenes de tus recetas y ejercicios:
> mira [Imágenes con IA](imagenes-ia.md).

Solo el **propietario** de la organización ve esta sección. Si eres entrenador o
asistente y abres la dirección a mano, verás un aviso de acceso denegado (error 403).

## Dónde está

1. Pulsa **Ajustes** en el menú.
2. En la tarjeta **Estilos de imagen**, pulsa **Configurar estilos**.

![Ajustes con la tarjeta Estilos de imagen](../img/entrenador-estilos-imagen-ajustes-desktop.png)

## La lista de estilos

![Estilos de imagen: el que se usa ahora, el coste del mes y tus estilos](../img/entrenador-estilos-imagen-desktop.png)

- **Se usa ahora** muestra, para **Recetas** y para **Ejercicios**, el estilo que
  tendrán las nuevas imágenes: **Tu estilo**, el **Estilo global de Nutriforma** o
  **Ninguno**. Si no tienes uno activo de ese tipo, se usa el global; si tampoco hay
  global, las imágenes no comparten estilo.
- **Vistas previas este mes** suma el coste estimado de tus vistas previas del mes
  (las fallidas no cuentan).
- **Tus estilos** son tarjetas con el nombre, el tipo, el encuadre, el proveedor y
  la miniatura de la última vista previa. La etiqueta **Activo** marca el que se usa.
- **Estilos globales de Nutriforma** son los del equipo de Nutriforma, de solo
  lectura.

## Cómo crear un estilo

1. En la lista, pulsa **Nuevo estilo**.
2. Rellena el formulario y pulsa **Crear estilo**.

![Formulario de nuevo estilo de imagen](../img/entrenador-estilos-imagen-nuevo-desktop.png)

| Campo | Qué hace |
|---|---|
| **Nombre** | Cómo lo reconoces en la lista. |
| **Para** | **Recetas** o **Ejercicios**. Un estilo vale para un solo tipo. |
| **Activo** | Es el que se usa para las nuevas imágenes de ese tipo. Solo puede haber uno activo por tipo: al activar uno, se desactiva el anterior. |
| **Proveedor** | Quién genera la imagen: **fal.ai** u **OpenAI**. Hay también un **Proveedor de prueba**, sin coste. |
| **Modelo** | El modelo del proveedor. Cada opción muestra su precio estimado por imagen. |
| **Encuadre** | La proporción: horizontal 16:9 (la de las imágenes del catálogo), 4:3, cuadrada 1:1 o vertical 3:4 y 9:16. |
| **Prompt base** | Describe el estilo común: luz, fondo, encuadre y ambiente (hasta 2000 caracteres). El nombre de la receta o del ejercicio se añade solo. |
| **Prompt negativo** | Lo que **no** debe salir, por ejemplo «texto, marcas de agua». Opcional. |
| **URL de estilo (LoRA)** | Dirección `https` de unos pesos de estilo. Solo la usa fal.ai con el modelo `fal-ai/flux-lora`. Opcional. |
| **Semilla** | Con la misma semilla y el mismo prompt salen imágenes parecidas. Vacía, sale una distinta cada vez. OpenAI la ignora. |
| **Imágenes de referencia** | Hasta 4 imágenes (PNG, JPEG o WebP, de hasta 5 MB). Se guardan como referencia visual para el equipo; **de momento no se envían al proveedor**. Pulsa **Quitar** para borrar una. |

## Cómo probar un estilo con una vista previa

La vista previa genera **una imagen de muestra** con tu estilo y una receta o un
ejercicio de tu biblioteca, para que veas el resultado antes de activarlo.

1. En la lista, abre el estilo.
2. Si has cambiado algo en el formulario, pulsa **Guardar cambios** antes: la vista
   previa usa el estilo guardado.
3. En el panel **Vista previa**, mira el **Coste estimado** y elige la **Receta de
   muestra** (o el **Ejercicio de muestra**).
4. Pulsa **Generar vista previa**.

![Editar un estilo: formulario y vista previa terminada](../img/entrenador-estilos-imagen-editar-desktop.png)

La vista previa pasa de **En cola** a **Generando** y, al acabar, a **Terminada**
con su imagen. La página se actualiza sola cada pocos segundos. Debajo ves las
últimas 6, con el modelo, el coste y la semilla. Solo puede haber una en marcha por
estilo: si pulsas otra vez, te avisa de que espere.

Si falla, sale **Fallida** con el motivo («El proveedor de imágenes no ha podido
generar la imagen», «El elemento de muestra ya no existe» o «La vista previa no ha
terminado a tiempo»). Vuelve a probar.

### El proveedor de prueba

Si el proveedor del estilo aún no está conectado en este entorno, verás el aviso
**Proveedor de prueba: falta FAL_KEY** (o `OPENAI_API_KEY`) y **La vista previa será
una imagen de prueba, sin coste**. El resultado es un degradado de colores, no una
foto real: sirve para comprobar el flujo, no el aspecto del estilo.

### El coste

El **Coste estimado** es el precio por imagen del modelo elegido. Es un valor
**estimado** y provisional, que puede variar. Cada vista previa lo guarda y la lista
suma el del mes. Las vistas previas gastan del mismo presupuesto mensual que las imágenes de tus
recetas y ejercicios; si se agota, tampoco se pueden generar: ver [Imágenes con IA](imagenes-ia.md).

## Cómo editar o eliminar un estilo

- Abre el estilo, cambia lo que quieras y pulsa **Guardar cambios**.
- **Eliminar** (arriba a la derecha) borra el estilo y sus vistas previas, tras
  pedirte confirmación. No se puede deshacer. Si ya hay imágenes de recetas o
  ejercicios hechas con él, no se puede eliminar (perderían su foto): quítale
  **Activo** para dejar de usarlo.

## Quién puede usarlo

| Rol | Estilos de imagen |
|---|---|
| **Propietario** | Crea, edita, prueba y elimina. |
| **Entrenador** y **Asistente** | No tienen acceso (error 403). |
