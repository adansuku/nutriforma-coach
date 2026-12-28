# Bloques: entreno y dieta reutilizables

Un **bloque** es una plantilla que montas una vez y reutilizas siempre que
quieras. Hay bloques de **entreno** y de **dieta** (estos, en
[Dieta: comidas, días y semanas](#dieta-comidas-días-y-semanas)). Los de
entreno son de tres tipos:

- **Sesión**: una lista de ejercicios con su pauta (series, repeticiones,
  tiempo, distancia…). Por ejemplo, «Fuerza A».
- **Semana**: sesiones guardadas colocadas en los días de lunes a domingo. Por
  ejemplo, «Semana base».
- **Programa**: semanas guardadas una detrás de otra. Por ejemplo, «Bloque 4
  semanas».

Las semanas y los programas **apuntan** a sus sesiones, no las copian: si
cambias «Fuerza A», cambian todas las semanas y programas que la usan. Así no
repites nunca un ejercicio.

> Los bloques se preparan aquí y se aplican desde el calendario de cada
> cliente. Ver [Calendario](calendario.md).
>
> ¿Empiezas de cero? Nutriforma tiene **plantillas** de cada deporte que
> puedes duplicar y adaptar. Ver
> [Empezar con las plantillas de tu deporte](plantillas.md).
>
> ¿Prefieres que te lo monte la IA? El botón **Generar con IA** de la lista crea un
> borrador de sesión, semana, programa o día de dieta. Ver
> [Generar bloques con IA](ia.md#generar-bloques-con-ia).

## La lista de bloques

1. Pulsa **Bloques** en el menú.
2. Elige el tipo arriba: en **Entreno**, **Sesiones**, **Semanas** o
   **Programas**; en **Dieta**, **Comidas**, **Días** o **Semanas**.
3. Para buscar uno, escribe parte de su nombre en **Buscar por nombre** (o pulsa
   **/** para ir al buscador). El desplegable **Todos los deportes** deja solo
   los de un deporte (por ejemplo, **Pádel**). Con **Gimnasio** salen también los de
   **Fuerza**, porque los dos deportes comparten el contenido de fuerza.
4. El botón **Ver plantillas de Nutriforma**, arriba a la derecha de la lista,
   abre las plantillas del mismo tipo y deporte para que las duplicues.

Cada fila enseña el nombre, el deporte, cuántos ejercicios, sesiones o semanas
tiene, y la etiqueta **Borrador** si aún no está publicado. A la derecha tienes
tres botones: **editar** (el lápiz), **duplicar** y **eliminar** (la papelera).

En los de dieta, cada fila enseña además las **kcal** y los macros (en una
semana, la **media por día**), y las etiquetas de dieta y los alérgenos de sus
recetas.

![Lista de bloques: sesiones guardadas](../img/entrenador-bloques-desktop.png)

En el móvil la lista va en una columna:

![Lista de bloques en el móvil](../img/entrenador-bloques-mobile.png)

Lo que conviene saber:

- **Duplicar** crea una copia y la abre para editarla («Copia creada: ya puedes
  editarla.»).
- Un bloque que forma parte de otra semana o programa no se puede borrar:
  verás «No se puede eliminar «Fuerza A»: forma parte de otra semana o
  programa.». Quítalo antes de esa semana o programa.

## Cómo montar una sesión

1. En **Bloques** → **Sesiones**, pulsa **Nueva sesión**.
2. En **Datos del bloque**, escribe el **Nombre** y elige el **Deporte** y el
   **Tipo de sesión**. Si quieres, añade **Etiquetas** (separadas por comas) y
   una **Descripción**.
3. Al lado (debajo, en pantallas estrechas) está la **Biblioteca de
   ejercicios**. Escribe en el buscador
   (por ejemplo, «sentadilla») y pulsa **Añadir** en el ejercicio que quieras.
   - Pulsa **Enter** para añadir el primero de la lista. La biblioteca se queda
     abierta para seguir añadiendo.
   - Con un deporte elegido, **Solo de Gimnasio** (o del deporte que sea) enseña
     solo sus ejercicios (los de gimnasio y los de fuerza). Púlsalo para ver todos.
   - Pulsa **Esc** o la **X** para cerrarla y **Añadir ejercicio** para
     abrirla otra vez.
4. Rellena la pauta de cada ejercicio en su fila. Los campos dependen del
   deporte: en gimnasio ves series, repeticiones, peso, RIR, RPE y descanso; en
   trail, series, repeticiones, duración, distancia, RPE, desnivel, ritmo y zona
   de pulso; en boxeo, asaltos, trabajo y descanso. La
   duración va en **minutos**, salvo en los deportes que trabajan por segundos
   (como el boxeo), donde va en **segundos**. **Intensidad** y **Notas** están
   siempre.
5. Ordena los ejercicios con las flechas **↑** y **↓** de cada fila, o con
   **Alt + ↑ / ↓** cuando estás en un campo de la fila. El botón de **copiar**
   duplica la fila y la **papelera** la quita.
6. Pulsa **Guardar** (o **⌘ S** en Mac, **Ctrl + S** en Windows). Verás
   ««Fuerza A» guardado.» y sigues en el editor.

![Editor de la sesión «Fuerza A» con la biblioteca abierta](../img/entrenador-bloque-sesion-desktop.png)

## Cómo montar una semana con 4 sesiones en menos de un minuto

No añades ejercicios uno a uno: colocas sesiones ya guardadas, varias de golpe.

1. En **Bloques** → **Semanas**, pulsa **Nueva semana** y escribe el nombre
   (por ejemplo, «Semana base»).
2. En **Sesiones guardadas**, marca en **Añadir en** los días que quieras: por
   ejemplo **L**, **X** y **V**.
3. Pulsa **Añadir** en la sesión (por ejemplo, «Fuerza A»). Aparece una vez en
   cada día marcado y los días se desmarcan solos.
4. Repite con otra sesión: marca **J** y pulsa **Añadir** en «Fuerza B».
5. Pulsa **Guardar**.

Si pulsas **Añadir** sin marcar ningún día, la web te lo recuerda: «Marca al
menos un día para añadir la sesión.». Para añadir a un solo día, también puedes
pulsar el **+** de su columna: marca ese día y te lleva al buscador.

Abajo ves los siete días, de **Lunes** a **Domingo**. Un día sin sesiones pone
**Descanso**. En cada sesión, las flechas la ordenan dentro del día y la
papelera la quita.

![Editor de la semana «Semana base», con cuatro sesiones](../img/entrenador-bloque-semana-desktop.png)

## Cómo encadenar semanas en un programa

1. En **Bloques** → **Programas**, pulsa **Nuevo programa** y escribe el nombre
   (por ejemplo, «Bloque 4 semanas»).
2. En **Semanas y programas**, escribe en **Repetir ×** cuántas
   veces seguidas quieres la semana (por ejemplo, **4**).
3. Pulsa **Añadir** en la semana («Semana base»). Se añade cuatro veces, con
   las etiquetas **Semana 1**, **Semana 2**, **Semana 3** y **Semana 4**.
4. Añade más semanas si quieres (una de descarga, por ejemplo) y ordénalas con
   las flechas. Las etiquetas se recalculan solas.
5. Pulsa **Guardar**.

También puedes meter un programa dentro de otro: ocupa tantas semanas como
dure.

![Editor del programa «Bloque 4 semanas»](../img/entrenador-bloque-programa-desktop.png)

## Dieta: comidas, días y semanas

Los bloques de dieta se montan con las recetas de tu
[biblioteca](biblioteca.md#tus-recetas). Hay tres tipos:

- **Comida**: unas recetas con sus raciones. Por ejemplo, «Desayuno
  pre-entreno».
- **Día**: las comidas de un día tipo, por franjas (desayuno, comida, cena y
  merienda). Por ejemplo, «Día de entreno».
- **Semana**: días guardados colocados de lunes a domingo. Por ejemplo,
  «Semana de dieta base».

Las kcal y los macros los **calcula Nutriforma** cada vez que cambias algo:
no tienes que sumar nada.

![Lista de bloques de dieta: días tipo con sus kcal y macros](../img/entrenador-bloques-dieta-desktop.png)

### Cómo montar un día de dieta por franjas

1. En **Bloques** → **Dieta** → **Días**, pulsa **Nuevo día** y escribe el
   **Nombre** (por ejemplo, «Día de entreno»).
2. En **Franjas del día** tienes cuatro: **Desayuno**, **Comida**, **Cena** y
   **Merienda**. Pon la **Hora** de cada una si quieres.
3. En una franja, pulsa **Añadir receta**. Se abre la **Biblioteca de
   recetas** ya filtrada por esa franja (salen también las recetas sin
   franja). Busca y pulsa **Añadir**; **Enter** añade la primera.
4. Ajusta las **raciones** de cada receta con **−** y **+** (de 0,25 en
   0,25) o escribe el número. A la derecha ves las kcal de esa fila.
5. ¿Ya tienes una comida guardada? Pulsa **Añadir comida guardada** en la
   franja y elige la comida: sus recetas se **copian** en esa franja. Si luego
   cambias la comida guardada, este día no cambia.
6. Pulsa **Guardar** (o **⌘ S** / **Ctrl + S**).

Una franja puede quedarse vacía («Sin recetas en esta franja.»).

![Editor del día «Día de entreno»: franjas, totales, objetivo y desviación](../img/entrenador-bloque-dia-desktop.png)

### Los totales, el objetivo y la desviación

En el panel **Totales** (a la derecha; debajo de las franjas en el móvil)
ves:

- El **Total del día** en kcal, y los gramos de **Proteína**, **Hidratos**,
  **Grasa** y **Fibra**. Cada franja enseña también su propio total.
- Una **barra de colores** con el reparto de las kcal entre proteína,
  hidratos y grasa.
- **Incompleto**, si alguna receta no tiene kcal: el total real es mayor.

Se actualizan solos un momento después de cada cambio.

En **Objetivo del día** escribe las **Kcal** y, si quieres, los gramos de
proteína, hidratos o grasa que buscas (por ejemplo, 2 000 kcal y 140 g de
proteína). El objetivo se guarda con el día. Encima verás, para cada valor,
cuánto te desvías:

| Aviso | Qué significa |
|---|---|
| **En objetivo** (verde) | A un 5 % o menos del objetivo. |
| **Cerca** (ámbar) | Entre un 5 % y un 10 %. |
| **Lejos** (rojo) | A más de un 10 %. |

Por ejemplo, «Kcal: 1.840 de 2.000 kcal · −8 %» sale como **Cerca**. Estos
márgenes son provisionales: los revisaremos con el equipo de nutrición.

![Totales de un día en el móvil, con la desviación del objetivo](../img/entrenador-bloque-dia-totales-mobile.png)

### Escalar a un objetivo de kcal

Si el día está bien pero te sobran o faltan kcal, no cambies receta a
receta:

1. Guarda primero los cambios. Con cambios sin guardar el botón está
   desactivado («Guarda los cambios antes de escalar.»).
2. En **Escalar a objetivo**, escribe las **Kcal objetivo** (de entrada, las
   de tu objetivo; si no tiene, las que suma ahora).
3. Elige **En una copia** (lo normal: se crea una copia en borrador y se
   abre, y el original no cambia) o **Este bloque** (cambia este mismo).
4. Pulsa **Escalar**. Nutriforma ajusta las raciones de todas las recetas
   para llegar a esas kcal, y el objetivo de la copia pasa a ser ese.

Funciona igual en las comidas. Las semanas no se escalan: escala sus días.

### Cómo montar una comida

1. En **Bloques** → **Dieta** → **Comidas**, pulsa **Nueva comida** y escribe
   el nombre.
2. Si quieres, elige la **Franja** (por ejemplo, Desayuno): se aplica a todas
   las recetas de la comida.
3. Pulsa **Añadir receta**, ajusta las raciones y, si hace falta, escribe
   **Notas** en cada receta (sustituciones, preparación…).
4. Pulsa **Guardar**.

Tiene el mismo panel de **Totales**, **Objetivo de la comida** y **Escalar a
objetivo** que un día.

![Editor de la comida «Desayuno pre-entreno»](../img/entrenador-bloque-comida-desktop.png)

### Cómo montar una semana de dieta

1. En **Bloques** → **Dieta** → **Semanas**, pulsa **Nueva semana de dieta**
   y escribe el nombre.
2. En **Días guardados**, marca en **Añadir en** los días: por ejemplo de
   **L** a **V**.
3. Pulsa **Añadir** en el día tipo («Día de entreno»). Se coloca en cada día
   marcado.
4. Repite con otro día tipo para el fin de semana: marca **S** y **D** y
   pulsa **Añadir** en «Día de descanso».
5. Pulsa **Guardar**.

Cada día de la semana lleva **un solo** día tipo: si marcas uno que ya tiene,
se sustituye y la web te lo dice. Como en las semanas de entreno, la semana
**apunta** a sus días: si cambias «Día de entreno», cambia en todas las
semanas que lo usan.

En **Totales** ves la **Media diaria** de la semana y el total de la semana.
El **Objetivo diario** se compara con esa media.

![Editor de la semana «Semana de dieta base»](../img/entrenador-bloque-dieta-semana-desktop.png)

## Fijar los ejercicios o las recetas

En el editor de una sesión, una comida o un día de dieta, desmarca **El cliente
puede cambiar ejercicios/recetas** si quieres que tu cliente no pueda usar
**Cambiar**. Por defecto está marcada. Se aplica a lo que pongas en el calendario
desde entonces; lo que ya estaba se cambia [en el
calendario](calendario.md#impedir-que-el-cliente-cambie-ejercicios-o-recetas).

## Guardar sin perder nada

- Mientras tengas cambios sin guardar, abajo verás **Cambios sin guardar**.
  Si intentas salir de la página, la web te pregunta «Tienes cambios sin
  guardar. ¿Salir sin guardar?».
- **Cancelar** vuelve a la lista sin guardar.
- Si alguien de tu equipo guarda el mismo bloque mientras lo editas, al
  guardar verás **Este bloque ha cambiado mientras lo editabas**. Tus cambios
  siguen en pantalla: anota lo que necesites y pulsa **Recargar** para ver la
  versión actual.
- Si falta algo (por ejemplo, el nombre), verás «No se ha podido guardar:» con
  lo que hay que corregir, y tus filas siguen ahí.

## Qué puede hacer cada rol

| Rol | En los bloques |
|---|---|
| **Propietario** | Todo: crea, edita, publica, duplica y elimina cualquier bloque. |
| **Entrenador** | Crea, edita y duplica. Publica y elimina los bloques que creó él. |
| **Asistente** | Crea, duplica y edita borradores. No ve el **Estado** («Se guarda como borrador: un entrenador lo publicará.») ni **Eliminar**. |

Si intentas algo que tu rol no permite, verás «No tienes permiso para esto».

## Atajos de teclado

| Tecla | Qué hace |
|---|---|
| **/** | Abrir el buscador (en la lista y en el editor). |
| **Enter** (en el buscador del editor) | Añadir el primer resultado. |
| **Esc** | Cerrar el buscador del editor. |
| **Alt + ↑ / ↓** | Subir o bajar la fila en la que estás. |
| **⌘ S** / **Ctrl + S** | Guardar el bloque. |

Los ejercicios de tus sesiones y las recetas de tus comidas y días salen de
tu [biblioteca](biblioteca.md).
