# Ideas a partir de Harbiz (revisión del 2026-12-18)

Un entrenador personal dejó revisar su cuenta de **Harbiz**, una competencia
que usa pero que no le gusta: «da mucho trabajo, no automatiza nada y tengo
que hacer muchas cosas a mano, una y otra vez». Aquí están las ideas que
salen de esa revisión, como **candidatos a ticket** (`HZ-NNN`), no como
backlog comprometido. Si una se aprueba, se convierte en un `NUTRI-NNN` en
`tasks/` y se arranca con `/nova-start`.

La revisión fue **de solo lectura**: se abrieron pantallas, menús y
formularios de «crear» solo para ver sus campos, y se cerraron sin guardar.
No se copian textos ni marca de Harbiz, ni datos de los clientes de la cuenta.
Las cifras que aparecen son recuentos agregados.

## Qué se revisó

- **Inicio del profesional:** accesos rápidos, actividad reciente, clientes sin
  tareas programadas, próximos eventos, revisión del cumplimiento, cobros y el
  asistente de IA.
- **Clientes:** lista (columnas, filtros, acciones por fila, invitar),
  comunidades (grupos) y etiquetas con automatizaciones.
- **Ficha del cliente:** planificación (calendario de tareas y tipos de tarea,
  con repetición), información (datos, formularios, historial clínico y gasto
  calórico, plan y productos, negocio), nutrición, evolución (actividad de
  dispositivos, panel de progreso, medidas, fotos y logros) y chat (solo la
  estructura, sin leer mensajes).
- **Librería:** ejercicios, entrenos, cardio, vídeos, nutrición (planes,
  recetas, alimentos y agrupaciones), programas, documentos, formularios,
  plantillas, logros y contenido por validar (bloqueado en este plan).
- **Agenda:** calendario, sesiones agendadas, horarios de citas, tipos de
  sesión y actividad.
- **Negocio:** panel de datos (de pago, bloqueado), cobros y comprobantes, y
  productos, suscripciones y cupones.
- **Marketing**, **Equipo** y **Ajustes de la cuenta** (perfil, marca y la
  página de configuración completa).

## Lo que más trabajo manual da (los problemas de fondo)

1. **Un programa por cliente, a mano.** Casi todos los programas (17) y los
   planes de dieta (unos 50) llevan el nombre de un cliente y un número
   correlativo. Los entrenos (unos 190) se numeran por programa. Cada mesociclo
   nuevo es duplicar, renombrar y editar. → HZ-002, HZ-004, HZ-010.
2. **El plan caduca y nadie lo continúa.** El inicio lista clientes con 7 a 23
   días sin nada programado: el aviso llega tarde y la solución es manual. →
   HZ-001.
3. **Las automatizaciones solo existen en el alta.** Las etiquetas pueden
   asignar un programa o mandar un formulario, pero solo al crear el cliente.
   Por eso no se usan. → HZ-003.
4. **Seguimiento repetitivo.** Pedir medidas, fotos o el formulario mensual es
   una tarea manual en el calendario de cada cliente. Uno de los formularios es
   un enlace a una herramienta externa. → HZ-007, HZ-008.
5. **Ver datos sin que lleven a una acción.** La lista enseña el cumplimiento de
   la semana y del mes (la mitad de los clientes estaban a 0 %), pero no avisa
   ni propone qué hacer. → HZ-005, HZ-006.
6. **Mensajes uno a uno.** Los mensajes programados se crean cliente a cliente,
   y el único automático es la bienvenida. → HZ-009.
7. **Plantillas que no se adaptan.** Las dietas plantilla vienen en 1700, 2000 y
   2300 kcal porque no se escalan; los programas, en versiones de 4, 6 y 8
   semanas. → HZ-004, HZ-010 (Nutriforma ya escala bloques: NUTRI-047/052).

## Índice de ideas

Primero las automatizaciones. Valor: 🔴 alto · 🟠 medio · 🟡 bajo. Esfuerzo:
S, M o L.

| ID | Título | Tipo | Valor | Esfuerzo | Frente a Nutriforma | Fichero |
|---|---|---|---|---|---|---|
| HZ-001 | Aviso de «plan que se acaba» y continuación en un gesto | automatización | 🔴 | M | nuevo | [HZ-001](HZ-001-plan-que-se-acaba.md) |
| HZ-002 | Aplicar un bloque a varios clientes a la vez | automatización | 🔴 | M | nuevo | [HZ-002](HZ-002-aplicar-bloque-a-varios-clientes.md) |
| HZ-003 | Etiquetas de clientes y reglas automáticas | automatización | 🔴 | M | nuevo | [HZ-003](HZ-003-etiquetas-y-reglas-automaticas.md) |
| HZ-004 | Progresión automática entre semanas y secuencias de bloques | automatización | 🔴 | M | nuevo (amplía NUTRI-051) | [HZ-004](HZ-004-progresion-automatica-y-secuencias.md) |
| HZ-005 | Cumplimiento semanal y mensual en la lista y «clientes en riesgo» | automatización + UX | 🔴 | S | mejor que lo nuestro | [HZ-005](HZ-005-cumplimiento-y-clientes-en-riesgo.md) |
| HZ-006 | Resumen semanal de cada cliente generado con IA | automatización | 🔴 | M | nuevo | [HZ-006](HZ-006-resumen-semanal-ia-del-cliente.md) |
| HZ-007 | Cuestionarios propios (alta y periódicos) y check-in personalizable | funcionalidad + automatización | 🔴 | L | nuevo | [HZ-007](HZ-007-cuestionarios-y-checkin-personalizable.md) |
| HZ-008 | Medidas y fotos de progreso pedidas automáticamente | automatización + funcionalidad | 🟠 | M | mejor que lo nuestro | [HZ-008](HZ-008-medidas-y-fotos-programadas.md) |
| HZ-009 | Mensajes programados, plantillas y mensajes automáticos por evento | automatización | 🟠 | M | nuevo | [HZ-009](HZ-009-mensajes-programados-y-plantillas.md) |
| HZ-010 | Ajustar la plantilla al cliente al aplicarla (sin duplicarla) | automatización | 🟠 | M | mejor que lo nuestro | [HZ-010](HZ-010-aplicar-y-ajustar-al-cliente.md) |
| HZ-011 | Resumen diario del plan para el deportista | automatización | 🟠 | S | nuevo (amplía NUTRI-029/038) | [HZ-011](HZ-011-resumen-diario-al-cliente.md) |
| HZ-012 | Gasto energético y objetivo calórico calculados en la ficha | automatización + UX | 🟡 | S | mejor que lo nuestro | [HZ-012](HZ-012-calculo-energetico-en-la-ficha.md) |
| HZ-013 | Opciones equivalentes en cada comida | funcionalidad | 🟠 | M | nuevo | [HZ-013](HZ-013-opciones-por-comida.md) |
| HZ-014 | El cliente ve el plan con N días de antelación | funcionalidad | 🟡 | S | nuevo | [HZ-014](HZ-014-visibilidad-progresiva-del-plan.md) |
| HZ-015 | Logros e hitos para el deportista | funcionalidad | 🟡 | M | mejor que lo nuestro | [HZ-015](HZ-015-logros-e-hitos.md) |
| HZ-016 | Notas privadas del equipo en la ficha del cliente | UX | 🟡 | S | nuevo | [HZ-016](HZ-016-notas-privadas-del-cliente.md) |
| HZ-017 | Grupos de clientes con plan compartido | funcionalidad | 🟠 | L | nuevo | [HZ-017](HZ-017-grupos-de-clientes.md) |
| HZ-018 | Agenda de sesiones presenciales y online, con reservas | funcionalidad | 🟡 | L | nuevo | [HZ-018](HZ-018-agenda-y-reservas.md) |
| HZ-019 | Cobros del entrenador a sus clientes y baja automática | funcionalidad + automatización | 🟠 | L | nuevo (aparcable: Stripe) | [HZ-019](HZ-019-cobros-a-clientes.md) |
| HZ-020 | Marca de la organización en la app y en los emails | funcionalidad | 🟡 | M | nuevo | [HZ-020](HZ-020-marca-propia.md) |
| HZ-021 | Asistente de IA que responde sobre mis clientes | funcionalidad | 🟠 | L | nuevo | [HZ-021](HZ-021-asistente-ia-sobre-mis-clientes.md) |

### Orden sugerido

HZ-005 (pequeño y muy visible) → HZ-001 → HZ-002 → HZ-003 (base de las
reglas) → HZ-009 y HZ-007 (las disparan las reglas) → HZ-006 → HZ-004 →
HZ-010 → resto según demanda. HZ-019 espera a la decisión de Stripe.

## Ya cubierto en Nutriforma (sin fichero)

Lo que Harbiz tiene y Nutriforma ya resuelve igual o mejor, así que no lleva
ticket:

- **Equipo, roles y colaboradores** con permisos: NUTRI-043, NUTRI-101.
  Nuestra matriz es fija. Harbiz deja configurar unos pocos permisos (ver
  datos personales, validar el contenido de los colaboradores), y el asistente
  de Nutriforma ya trabaja solo en borrador.
- **Invitar por email, enlace o código**: NUTRI-044 y NUTRI-100.
- **Plantillas de entreno, dieta y programas por deporte**: NUTRI-114 (pendiente).
- **Semana de dieta y escalar a unas kcal**: NUTRI-047 y NUTRI-052. Harbiz
  necesita siete planes diarios por cliente y variantes fijas de kcal.
- **Generar entrenos, dietas y programas con IA, en borrador**: NUTRI-055 y
  NUTRI-056.
- **Biblioteca con imágenes y vídeo** de ejercicios: NUTRI-045, NUTRI-051 y
  NUTRI-058.
- **Imprimir o exportar un entreno o un plan**: NUTRI-039 (pendiente).
- **Chat entrenador ↔ cliente** y **avisos al entrenador**: NUTRI-060 y
  NUTRI-059.
- **Repetir un bloque en días de la semana hasta una fecha**: NUTRI-048 y
  NUTRI-053 (es la repetición de tareas de Harbiz, pero con bloques enteros y
  deshacer).

## No revisado o no visible

- El panel de datos de negocio y la validación del contenido de colaboradores
  están bloqueados en el plan de la cuenta.
- No se abrieron conversaciones, respuestas de formularios ni fotos de clientes
  (privacidad).
- No se probó el asistente de IA (habría creado una conversación) ni la app
  móvil del cliente de Harbiz.
