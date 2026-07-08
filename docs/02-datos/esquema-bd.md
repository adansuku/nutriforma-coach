# Esquema de base de datos — MVP 1

Modelo de datos del MVP 1 de Nutriforma. **Stack cerrado:** PostgreSQL + Active Record (Rails 8) — ver `04-stack/stack-tecnologico.md`. Los identificadores son `uuid`. Las decisiones de modelado que originaban las "decisiones abiertas" están resueltas en `07-decisiones/decisiones-modelado.md` e integradas aquí.

> Convención de tipos (Postgres): `uuid`, `varchar`/`text` (string/text), `integer`, `numeric`/`float`, `date`, `timestamptz`, `jsonb`, y `varchar[]` para arrays (etiquetas, alérgenos). Escalas subjetivas 1–5 como `integer` con validación de rango en el modelo.

## Dominios

1. **Perfil** — `USUARIO`, `PERFIL`, `LESION`
2. **Catálogos** — `EJERCICIO`, `RECETA`, `ALIMENTO`, `RECETA_ALIMENTO`
3. **Entrenamiento** — `PLAN_ENTRENO`, `SESION`, `SESION_EJERCICIO`
4. **Nutrición** — `PLAN_NUTRICION`, `COMIDA`
5. **Seguimiento** — `CHECKIN`, `AJUSTE`, `MEDIDA`, `SUSTITUCION`
6. **Administración** — `ADMIN` (superadmin/staff interno; ver §Administración)

## Relaciones

- `USUARIO` 1—1 `PERFIL`
- `PERFIL` 1—N `LESION`
- `USUARIO` 1—N `PLAN_ENTRENO`, `PLAN_NUTRICION`, `CHECKIN`, `MEDIDA`, `SUSTITUCION`
- `PLAN_ENTRENO` 1—N `SESION`
- `SESION` N—N `EJERCICIO` (a través de `SESION_EJERCICIO`)
- `RECETA` N—N `ALIMENTO` (a través de `RECETA_ALIMENTO`)
- `PLAN_NUTRICION` 1—N `COMIDA`
- `COMIDA` N—1 `RECETA`
- `CHECKIN` 1—0..1 `AJUSTE`
- `SUSTITUCION` N—1 `USUARIO` (evento de sustitución de ejercicio o comida)

## Entidades

### USUARIO
Cuenta y acceso. Separada del perfil a propósito: el perfil evoluciona sin tocar la cuenta.

| Campo | Tipo | Notas |
|---|---|---|
| id | uuid | PK |
| email | string | único |
| nombre | string | |
| suscripcion | string | free / pro / elite |
| creado | timestamp | |

### PERFIL
Datos del formulario inicial. Base de toda la personalización.

| Campo | Tipo | Notas |
|---|---|---|
| id | uuid | PK |
| usuario_id | uuid | FK → USUARIO |
| edad | int | |
| sexo | string | |
| peso | float | kg |
| altura | float | cm |
| grasa_pct | float | opcional |
| objetivo | string | perder_grasa / fuerza / rendimiento / salud / readaptacion |
| deporte | string | trail / asfalto / fuerza |
| nivel | string | principiante / intermedio / avanzado |
| dias_semana | int | días que puede entrenar |
| min_sesion | int | minutos por sesión |
| material | string | casa / gimnasio |
| prefs_dieta | string | vegetariano / sin_gluten / sin_lactosa / … |
| alergias | string | lista |

### LESION
Lesiones o limitaciones del usuario. Condicionan la selección de ejercicios.

| Campo | Tipo | Notas |
|---|---|---|
| id | uuid | PK |
| perfil_id | uuid | FK → PERFIL |
| zona | string | rodilla, hombro, lumbar… |
| nota | string | descripción |

> **Trazabilidad IA (catálogos):** `EJERCICIO`, `RECETA` y `ALIMENTO` incluyen `estado` (borrador / publicado) y `origen_ia` (bool + metadatos). El generador del usuario **solo lee contenido `publicado`**. El contenido creado o enriquecido por IA (MVP 3) entra como `borrador` con `origen_ia = true` y requiere aprobación humana desde el admin para pasar a `publicado`. Ver `04-stack/` §IA generativa de catálogo.

### EJERCICIO
Catálogo (biblioteca) de ejercicios. Se rellena una vez; el generador tira de aquí.

| Campo | Tipo | Notas |
|---|---|---|
| id | uuid | PK |
| nombre | string | |
| tipo | string | fuerza / cardio / movilidad |
| grupo | string | grupo muscular / patrón |
| material | string | material necesario |
| deporte | string | trail / asfalto / fuerza / general |
| nivel | string | principiante / intermedio / avanzado |
| video_url | string | demostración |
| imagen_url | string | imagen del ejercicio (generada por IA con plantilla de marca; ver §Imágenes) |
| estado | string | borrador / publicado (el generador solo usa `publicado`) |
| origen_ia | jsonb | null si es manual; si lo generó/enriqueció IA: modelo, fecha, prompt_ref |

### RECETA
Catálogo de recetas. **Se compone de `ALIMENTO`s** (ver decisión 1). El generador del MVP 1 trabaja a nivel receta usando los macros cacheados; el dato granular queda para MVP 3-4.

| Campo | Tipo | Notas |
|---|---|---|
| id | uuid | PK |
| nombre | string | |
| raciones_base | int | para cuántas raciones están las cantidades de ingredientes |
| instrucciones | text | opcional |
| kcal | int | **caché** por ración (calculado desde ingredientes; desnormalizado a propósito) |
| proteina | float | g, caché |
| hidratos | float | g, caché |
| grasa | float | g, caché |
| fibra_g | float | g/ración — habilita métricas de microbiota |
| especies_vegetales | jsonb/array | vegetales distintos que aporta (contador de diversidad) |
| etiquetas | string[] | vegetariano / sin_gluten / sin_lactosa / fermentado / alto_fibra / prebiotico / polifenoles / diversidad_vegetal / … (derivadas de alimentos + curación) |
| imagen_url | string | imagen del plato (generada por IA con plantilla de marca; ver §Imágenes) |
| estado | string | borrador / publicado (el generador solo usa `publicado`) |
| origen_ia | jsonb | null si es manual; metadatos si la generó/enriqueció IA |

### ALIMENTO
Catálogo base de alimentos con macros por 100 g. Catálogo propio y curado (sembrado de USDA/CC0 + BEDCA). Ver decisión 1.

| Campo | Tipo | Notas |
|---|---|---|
| id | uuid | PK |
| nombre | string | |
| fuente | string | usda / bedca / off / propia |
| fuente_ref | string | id externo (fdcId, código BEDCA, barcode) para trazabilidad |
| kcal_100g | float | |
| proteina_100g | float | g |
| hidratos_100g | float | g |
| grasa_100g | float | g |
| fibra_100g | float | g (opcional; útil para microbiota) |
| alergenos | string[] | gluten, lactosa, frutos_secos… |
| etiquetas | string[] | vegetariano, vegano… |
| unidad_casera | string | "1 huevo = 60 g", opcional (mejora UX) |
| estado | string | borrador / publicado |
| origen_ia | jsonb | null si es manual; metadatos si lo enriqueció IA |

### RECETA_ALIMENTO
Tabla intermedia N-N entre receta y alimento, con la cantidad de cada ingrediente.

| Campo | Tipo | Notas |
|---|---|---|
| id | uuid | PK |
| receta_id | uuid | FK → RECETA |
| alimento_id | uuid | FK → ALIMENTO |
| cantidad_g | float | gramos del alimento en la receta |
| nota | string | "opcional", "al gusto" |

### PLAN_ENTRENO
Plan de entrenamiento generado por semana. Se regenera tras el check-in.

| Campo | Tipo | Notas |
|---|---|---|
| id | uuid | PK |
| usuario_id | uuid | FK → USUARIO |
| inicio | date | inicio de la semana |
| semana | int | número de semana |
| estado | string | activo / completado / borrador |

### SESION
Sesión (día) dentro de un plan de entreno.

| Campo | Tipo | Notas |
|---|---|---|
| id | uuid | PK |
| plan_id | uuid | FK → PLAN_ENTRENO |
| dia | int | 1-7 |
| tipo | string | fuerza / carrera / mixto / descanso |
| duracion_min | int | |

### SESION_EJERCICIO
Tabla intermedia N-N entre sesión y ejercicio, con la prescripción concreta.

| Campo | Tipo | Notas |
|---|---|---|
| id | uuid | PK |
| sesion_id | uuid | FK → SESION |
| ejercicio_id | uuid | FK → EJERCICIO |
| series | int | |
| reps | string | "8-10", "30s"… |
| rpe | int | esfuerzo objetivo |
| descanso_seg | int | |
| orden | int | orden en la sesión |

### PLAN_NUTRICION
Plan nutricional generado por semana, con los objetivos calóricos.

| Campo | Tipo | Notas |
|---|---|---|
| id | uuid | PK |
| usuario_id | uuid | FK → USUARIO |
| inicio | date | |
| semana | int | |
| kcal_obj | int | objetivo diario |
| proteina | float | g objetivo |
| hidratos | float | g objetivo |
| grasa | float | g objetivo |

### COMIDA
Comida concreta dentro de un plan de nutrición, asociada a una receta.

| Campo | Tipo | Notas |
|---|---|---|
| id | uuid | PK |
| plan_nutricion_id | uuid | FK → PLAN_NUTRICION |
| receta_id | uuid | FK → RECETA |
| dia | int | 1-7 |
| tipo | string | desayuno / comida / cena / snack |
| raciones | float | default 1.0; permite escalar (1.5 raciones) para cuadrar kcal |

### CHECKIN
Feedback semanal del usuario. Entrada del motor de ajuste. **6 campos obligatorios + bloque opcional** (ver decisión 2). Los obligatorios se pre-rellenan para bajar la fricción (`peso` desde la última `MEDIDA`, `entrenos_hechos` calculado por el sistema).

| Campo | Tipo | Oblig. | Notas |
|---|---|---|---|
| id | uuid | — | PK |
| usuario_id | uuid | — | FK → USUARIO |
| semana | int | — | |
| fecha | date | — | |
| peso | float | ✔ | kg (pre-rellenado) |
| energia | int | ✔ | escala 1-5 |
| hambre | int | ✔ | escala 1-5 |
| sueno | int | ✔ | escala 1-5 |
| adherencia | int | ✔ | escala 1-5 (no %) |
| entrenos_hechos | int | ✔ | pre-calculado por el sistema, el usuario confirma |
| digest_hinchazon | int | opcional | 0-3 (nada/leve/moderada/fuerte) — señal microbiota |
| digest_transito | int | opcional | 1-7 (escala de Bristol) — señal microbiota |
| rpe | int | opcional | esfuerzo medio 1-10 |
| rendimiento | int | opcional | escala 1-5 |
| molestias | string | opcional | texto corto o zona |
| extras | jsonb | opcional | válvula de escape para nuevas señales (ánimo, estrés…) sin migración |

> El campo genérico `digestion` del modelo original se sustituye por `digest_hinchazon` + `digest_transito`. Las medidas corporales salen del check-in y van a `MEDIDA` (cadencia mensual). Ver `06-microbiota/enfoque-microbiota.md`.

### AJUSTE
Registro de lo que el motor de reglas cambió tras un check-in. Útil para histórico y depuración.

| Campo | Tipo | Notas |
|---|---|---|
| id | uuid | PK |
| checkin_id | uuid | FK → CHECKIN |
| fecha | date | |
| delta_kcal | int | cambio de calorías |
| delta_volumen | float | cambio de volumen de entreno |
| notas | string | motivo del ajuste |

### MEDIDA
Registro de medidas corporales y fotos de progreso.

| Campo | Tipo | Notas |
|---|---|---|
| id | uuid | PK |
| usuario_id | uuid | FK → USUARIO |
| fecha | date | |
| peso | float | kg |
| grasa_pct | float | |
| medidas | jsonb | cintura, cadera, brazo… |
| foto_url | string | vía Active Storage (URL firmada) |

### SUSTITUCION
Evento append-only cada vez que el usuario (o el sistema) sustituye un ejercicio o una comida. La fila del plan se sobrescribe; este registro conserva la señal (ver decisión 3).

| Campo | Tipo | Notas |
|---|---|---|
| id | uuid | PK |
| usuario_id | uuid | FK → USUARIO |
| tipo | string | ejercicio / comida |
| entidad_id | uuid | sesion_ejercicio_id o comida_id afectada |
| original_id | uuid | ejercicio_id o receta_id que se quitó |
| nuevo_id | uuid | el que entró |
| motivo | string | opcional (enum): no_gusta / no_material / molestia_lesion / sin_ingredientes / falta_tiempo / otro |
| origen | string | usuario / sistema |
| fecha | timestamptz | |

### ADMIN
Cuenta de staff interno (superadmin/operador). Separada de `USUARIO` (usuarios finales de la app). Da acceso al panel de administración web (ver §Administración).

| Campo | Tipo | Notas |
|---|---|---|
| id | uuid | PK |
| email | string | único |
| nombre | string | |
| rol | string | superadmin / operador / (futuro: entrenador en MVP 4) |
| creado | timestamptz | |

## Administración

El backend necesita un **panel de administración web interno desde el MVP 1** —no confundir con el "panel de entrenador" del MVP 4—. El contrato de API establece que los catálogos no tienen CRUD público; alguien tiene que poblarlos. Funciones mínimas del admin en MVP 1:

- **Catálogos:** crear/editar `RECETA` (+ sus `RECETA_ALIMENTO`), `ALIMENTO`, `EJERCICIO`. Desde MVP 3, **revisar y aprobar** el contenido en estado `borrador` generado por IA (`origen_ia`) antes de publicarlo.
- **Suscripciones:** ver/cambiar `USUARIO.suscripcion`, gestionar altas/bajas, incidencias de pago (Stripe).
- **Soporte:** consultar perfil, planes, check-ins y `SUSTITUCION` de un usuario para dar soporte.
- **Superadmin:** gestión de cuentas `ADMIN`.

Implementación (Rails): una solución de admin madura (ActiveAdmin / Avo / Administrate) sobre los modelos, protegida por autenticación de `ADMIN`. Es CRUD web casi gratuito en Rails. El **panel de entrenador del MVP 4** (clientes ELITE, revisión y ajuste supervisado) se construirá sobre estas mismas tablas ampliando roles.

## Notas para fases siguientes

- MVP 2 (Hyrox, CrossFit): solo amplía valores de `deporte` y `tipo`; la estructura no cambia.
- MVP 3 (IA): el histórico de `CHECKIN`, `AJUSTE` y `SUSTITUCION` alimenta el motor de aprendizaje (la sustitución es señal de preferencia).
- MVP 4 (panel de entrenador): amplía el rol de `ADMIN` y se apoya en estas mismas tablas.
