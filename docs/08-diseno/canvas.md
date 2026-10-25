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
   primario «Empezar entreno» → Entreno de hoy. En día de descanso: misma
   tarjeta sin foto, título «Hoy toca descanso», sin botón.
3. **Anillo de calorías**: `ProgressRing` 120 con «1 850 / 2 340» dentro y
   «kcal» debajo; toca y va a Comida del día.
4. **Tu día**: lista vertical de pasos (comidas + entreno) con hora a la
   izquierda y estado a la derecha (hecho = check `green`; pendiente = punto
   `track`). Sin NUTRI-024 se muestra solo la hora, sin estado.
5. **Comidas de hoy**: carrusel horizontal de `PhotoCard` 160×180 (tipo, kcal,
   nombre, chip de microbiota). Última tarjeta: «Ver todas».
6. **Check-in**: tarjeta `surface` con título «Tu check-in de la semana» y
   `Button` terciario «Hacer check-in». Solo aparece si toca o falta ≤ 1 día;
   si ya está hecho, muestra el resumen y «Ver resultado».
7. **Racha**: fila de 7 puntos L–D + «N días». Solo si existe el dato
   (NUTRI-025); si no, el bloque no se pinta.
8. Estado vacío: `Card` «Aún no tienes plan» + `Button` «Generar mi plan».

## 4. Entreno de hoy (`(app)/training/[id]`, NUTRI-015)

1. `ScreenHeader` «Entreno de hoy» con atrás.
2. Foto de cabecera 16:9 con velo y título del entreno.
3. Tres `Card` en fila: duración, intensidad (RPE en palabras), material.
4. Lista numerada de ejercicios: número `subtitle` `greenText`, nombre
   `bodyStrong`, «4 × 8 · descanso 90 s» en `secondary`, y enlace «Cambiar».
5. Consejo fijo al pie de la lista: «¿Te molesta algo? Toca Cambiar».
6. `Button` primario «Empezar» (marcar hecho llega con NUTRI-024).

## 5. Comida del día (`(app)/nutrition/[id]`, NUTRI-015)

1. `ScreenHeader` «Comida del día».
2. `ProgressRing` de kcal + tres `ProgressBar` con «Proteína», «Hidratos»,
   «Grasas» y gramos (nunca abreviaturas).
3. Selector L–D en `Chip` (solo con NUTRI-023; hasta entonces, día actual).
4. Tarjetas de comida verticales: foto 16:9, nombre `bodyStrong`, kcal
   `secondary`, chips de microbiota (`recipes.tags`), `Button` terciario
   «Ver receta» y enlace «Cambiar».
5. «Cambiar» abre hoja inferior: alternativas como `PhotoCard` con kcal, motivo
   en chips opcionales, `Button` «Confirmar cambio» (≤ 3 toques + confirmar).

## 6. Check-in semanal (`(app)/checkin.tsx`)

1. `StepBar` con 6 pasos + bloque digestivo opcional (saltable).
2. Una pregunta por pantalla, título `subtitle`, respuesta grande
   (`ScaleOption` para 1–5; `Chip` para opciones cerradas; peso y notas con
   `Field`).
3. «Siguiente» bloqueado hasta responder. El último paso envía.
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

## 9. Backoffice — Inicio (`/admin`, NUTRI-020)

1. Sidebar con secciones (Catálogo, Planes, Usuarios, Revisar IA) y buscador
   global arriba.
2. Fila de tarjetas de cola: «Borradores IA», «Solicitudes de plan»,
   «Suscripciones».
3. Tablas con los mismos tokens: `surface` en cabecera, `border` como
   separador, `greenText` para el estado activo, chip `draft` para borradores.
4. Sin sombras ni degradados; tipografía Barlow también en el panel.
