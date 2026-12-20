# Calendario: planificar a un cliente con tus bloques

El calendario de un cliente es donde pones sus sesiones de entreno y sus comidas
día a día. Lo normal es no escribirlas una a una: **aplicas un bloque** (una
sesión, una semana, un programa de 4 semanas, un día de dieta…) y el calendario
se rellena. Lo que pones lo ve tu cliente en su app al momento.

Necesitas antes tus [bloques](bloques.md) y un cliente activo (que ya haya
aceptado tu invitación, ver [Tus clientes](clientes.md)).

## Cómo abrir el calendario de un cliente

1. En el menú, pulsa **Calendario** y elige al cliente (hay buscador). O abre su
   ficha y pulsa **Calendario**.

![Elegir el cliente](../img/entrenador-calendario-clientes-desktop.png)

2. Verás su semana. Arriba: su nombre, sus etiquetas de dieta y alergias, y los
   botones **Aplicar bloque**, **Semana**, **Deshacer**, **Historial**,
   **Exportar PDF** y **Bloques**, que abre tus **Bloques guardados** en un panel lateral. En
   pantallas muy anchas (desde 1536 px) ese panel está siempre visible a la
   derecha.

![Semana de un cliente sin plan](../img/entrenador-calendario-vacio-desktop.png)

## Cómo planificar 4 semanas en menos de 3 minutos

1. En **Bloques guardados**, busca tu programa («Bloque 4 semanas») y pulsa
   **Aplicar**. También puedes aplicar una [plantilla de
   Nutriforma](plantillas.md) sin duplicarla: en las capturas, a un jugador de
   pádel se le aplica «Pretemporada de pádel (4 semanas)».
2. Revisa la **fecha de inicio** (por defecto, el día que tienes abierto; elige
   un lunes si el bloque es una semana) y pulsa **Ver vista previa**.

![Aplicar un bloque](../img/entrenador-calendario-aplicar-desktop.png)

3. La **vista previa** te dice qué se va a crear y qué hay ya en esas fechas.
   Nada se escribe todavía.

![Vista previa](../img/entrenador-calendario-vista-previa-desktop.png)

4. Pulsa **Confirmar**. El calendario muestra las sesiones y un aviso con
   **Deshacer**.

![Semana de un jugador de pádel con el programa aplicado: «Pretemporada de pádel (4 semanas)»](../img/entrenador-calendario-semana-desktop.png)

5. Para la dieta, pulsa **Dieta** en el filtro, elige por ejemplo «Semana de
   dieta base», **Aplicar**, elige **Hasta…** con la fecha final y repite la
   vista previa y **Confirmar**.

## Aplicar un bloque con más detalle

- **Rango**: **Solo este día**, **Toda la semana** o **Hasta…** una fecha.
- **Días de la semana**: marca solo los días que quieras (por ejemplo, de lunes a
  viernes).
- **Reemplazar** (por defecto) sustituye lo que había; **Añadir** lo deja y suma.
- Si el bloque es **una comida**, elige también la **franja** (desayuno, comida…).
- También puedes **arrastrar** un bloque del panel hasta un día. Se abre el mismo
  paso con la fecha puesta. Con el ratón es opcional: el botón **Aplicar**
  siempre está.
- La vista previa avisa de **conflictos** (lo que ya hay), de **avisos** (una
  receta que no encaja con su dieta, un deporte distinto) y **bloquea** el
  paso si una receta lleva un **alérgeno** del cliente: **Confirmar** no se
  activa hasta que cambies el bloque.
- Lo que el cliente **ya marcó como hecho** nunca se borra, ni al reemplazar ni
  al deshacer; el aviso te dice cuántos se han conservado.

## Deshacer y historial

**Deshacer** quita la última operación y, si pulsas otra vez, la anterior.
**Historial** muestra las últimas 20 (qué bloque, qué fechas, cuántas sesiones y
comidas) y permite **Reaplicar** una.

Los ajustes que decides al revisar un check-in también quedan aquí como **Ajuste
semanal**, y se deshacen igual (ver
[Revisar los check-ins](checkins.md#cómo-deshacer-un-ajuste)).

## Semana, mes y filtros

- **Semana** (de lunes a domingo) y **Mes** se cambian arriba. En el mes, pulsa un
  día para abrir su semana.
- **Todo / Entreno / Dieta** muestran solo lo que te interesa.
- Cada día de dieta suma sus **calorías** y las compara con el objetivo del plan
  (**En objetivo**, **Cerca**, **Lejos**; son umbrales provisionales).
- En el móvil, los días van uno bajo otro y los bloques están en el botón
  **Bloques**.

![Vista de mes](../img/entrenador-calendario-mes-desktop.png)

![Semana en el móvil](../img/entrenador-calendario-semana-mobile.png)

## Copiar una semana

En el menú **Semana**:

- **Duplicar semana**: la copia en la semana siguiente.
- **Copiar semana a…**: elige «las próximas N semanas» o las fechas concretas.
- **Borrador del motor**: pide al motor de Nutriforma una semana según el perfil
  del cliente (lesiones, dieta, alergias). Es un borrador: lo ves en la vista
  previa y lo confirmas.

Todas pasan por la vista previa y se pueden deshacer.

## Mover sesiones y comidas

En cada tarjeta, **Mover a…** pide el día nuevo. Las flechas **↑ / ↓** cambian el
orden dentro del día. También puedes arrastrar la tarjeta a otro día. Lo ya
hecho por el cliente no se mueve.

## Cambiar una sesión o una comida

- **Editar** una sesión abre su página: nombre, deporte, notas y ejercicios,
  igual que en el editor de bloques. Ahí están **Guardar como bloque** (crea un
  borrador en tu biblioteca) y **Borrar sesión**.

![Editar una sesión](../img/entrenador-calendario-sesion-desktop.png)

- **Editar** una comida abre una ventana: receta (con buscador), raciones,
  franja, hora y notas. Si la receta tiene un alérgeno del cliente, no te deja
  guardar.
- En un día con comidas, **Guardar día como bloque** lo guarda como día de dieta
  en tu biblioteca.
- Lo que el cliente ya marcó como hecho se puede editar, pero no borrar.

## Impedir que el cliente cambie ejercicios o recetas

Al editar una sesión o una comida, desmarca **El cliente puede cambiar
ejercicios/recetas** y guarda. Por defecto está marcada. Para que salga así
desde el principio, desmárcala en el [bloque](bloques.md).

## Ver qué ha contado tu cliente

En la semana, las tarjetas de sesión muestran **Omitida**, el esfuerzo (**RPE**,
de 1 a 10) y un icono de bocadillo si ha escrito un comentario.

![Semana con sesiones hechas y omitidas](../img/entrenador-calendario-comentarios-desktop.png)

Para contestarle, pulsa **Comentar** en la tarjeta: se abre la conversación con esa sesión enlazada (ver [Mensajes](mensajes.md)).

Para leerlo entero, edita la sesión (en las ya hechas, **Ver comentarios**). Arriba
aparece **Lo que cuenta el cliente**.

![Sesión con la valoración del cliente](../img/entrenador-calendario-valoracion-desktop.png)

## Imprimir el plan: exportar PDF

Para dar o imprimir el plan de un cliente, pulsa **Exportar PDF** en el calendario
(también está en su [ficha](clientes.md#la-ficha-de-un-cliente)). Pueden hacerlo el
propietario, el entrenador del cliente y los asistentes que lo tienen asignado, con
el calendario editable o en solo lectura.

1. Pulsa **Exportar PDF**. Se abre una ventana con las fechas y el contenido.
2. Elige las **Fechas**: **Esta semana**, **4 semanas desde este lunes** u **Otras
   fechas** (el primer y el último día, hasta **92 días**).
3. Elige el **Contenido**: **Entreno y dieta**, **Solo entreno** o **Solo dieta**.
   Con la dieta va también la lista de la compra de cada semana.
4. Pulsa **Crear PDF**.

![Exportar PDF: fechas y contenido](../img/entrenador-exportar-pdf-desktop.png)

**Si son 7 días o menos**, el PDF sale al momento: ves la tarjeta con **Listo**, el
botón **Abrir PDF** (se abre en otra pestaña, listo para imprimir) y **Descargar**.

![Tarjeta con el PDF listo](../img/entrenador-exportar-pdf-listo-desktop.png)

**Si son más de 7 días**, la tarjeta dice **Preparando** y puedes cerrar la ventana:
cuando el PDF esté listo te llega el aviso **El PDF de (cliente) está listo** en tus
[avisos](avisos.md) (la campana del panel). Si prefieres esperar, la tarjeta se
actualiza sola y enseña **Abrir PDF** al terminar. Suele tardar menos de un minuto.

El PDF queda disponible **7 días** («Disponible hasta el…»). Pasado ese tiempo
dice «Este PDF ya no está disponible»: crea otro con el plan actual.

### Qué lleva el PDF

Es un documento A4 que se lee bien en blanco y negro:

- **Cabecera**: el cliente, su entrenador, la organización, las fechas y su objetivo.
- **Cada día**, con casillas para marcar: sus sesiones con los ejercicios y su pauta
  (con las métricas de su deporte) y sus comidas con la receta, las cantidades, las
  calorías y los macros. Al final de cada día, sus totales.
- **Lista de la compra**: los gramos de cada alimento, por semana, al final, si
  incluyes la dieta.
- **Pie**: la fecha en que se generó y «página X de Y».

![Primera página del PDF](../img/entrenador-pdf-plan-desktop.png)

Dos cosas que conviene saber:

- **Comidas con un alérgeno del cliente.** Si una receta lleva algo a lo que el
  cliente es alérgico, el PDF solo pone «No incluida: contiene (alérgeno)». No
  imprime la receta, ni cantidades, y no cuenta en los totales ni en la compra.
- **Planes que se solapan.** Cada día usa el plan que empezó más tarde; lo que puso
  el motor automático de los otros planes se omite, y lo que pusiste tú siempre sale.

Si no hay nada planificado en las fechas, verás «No hay nada planificado en esas
fechas» y no se crea ningún PDF. Si falla, la tarjeta lo dice y ofrece **Intentar de
nuevo**.

## Quién puede hacer qué

| | Propietario | Entrenador | Asistente |
|---|---|---|---|
| Ver el calendario | todos los clientes | los suyos | los que tiene asignados |
| Aplicar, copiar, mover, editar y deshacer | sí | sus clientes | no (solo lectura) |
| Exportar PDF | todos los clientes | los suyos | los que tiene asignados |

## Cuándo el calendario es de solo lectura

- Si el cliente tiene los **planes automáticos** (los gestiona el motor), ves un
  aviso y no hay botones para cambiar nada.
- Si eres **asistente**, ves el calendario sin botones de cambio.
- Si el cliente solo está **invitado** o está **archivado**, vuelves a su ficha
  con un aviso: no tiene calendario.
