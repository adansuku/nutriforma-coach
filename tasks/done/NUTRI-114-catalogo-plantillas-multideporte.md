# NUTRI-114: Catálogo global y plantillas de bloques para cada deporte

- **Área:** backend · **Tipo de rama:** `feat`
- **Prioridad:** 🔴 alta · **Depende de:** —
- **Origen:** propietario (2026-12-18): «la idea era que fuera una app para entrenadores de gimnasio, pádel, trail…». Hoy el contenido arrastra el origen de app para corredores.

## Problema

La plataforma ya es multideporte (`backend/config/sports.yml`: 10 deportes con
sus tipos de sesión y métricas; planificador, biblioteca y IA independientes
del deporte), pero el **catálogo global** no lo es. En desarrollo hay 36
ejercicios de fuerza, 7 generales y solo 3 de pádel, boxeo, Hyrox, CrossFit,
ciclismo y natación, 2 de asfalto y 1 de trail. Tampoco hay bloques de
ejemplo. Un entrenador de pádel o de gimnasio empieza casi en blanco, y la
primera impresión es la de una app de carrera.

## Alcance

### Dentro
- **Ejercicios globales** (staff, `organization_id` NULL, publicados) con sus
  métricas válidas para el deporte, grupo muscular, material, nivel y
  descripción breve en español. Mínimo orientativo:
  - **gimnasio y fuerza:** 60 (empuje, tracción, pierna, core, accesorios;
    máquinas, mancuernas, barra, peso corporal), con variantes para casa;
  - **pádel:** 25 (técnica de golpes, desplazamientos, prevención de hombro,
    codo y rodilla, físico específico);
  - **boxeo:** 20 (técnica, saco, comba, sombra, acondicionamiento, cuello y core);
  - **Hyrox y CrossFit:** 20 cada uno (estaciones de Hyrox, movimientos
    gimnásticos, halterofilia básica, metcon);
  - **trail y running:** 20 (técnica, cuestas, fuerza de corredor, movilidad);
  - **ciclismo, natación y general:** 10 cada uno.
- **Bloques plantilla globales** por deporte, publicados y aplicables con el
  flujo de NUTRI-048, que el entrenador duplica a su biblioteca. Al menos 2 o 3
  por deporte, por ejemplo: «Full body 3 días (principiante)», «Torso-pierna 4
  días», «Pretemporada de pádel (semana)», «Prevención de lesiones de pádel»,
  «Rondas de saco», «Simulación de Hyrox», «WOD de iniciación», «Semana de
  base de trail» y «Movilidad general». Si NUTRI-047 lo permite, algún día de
  dieta tipo por objetivo.
  - Hoy `blocks.organization_id` es NOT NULL («todavía no hay bloques globales
    del staff», `docs/11-plataforma-entrenador/vision.md`). Si hace falta, se
    permite NULL con una migración **aditiva** (relajar el NOT NULL no borra
    datos), Pundit y las policies se ajustan a «global = solo lectura para las
    organizaciones, duplicable», y se cubre con specs.
- Carga idempotente desde ficheros versionados (`db/catalog/…` o el mecanismo
  de `lib/tasks/catalog.rake`), sin duplicar lo que ya existe y sin borrar nada.
- La biblioteca del panel (`/admin/panel/library`) deja filtrar por deporte y
  muestra «Plantillas de Nutriforma» separadas de lo propio.
- Contenido **provisional, pendiente de validar por el socio experto**: se
  marca así en docs y en `AUTOPILOT.md`.
- Manual del entrenador: capítulo «Empezar con las plantillas de tu deporte».

### Fuera
- Imágenes del catálogo (NUTRI-057/058, con la clave de fal.ai).
- Cambiar el motor automático de carrera (NUTRI-109, aparcado).

## Criterios de aceptación
- Cada deporte activo tiene al menos 10 ejercicios globales y 2 plantillas.
- Un entrenador de pádel filtra la biblioteca por pádel, ve plantillas útiles,
  duplica una y la aplica a un cliente.
- La carga se puede repetir sin duplicados; specs de modelo, policy y request
  en verde.
