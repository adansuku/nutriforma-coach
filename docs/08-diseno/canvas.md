# Canvas — composición de cada pantalla

**Versión 1.0 — 2026-10-25.** El canvas *Nutriforma — Rediseño claro* es privado
y no se puede abrir desde el repo. Este documento vuelca su estructura para que
el diseño no dependa de un enlace. Los tokens están en
[`sistema-visual.md`](sistema-visual.md); aquí solo hay composición y orden.

Convención: las pantallas se leen de arriba abajo. «Bloque» = tarjeta o grupo
con separación de 16. Márgenes laterales 20.

## 1. Bienvenida y acceso (`login.tsx`)

1. Marca: cuadro `green` de 56 con «N» 26 en `onGreen`, centrado.
2. Título `display`: «Muévete, come y siéntete mejor.»
3. Subtítulo `secondary` en `inkMuted`, una línea.
4. `Field` email + `Field` contraseña (56).
5. `Button` primario a ancho completo: «Entrar» / «Crear cuenta».
6. Enlace `secondaryStrong` `greenText` para alternar entre entrar y registrarse.
7. Al pie, `secondary` 15 en `inkMuted`: aviso de que no es dispositivo médico
   (texto completo en NUTRI-035).

## 2. Onboarding (`onboarding.tsx` + `features/onboarding/wizard.tsx`)

1. `StepBar` arriba, con el total de pasos.
2. Una sola pregunta por pantalla: título `subtitle` en segunda persona.
3. Respuesta con `OptionGroup` (chips de 48) o `ScaleOption` según el campo.
4. Ayuda opcional en `secondary` `inkMuted`, máximo 2 líneas.
5. Pie fijo: `Button` primario «Siguiente» a ancho completo; «Atrás» terciario
   solo desde el segundo paso.
6. Al terminar: los planes se generan solos y se entra en **Hoy** (sin pantalla
   intermedia).

## 3. Hoy (`(app)/plan.tsx`, renombrado en la UI)

1. Cabecera: saludo + fecha (`secondary` `inkMuted`), sin botón de atrás.
2. **Entreno de hoy**: `PhotoCard` 16:9 con chip de tipo (Fuerza/Carrera/
   Movilidad) y título; debajo, línea «42 min · 6 ejercicios» y `Button`
   primario «Empezar entreno» → Entreno de hoy. El día lo da el backend
   (`today_day`, NUTRI-023). En día de descanso (`days[].rest`): `Card` sin
   foto, título «Hoy toca descanso», icono de luna y texto breve, sin botón.
   Entreno hecho
   (NUTRI-024): pastilla `greenSoft` «Entreno completado» con check y el botón
   pasa a «Ver entreno».
3. **Anillo de calorías**: `ProgressRing` 120 con «1 170 / 2 340» dentro
   (consumidas de `intake_by_day` / objetivo) y «Consumidas · kcal» debajo; sin
   `intake_by_day` cae a lo planificado con «Planificado · kcal». Toca y va a
   Comida del día.
4. **Tu día**: lista vertical de pasos (comidas + entreno) con estado a la
   derecha (hecho = check `green`; pendiente = punto `track`), según
   `completed` de la API (NUTRI-024). Ordenada por hora, con la hora en la
   etiqueta: «Desayuno · 8:00» (`meals[].time`, NUTRI-023). En descanso, un
   paso «Descanso» con luna en lugar del entreno.
5. **Comidas de hoy**: carrusel horizontal de `PhotoCard` 160×180 (tipo, kcal,
   nombre, chip de microbiota). Última tarjeta: «Ver todas».
6. **Check-in**: tarjeta `surface` con título «Tu check-in de la semana» y
   `Button` terciario «Hacer check-in». Solo aparece si toca o falta ≤ 1 día;
   si ya está hecho, muestra el resumen y «Ver resultado».
7. **Racha**: fila de 7 puntos L–D + «N días». Solo si existe el dato
   (NUTRI-025); si no, el bloque no se pinta.
8. Estado vacío: `Card` «Aún no tienes plan» + `Button` «Generar mi plan».
9. Fuera de la semana del plan (NUTRI-023, `period`), en lugar de los bloques
   2–7: semana terminada → `Card` «Tu semana ha terminado, haz el check-in»
   (icono de bandera) + `Button` primario «Hacer check-in»; plan que aún no
   empieza → `Card` «Tu plan empieza el <fecha>» (icono de calendario). Nunca
   se enseñan días de una semana pasada.

## 4. Entreno de hoy (`(app)/training/[id]`, NUTRI-015)

1. `ScreenHeader` «Entreno de hoy» con atrás.
2. Foto de cabecera 16:9 con velo y título del entreno.
3. Tres `Card` en fila: duración, intensidad (RPE en palabras), material.
4. Lista numerada de ejercicios: número `subtitle` `greenText`, nombre
   `bodyStrong`, «4 × 8 · descanso 90 s» en `secondary`, y enlace «Cambiar».
5. Consejo fijo al pie de la lista: «¿Te molesta algo? Toca Cambiar».
6. Marcar hecho (NUTRI-024): `CheckButton` redondo de 48 a la derecha de
   cada ejercicio (relleno `green` con check; pendiente, anillo `track`;
   «pop» de 200 ms salvo Reduce Motion). Encima de la lista, «N de M
   ejercicios hechos». El primer pendiente lleva `Chip` «Ahora» y fondo
   `greenSoft`.
7. Pie fijo: `Button` primario «Siguiente: <ejercicio>» (marca el actual y
   desplaza al siguiente pendiente) o «Terminar: <ejercicio>» en el último.
   Sin ejercicios pendientes ni sesión hecha: «Marcar entreno como hecho».
   Sesión hecha: bloque `greenSoft` «Entreno completado» + terciario
   «Desmarcar entreno».
8. Optimista con rollback: el check cambia al instante; si falla la llamada,
   vuelve atrás y el pie muestra el aviso en `danger`.

## 5. Comida del día (`(app)/nutrition/[id]`, NUTRI-015)

1. `ScreenHeader` «Comida del día».
2. Selector de 7 días (NUTRI-023), justo bajo la cabecera para elegir el día
   antes de leer sus cifras: una píldora por día del plan, en orden del plan
   (empieza en `starts_on`), con la inicial del día de la semana (L M X J V S
   D) y el número del mes; la elegida en `green`, hoy con un punto. Por
   defecto, hoy (`today_day`) o el día 1 fuera de la semana. Pulsar: «pop» de
   180 ms (solo cambio de color con Reduce Motion) y las comidas del día
   aparecen con un fundido.
3. `ProgressRing` de kcal consumidas frente al objetivo («Consumidas · kcal»)
   + tres `ProgressBar` con «Proteína», «Hidratos», «Grasas» y gramos
   consumidos / objetivo (nunca abreviaturas), del día elegido. Los datos
   vienen de `intake_by_day` / `intake` (NUTRI-024).
4. Tarjetas de comida verticales: foto 16:9, nombre `bodyStrong`, kcal
   `secondary`, chips de microbiota (`recipes.tags`), `Button` terciario
   «Ver receta» y enlace «Cambiar». Bajo la foto, `CheckButton` de 48 para
   marcar la comida; hecha, la línea de kcal empieza por «Hecha ·». El chip
   de la foto lleva tipo y hora («Merienda · 17:30»), en orden de hora. Día
   sin comidas: «No hay comidas planificadas este día.».
5. «Cambiar» abre hoja inferior: alternativas como `PhotoCard` con kcal, motivo
   en chips opcionales, `Button` «Confirmar cambio» (≤ 3 toques + confirmar).

## 6. Check-in semanal (`(app)/checkin.tsx`)

1. `StepBar` con 6 pasos + bloque digestivo opcional (saltable).
2. Una pregunta por pantalla, título `subtitle`, respuesta grande
   (`ScaleOption` para 1–5; `Chip` para opciones cerradas; peso y notas con
   `Field`).
3. «Siguiente» bloqueado hasta responder. El último paso envía. La pregunta
   de entrenos llega pre-rellenada con `workouts_done` de `prepare` y la
   línea «Has marcado N en la app. Corrígelo si no cuadra» (NUTRI-024).
4. Resultado: título «Tu próxima semana», dos bloques antes → después (kcal y
   volumen) con flecha, y una frase llana explicando el porqué. Sin ajuste:
   «Todo en orden, seguimos igual» en `greenText`.
5. Si hay señales digestivas fuera de rango, el aviso clínico existente se
   mantiene tal cual, encima del resultado.

## 7. Progreso (`(app)/progress.tsx`)

1. Título «Progreso» (sin atrás) + selector de rango 4/8/12 semanas en `Chip`.
2. Tarjeta de peso: `metric` con la última medida + delta de la semana.
3. `LineChart` por métrica en `Card` separada (peso, adherencia, rendimiento,
   energía).
4. Cumplimiento: `ProgressBar` semanal + «N de M días» (NUTRI-025).
5. Racha: 7 días L–D (NUTRI-025). Sin datos: estado vacío, nunca cifras
   inventadas.
6. Microbiota: «Plantas distintas 24 / 30», «Fibra/día», «Fermentados» en filas
   `body` con valor `bodyStrong`.

## 8. Perfil (`(app)/profile.tsx`)

1. Título «Perfil».
2. `Card` con nombre `subtitle`, email `secondary` y `Chip` de plan
   (Gratis/Pro/Elite).
3. `Button` terciario «Editar perfil», «Lesiones», «Cerrar sesión», separados
   por `border`.
4. «Horario de comidas» (`(app)/meal-times.tsx`, NUTRI-023): fila bajo
   «Editar perfil» en «Mis datos». Pantalla con `ScreenHeader`, texto breve,
   `Card` con cuatro `Field` HH:MM (Desayuno, Comida, Merienda, Cena; por
   defecto 08:00, 14:00, 17:30 y 21:00, provisionales), error por campo en
   `danger` y `Button` «Guardar horario»; al guardar, aviso `greenSoft`. No
   regenera el plan, solo reordena las comidas.

## 9. Backoffice — Inicio (`/admin`, NUTRI-020)

1. Sidebar con secciones (Catálogo, Planes, Usuarios, Revisar IA) y buscador
   global arriba.
2. Fila de tarjetas de cola: «Borradores IA», «Solicitudes de plan»,
   «Suscripciones».
3. Tablas con los mismos tokens: `surface` en cabecera, `border` como
   separador, `greenText` para el estado activo, chip `draft` para borradores.
4. Sin sombras ni degradados; tipografía Barlow también en el panel.
