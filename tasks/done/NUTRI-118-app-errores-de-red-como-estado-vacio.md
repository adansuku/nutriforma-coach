# NUTRI-118: App — un fallo de la API se muestra como «no hay datos» o deja la pantalla cargando

- **Área:** mobile · **Tipo de rama:** `fix`
- **Prioridad:** 🔴 alta · **Depende de:** NUTRI-110
- **Origen:** auditoría de diseño de la app (NUTRI-110), «Fallos funcionales»:
  [`docs/08-diseno/auditoria-app-2026-12.md`](../docs/08-diseno/auditoria-app-2026-12.md)
  (B1, C1, C12, B16, B36, B38, B47, T9, T10).

## Problema

Cuando una petición a la API falla (500, sin conexión) o no contesta, varias
pantallas lo tratan como si no hubiera datos:

- **Hoy** (`app/(app)/plan.tsx:112-113`, `.catch(() => null)`): enseña «Aún no
  tienes plan» y **Generar mi plan** a quien ya tiene plan. Pulsarlo pide un plan
  nuevo. Capturas `cliente-estado-error-hoy` y `cliente-estado-sin-conexion-hoy`.
- **Check-in** (`app/(app)/checkin.tsx:81-105`): `load()` no captura el error y
  la pantalla se queda cargando para siempre, sin salida. Captura
  `cliente-estado-error-checkin`.
- **Progreso** (`app/(app)/progress.tsx:91-99`): «Aún no tienes medidas» y
  **Crear objetivo** con el objetivo ya creado. Captura
  `cliente-estado-error-progreso`.
- **Entreno, comidas, ejercicio y receta**: «No encontramos…» en vez de un
  error con reintento.
- `api/client.ts` no tiene tiempo límite: una petición sin respuesta es un
  spinner eterno en toda la app.
- **Lesiones** (`app/(app)/injuries.tsx:53-61,71-76`): si se guarda pero falla
  la recarga, dice «No pudimos guardar» y al reintentar se duplica.

## Alcance

### Dentro
- Distinguir en esas pantallas «no hay datos» (404 o lista vacía) de «no se
  pudo cargar» (otro error, sin red o tiempo agotado). En el segundo caso, texto
  claro vía i18n y **Reintentar**; nunca la acción de crear o generar.
- Tiempo límite en `api/client.ts` (default propuesto: 20 s) que acaba en un
  error que la pantalla puede tratar como cualquier otro.
- Separar en el cliente el fallo de red del error del servidor, para que el
  texto diga qué hacer («Comprueba tu conexión» o «Inténtalo dentro de un
  rato»).
- Lesiones: tras guardar o borrar con éxito, un fallo al recargar no se
  presenta como un fallo al guardar.
- Tests de Jest de regresión por pantalla (error → reintentar, sin botón de
  generar o crear) y del tiempo límite.

### Fuera
- El diseño final del componente de error y del esqueleto de carga: eso es
  NUTRI-112. Aquí basta con un estado correcto y accesible, con los componentes
  que ya existen.

## Criterios de aceptación
- Con la API devolviendo 500, Hoy no ofrece **Generar mi plan** y Progreso no
  ofrece **Crear objetivo**; las dos enseñan el error y **Reintentar**.
- Check-in con la API caída sale del estado de carga y ofrece **Reintentar**.
- Ninguna pantalla se queda cargando más del tiempo límite.
- Capturas `cliente-estado-*` regeneradas; typecheck, lint, Jest y export web en
  verde; textos vía i18n (`es`).
