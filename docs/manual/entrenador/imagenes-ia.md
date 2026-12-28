# Imágenes con IA de tus recetas y ejercicios

Genera la foto de una receta o de un ejercicio con IA, con el estilo que has definido en
[Estilos de imagen](estilos-imagen.md). **Nada cambia solo**: cada imagen llega como un
**borrador** y el elemento mantiene su imagen hasta que tú la apruebas.

Necesitas un estilo de imagen activo para el tipo de elemento (el tuyo o, si no tienes, el
global de Nutriforma). Si no hay ninguno, el panel te lo avisa y te lleva a **Ver estilos de imagen**.

## Cómo generar la imagen de una receta o un ejercicio

1. En **Biblioteca**, abre la receta o el ejercicio (tiene que ser tuyo, no del catálogo de Nutriforma).
2. En el panel **Imagen con IA**, mira el **Estilo**, el **Coste por imagen** y el **Presupuesto del mes**.
3. Si quieres, escribe una **Nota para la imagen** (por ejemplo «más luz natural»). Se añade al estilo.
4. Pulsa **Generar imagen**.

![Ficha de un ejercicio con el panel Imagen con IA y un borrador pendiente](../img/entrenador-imagenes-ficha-desktop.png)

La imagen pasa de **En cola** a **Generando** y acaba como **Pendiente de revisar**; la página se
actualiza sola. Solo puede haber una en marcha por elemento. Debajo ves las últimas 6.

## Revisar un borrador

En cada borrador tienes:

- **Aprobar**: el elemento pasa a usar esa imagen (con el crédito «IA · proveedor modelo») y los
  deportistas la ven en la app. Te pide confirmar porque sustituye la imagen actual; **la anterior
  se conserva guardada**.
- **Descartar**: el elemento sigue con su imagen.
- **Regenerar con una variación**: escribe qué cambiar (hasta 200 caracteres) y se genera otra
  imagen. El borrador anterior sigue ahí para comparar; al aprobar uno, el resto de borradores de
  ese elemento se descartan.

Si falla, la tarjeta dice **Fallida** con el motivo. El sistema reintenta solo hasta 2 veces si el
proveedor falla un momento; después, vuelve a pulsar **Generar imagen**.

## Generar las de muchos elementos a la vez

En la lista de **Recetas** o de **Ejercicios**, pulsa **Generar imágenes de los que no tienen foto**.
Respeta los filtros que tengas puestos. Antes de generar ves un resumen.

![Resumen antes de generar un lote de imágenes](../img/entrenador-imagenes-lote-desktop.png)

- **Sin foto y libres**: los que no tienen imagen ni una generación en marcha o un borrador pendiente.
- **Se generarán**: como mucho **50 por lote**; si quedan más, vuelve a lanzar la acción.
- **Coste estimado** y **Presupuesto restante**: si el presupuesto no alcanza para todos, se dejan fuera los que sobran.

Pulsa **Generar N imágenes**. Los resultados aparecen en **Borradores de imagen**.

## Borradores de imagen

Pulsa **Borradores de imagen** en la cabecera de la lista (el número es lo que tienes pendiente).
Los borradores salen agrupados por lote.

![Borradores de imagen por lote y sueltos](../img/entrenador-imagenes-borradores-desktop.png)

Cada tarjeta tiene **Aprobar** y **Descartar**. **Aprobar el lote** y **Aprobar todos** aprueban de una
vez los que puedes revisar; los demás se saltan y se te avisa.

## El presupuesto mensual

Las imágenes tienen un presupuesto **en dólares** al mes por organización (de serie 5 US$,
*provisional*). Cuenta lo generado, en marcha o en cola del mes natural, aunque lo descartes, y también
las vistas previas de los estilos. Sin
presupuesto no se genera nada hasta el mes siguiente. Es independiente del uso de la IA de texto. Con
el **proveedor de prueba** (entornos sin clave) el coste es 0.

## Quién puede hacerlo

| Rol | Generar | Aprobar o descartar |
|---|---|---|
| **Propietario** y **Entrenador** | Sí | Sí |
| **Asistente** | Solo elementos en borrador | Solo los elementos que puede editar (no uno publicado) |

Los elementos del catálogo de Nutriforma solo los gestiona el equipo de Nutriforma.
