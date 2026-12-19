# NUTRI-115: Deporte «Gimnasio» y demo multideporte

- **Área:** backend + mobile · **Tipo de rama:** `feat`
- **Prioridad:** 🔴 alta · **Depende de:** NUTRI-114
- **Origen:** propietario (2026-12-18): la herramienta es para entrenadores de gimnasio, pádel, trail… y la demo parece de carrera.

## Problema

1. **No existe «gimnasio».** El cliente típico de un entrenador personal de
   gimnasio (ganar músculo, perder grasa, salud) hoy elige «Fuerza» o
   «General», que no le suena a lo suyo.
2. **La demo es casi toda de trail.** En desarrollo, 10 de los 17 perfiles son
   de trail; la organización demo (NUTRI-065, `lib/tasks/demo.rake`) y las
   cuentas `manual.*` transmiten una app de corredores.

## Alcance

### Dentro
- Añadir el deporte **`gym` («Gimnasio»)** a `backend/config/sports.yml`:
  tipos de sesión `strength`, `conditioning`, `mobility` y `recovery`; métricas
  `sets`, `reps`, `weight_kg`, `rir`, `rpe` y `rest_seconds`. Lo genera el
  motor automático igual que `strength` (sin entrenador), en primera posición.
  Default elegido; se anota en `AUTOPILOT.md`.
  - Etiquetas i18n, icono, y el selector de deporte de la app y del panel.
  - Los ejercicios y plantillas de fuerza de NUTRI-114 sirven también para
    gimnasio (sin duplicar filas: el filtro por deporte los incluye).
- **Demo multideporte:** la organización demo y los datos de `manual.*`
  tienen clientes de gimnasio (2), pádel (2), boxeo, Hyrox y trail, cada uno
  con un plan aplicado desde las plantillas de su deporte, check-ins y algún
  mensaje. El cliente de demo `manual.cliente@nutriforma.dev` pasa a ser de
  gimnasio. Las capturas del manual se regeneran con esta demo.
- Revisar textos de la app, del panel y del manual que den por hecho que se
  corre (kilómetros, ritmo o «carrera» en pantallas generales) y hacerlos
  neutros o dependientes del deporte.
- Specs de los datos de demo (que se crean sin errores y son repetibles) y del
  deporte nuevo.

### Fuera
- Borrar perfiles o datos ya existentes en desarrollo: solo se añaden filas o
  se actualizan las de demo que crea `demo.rake`.
- El rediseño de la app (NUTRI-110…113).

## Criterios de aceptación
- «Gimnasio» aparece primero en el selector de deporte de la app y del panel.
- Al entrar como el entrenador de demo, la lista de clientes mezcla gimnasio,
  pádel, boxeo, Hyrox y trail.
- `manual.cliente@nutriforma.dev` ve en Hoy un entreno de gimnasio.
- RSpec, RuboCop, Brakeman, typecheck, lint y Jest en verde; textos vía i18n.
