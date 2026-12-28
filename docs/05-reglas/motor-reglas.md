# Motor de reglas — MVP 1

**Versión 1.0 — propuesta para validación del socio experto**
Documento interno · técnico-clínico

Este documento define el **motor de reglas** del MVP 1: cómo se calculan calorías y macros, cómo se genera el entrenamiento y cómo se ajusta todo tras el check-in semanal. Vive en el backend (Rails), detrás de los endpoints `POST .../generar` y `POST /checkins`.

> **Estado:** los valores están propuestos con base científica citada (ISSN, ACSM/Academy of Nutrition and Dietetics, papers y metodologías de mercado). Son **defaults razonables para empezar a programar**; el socio experto debe validar o ajustar cada uno. Las decisiones abiertas están al final (§5) como checklist.

> **Aviso:** Nutriforma es una herramienta de bienestar y educación nutricional, **no un dispositivo médico**. El motor incluye suelos de seguridad y criterios de derivación a profesional (§5.9). No diagnostica ni trata patologías.

---

## 1. Cálculo calórico

### 1.1 Metabolismo basal (BMR)

```
SI grasa_pct informado → Katch-McArdle:  BMR = 370 + 21,6 · MLG(kg),  MLG = peso · (1 − grasa_pct/100)
SI NO                  → Mifflin-St Jeor:
    Hombres: BMR = 10·peso(kg) + 6,25·altura(cm) − 5·edad + 5
    Mujeres: BMR = 10·peso(kg) + 6,25·altura(cm) − 5·edad − 161
```

Mifflin-St Jeor es la más precisa en población general (±10 % del RMR medido). Katch-McArdle corrige el sesgo en personas muy musculadas o con grasa alta al usar masa libre de grasa. Harris-Benedict se mantiene solo como contraste de QA (tiende a sobreestimar ~5 %).

> Fuentes: [revisión ADA 2005 (Mifflin)](https://reference.medscape.com/calculator/846/mifflin-st-jeor-equation) · [Katch-McArdle](https://www.calculator.net/bmr-calculator.html) · [meta-análisis RMR en atletas 2023](https://pmc.ncbi.nlm.nih.gov/articles/PMC10687135/).

### 1.2 Gasto total (TDEE)

Se aprovecha que el perfil declara `dias_semana` y `min_sesion` exactos (no una autopercepción de actividad, que se sobreestima ~51 %). Modelo partido NEAT + ejercicio:

```
TDEE = BMR · factor_NEAT + (kcal_ejercicio_semana / 7)
factor_NEAT = 1,3 (vida de oficina, default)
kcal_ejercicio_sesión = MET · peso(kg) · horas
  carrera fácil ~8-10 METs · trail con desnivel ~9-11 · fuerza ~3,5-6
```

**MET por deporte (NUTRI-049):** `trail` usa el MET de trail, `road` (running) el de carrera fácil y `strength` y `gym` el de fuerza. Los deportes que el motor no planifica (boxeo, pádel, Hyrox, CrossFit, ciclismo, natación, general) o un perfil sin deporte usan **el MET de fuerza como fallback**. Es **PROVISIONAL**, pendiente de que el socio experto dé un MET por deporte (checklist §5, punto 1). Afecta al TDEE y, por tanto, a la nutrición de esos perfiles, que sí se genera.

**Fallback simple** (si no se calcula por METs): multiplicadores clásicos sesgados un nivel a la baja según `dias_semana × min_sesion/semana`: ≤90 min → 1,3 · 90-180 → 1,375 · 180-300 → 1,45-1,55 · >300 → 1,6-1,7.

> Fuente: [Compendium of Physical Activities (METs)](https://pacompendium.com/) · [filosofía NEAT+EAT de MacroFactor](https://macrofactor.com/macrofactors-algorithms-and-core-philosophy/). El estimado inicial se autocorrige con el check-in (§3).

### 1.3 Déficit / superávit por objetivo

| `objetivo` | Ajuste sobre TDEE | Ritmo objetivo | Fuente |
|---|---|---|---|
| `perder_grasa` | **−15 a −25 %** (−300 a −500 kcal) | −0,5 a −1 % peso/semana | [ISSN Diets & Body Comp](https://www.tandfonline.com/doi/full/10.1186/s12970-017-0174-y) · [Helms 2014](https://pmc.ncbi.nlm.nih.gov/articles/PMC4033492/) |
| `fuerza` | **+10 a +20 %** (novato/interm.) · **+5 a +10 %** (avanzado) | +0,25 a +0,5 % peso/semana | [Iraki et al. 2019](https://pmc.ncbi.nlm.nih.gov/articles/PMC6680710/) |
| `rendimiento` | Mantenimiento (±0 %) | Peso estable | [AND/DC/ACSM 2016](https://pubmed.ncbi.nlm.nih.gov/26920240/) |
| `salud` | Mantenimiento (o −10 % suave si IMC alto) | — | derivado |
| `readaptacion` | Mantenimiento (nunca déficit agresivo) | — | derivado de AND/DC/ACSM 2016 |

**Suelos de seguridad (hard caps del motor):**
- **Disponibilidad energética (EA) ≥ 30 kcal/kg MLG/día.** `EA = (kcal_ingesta − kcal_ejercicio) / MLG`. Por debajo → riesgo de RED-S (alteraciones hormonales/óseas), sobre todo en mujeres. Óptimo ≥45.
- **Déficit máximo aplicable: −25 % del TDEE.**

> Fuentes: [umbral LEA](https://pmc.ncbi.nlm.nih.gov/articles/PMC8294781/) · [IOC RED-S](https://www.frontiersin.org/journals/sports-and-active-living/articles/10.3389/fspor.2024.1390558/full).

---

## 2. Reparto de macros

Orden de cálculo: **proteína → grasa → hidratos (resto)**, validando que los hidratos caen en la banda del deporte.

### 2.1 Proteína (primero)

| Perfil | g/kg/día |
|---|---|
| General entrenando | 1,4–2,0 |
| Corredor trail/asfalto | 1,6 (hasta 2,5 en bloques de alta carga) |
| Fuerza / hipertrofia | 1,6–2,2 |
| En déficit (perder grasa) | 2,0–2,4 |

Reparto: ~0,25 g/kg (20–40 g) por toma, cada 3–4 h → relevante para el generador de comidas.
> Fuentes: [ISSN Protein & Exercise 2017](https://pmc.ncbi.nlm.nih.gov/articles/PMC5477153/) · [ISSN ultra-marathon 2019](https://www.tandfonline.com/doi/full/10.1186/s12970-019-0312-9).

### 2.2 Grasa (segundo)

- **20–35 % de las kcal** (default propuesto: **25 %**). Nunca <20 % sostenido.
- Suelo: **0,6 g/kg/día**.
> Fuentes: [AND/DC/ACSM 2016](https://pubmed.ncbi.nlm.nih.gov/26920240/) · [Helms 2014](https://pmc.ncbi.nlm.nih.gov/articles/PMC4033492/).

### 2.3 Hidratos (el resto, validado por banda)

| Carga de entrenamiento semanal | HC g/kg/día |
|---|---|
| Ligera (fuerza o <1 h/día) | 3–5 |
| Moderada (~1 h/día) | 5–7 |
| Alta (1–3 h/día resistencia) | 6–10 |

`HC = (kcal_objetivo − kcal_proteína − kcal_grasa) / 4`. Si el resultado cae por debajo de la banda en un usuario `rendimiento`, **reducir el déficit** en vez de recortar más hidratos.
> Fuente: [AND/DC/ACSM 2016](https://pubmed.ncbi.nlm.nih.gov/26920240/) · trail 5–8 g/kg [ISSN ultra 2019](https://www.tandfonline.com/doi/full/10.1186/s12970-019-0312-9).

### 2.4 Periodización de hidratos ("fuel for the work required")

Dos niveles en el MVP, etiquetando cada día del `PLAN_NUTRICION` según el tipo de `SESION` de ese día:
- **Día ALTO** (tirada larga, calidad/intensidad, o víspera): banda alta (+1–2 g/kg sobre el promedio).
- **Día BAJO** (descanso o solo fuerza/movilidad): banda baja (−1–2 g/kg).

Se mantienen la proteína y las kcal semanales objetivo.
> Fuente: [Impey et al. 2018](https://link.springer.com/article/10.1007/s40279-018-0867-7).

### 2.5 Dieta y alergias (NUTRI-022)

Antes de elegir receta para cada hueco de comida, el candidato se filtra
por `Rules::RecipeFilter`:

- **Alergias** (`PROFILE.allergies`): restricción dura — una receta con
  cualquier alérgeno declarado (agregado de los `ALLERGENS_BY_FOOD` de sus
  ingredientes) queda excluida sin excepción, nunca se sirve.
- **Dieta** (`PROFILE.diet_prefs`): filtro de catálogo — la receta debe
  satisfacer cada preferencia declarada. "Vegano" satisface también
  "vegetariano" aunque el tag `vegetarian` no se repita en la receta (es
  un subconjunto nutricional, no un dato que el catálogo deba garantizar
  por repetición).
- **Hueco sin cobertura**: si ningún candidato elegible queda para un
  slot, se omite (no se sirve nada prohibido) y se reporta en
  `unfilled_meals` en la respuesta de la API.

Valores cerrados: `diet_prefs` ∈ {`vegetarian`, `vegan`, `gluten_free`,
`lactose_free`}; `allergies` ∈ {`huevo`, `lactosa`, `frutos_secos`,
`marisco`, `gluten`} — pescado y marisco comparten el único valor
`marisco` en el MVP 1 (simplificación aceptada, pendiente de revisión del
socio experto si hiciera falta distinguirlos clínicamente). Un valor no
reconocido ya guardado (texto libre anterior a la lista cerrada) se ignora
al filtrar (fail-open, como `Rules::InjuryZoneMap`); al guardar el perfil
solo se aceptan valores cerrados.

---

### 2.6 Variedad semanal y huecos de comida (NUTRI-027) — PROVISIONAL

- **Hueco de comida:** una receta encaja en un hueco (`breakfast`/`lunch`/`dinner`/`snack`)
  si lleva ese tag o no lleva ninguno (sin tag encaja en cualquiera). El catálogo
  base etiqueta todas sus recetas. Si la dieta o las alergias no dejan ninguna para
  el hueco, se usa cualquier receta apta antes que dejarlo vacío.
- **Variedad:** para cada hueco se elige la receta con kcal más cercanas al objetivo
  del hueco, **penalizando 80 kcal por cada vez que ya se sirvió esa semana**. Así
  una receta ligeramente peor ajustada pero no usada gana a repetir la más cercana.
  A cambio, la media diaria queda algo más lejos del objetivo; la ración es siempre 1,
  así que los objetivos altos (> ~2.100 kcal) no se alcanzan solo con elegir receta.
- **Mínimos del catálogo base** (los comprueba `spec/lib/tasks/catalog_variety_spec.rb`):
  8 recetas de desayuno, 12 de comida, 12 de cena y 8 de merienda, y al menos 2 por
  hueco para cualquier combinación de dietas; en una semana generada ninguna
  receta aparece más de 2 veces y hay al menos 16 distintas de 28.
- **Fuerza:** cada grupo muscular tiene 2 variantes por nivel y material; el
  generador las rota entre las sesiones de la semana (sesiones consecutivas no
  repiten ejercicios). También rota los grupos: caben 5 ejercicios por sesión y hay
  6 grupos, así que cada sesión descansa uno distinto. Todo ejercicio
  tiene al menos una alternativa del mismo tipo y grupo muscular.

Los valores (80 kcal, mínimos, máximo de repeticiones) son defaults propuestos,
pendientes de validar por el socio experto.

## 3. Lógica de ajuste del check-in semanal

**Principio (imitando a MacroFactor):** actuar sobre la **tendencia de peso**, no sobre una pesada aislada. `ritmo = (peso_actual − peso_hace_2_semanas) / 2` en %/semana. Ajustes pequeños y con confirmación de 2 semanas.

### Reglas (condición → acción)

| # | Condición | Acción |
|---|---|---|
| **R1** Estancamiento en déficit | `perder_grasa` Y ritmo > −0,25 %/sem ≥2 sem Y adherencia ≥80 % | Reducir kcal **5–10 %** (100–250 kcal), sin bajar del suelo EA |
| **R2** Baja adherencia | adherencia <80 % | **No tocar** kcal/macros; mensaje de simplificación (el problema es ejecución, no plan) |
| **R3** Pérdida demasiado rápida | ritmo < −1,25 %/sem 2 sem (o <−1 % si magro) | Subir kcal **5–10 %** |
| **R4** Superávit descontrolado | `fuerza` Y ritmo > +0,5 %/sem 2 sem → −100/200 kcal · ritmo < +0,25 %/sem 2 sem Y adher. ≥80 % → +100/200 kcal | Ajustar kcal |
| **R5** Hambre alta en déficit | hambre ≥4 en ≥2 check-ins Y `perder_grasa` | Subir proteína a banda alta (2,2–2,4 g/kg) + recetas altas en fibra/volumen; mantener kcal |
| **R6** Diet break | déficit continuado ≥8–12 sem O (hambre ≥4 Y energía ≤2) | 1–2 semanas a mantenimiento (manteniendo proteína), luego reanudar |
| **R7** Fatiga/recuperación | energía ≤2 Y sueño ≤2 | Reducir volumen de entreno **20–30 %** esa semana + higiene de sueño; verificar EA ≥30 |
| **R8** Deload | rpe_medio ≥8 Y rendimiento ≤2 durante 2 sem | Semana de descarga: volumen **−50 %**, intensidad **−10 %** |
| **R9** Plan que no cabe | entrenos_hechos / programados < 0,7 durante 2 sem | Regenerar plan con `dias_semana = entrenos_hechos` reales |
| **R10** Digestión | `digest_*` bajo (ver microbiota) | Sustituir recetas problemáticas sin tocar kcal; si persiste 3+ sem → recomendar profesional |
| **R11** Molestia/lesión nueva | zona declarada | Excluir ejercicios de esa zona + movilidad; bandera de derivación si dolor persistente |

### Meta-reglas (gobernanza)

- Máximo **un ajuste calórico por check-in**, nunca >±10 % de una vez.
- Tras un ajuste calórico, **2 semanas de histéresis** antes de otro del mismo signo (evita el ping-pong).
- **Prioridad** si varias reglas se disparan: seguridad (R11, suelos EA) > recuperación (R7, R8) > adherencia (R2, R9) > calorías (R1, R3, R4) > confort (R5, R10).
- Todo ajuste se persiste en `AJUSTE` con la regla disparada (trazabilidad para la IA del MVP 3).

### Con entrenador: el ajuste espera su decisión (NUTRI-061)

Para un cliente con entrenador (vínculo activo), el motor sigue calculando el ajuste
con estas reglas, pero **no lo aplica**: lo guarda como propuesta en `checkin_reviews`
y espera a que el entrenador lo aplique, lo modifique o lo descarte. Hasta entonces
no hay `adjustments` ni se regenera el plan. Los límites del entrenador al modificar
(**calorías ±20 %, volumen entre −60 % y +30 %**) son **PROVISIONALES**, a validar
con el socio experto. El deportista sin entrenador no cambia.

### Aplicación semana a semana (NUTRI-021)

El ajuste se aplica **de forma incremental sobre el plan de la semana
anterior**, no como un recálculo desde cero cada vez: `kcal_semana_nueva =
kcal_semana_anterior × (1 + delta_kcal_pct)` (acotado por el suelo de
disponibilidad energética), y de forma análoga el volumen de entreno dentro
del rango de series de la plantilla de nivel. Sin plan anterior (primera
semana de un usuario), se calcula desde cero con `CalorieCalculator#target`
como hoy. Esto mantiene la coherencia con la meta-regla de "como mucho un
ajuste por check-in": cada semana suma solo el delta de **esa** semana, no
un histórico acumulado de todas las anteriores. Generación disparada por
job async tras el check-in (`RegenerateWeeklyPlansJob`); cambios de perfil o
de lesión regeneran la semana activa en el momento, sin esperar al próximo
check-in. Ver `context/decisions/incremental-weekly-adjustment.md`.

> Fuentes: [MacroFactor algorithms](https://macrofactor.com/expenditure-v3/) · [Helms 2014](https://pmc.ncbi.nlm.nih.gov/articles/PMC4033492/) · [MATADOR / diet break](https://www.nature.com/articles/ijo2017206) · [sueño y lesión](https://www.ncbi.nlm.nih.gov/pmc/articles/PMC11779686/) · [sRPE Foster](https://pmc.ncbi.nlm.nih.gov/articles/PMC5673663/).

---

### 3.5 Racha y cumplimiento (NUTRI-025) — PROVISIONAL

Default propuesto, pendiente de validar con el socio experto (§5, punto 12). Implementado en `Rules::Compliance` (PORO puro) y `ComplianceQuery`; se expone en `GET /progress` → `compliance`.

**Día cumplido** (fecha = `starts_on + day − 1` del plan; si hay planes solapados manda el de `starts_on` más reciente):
- **Día de entreno**: hay ≥ 1 sesión no `rest`. Cumplido si **todas** están completadas. Las comidas no cuentan (el entreno es el compromiso).
- **Día de descanso/nutrición**: sin sesión no `rest` pero con comidas. Cumplido con ≥ 2 comidas completadas (todas si hay menos de 2).
- **Sin plan**: `none`, neutro (ni cuenta ni rompe).
- No cumplido: `missed` si es pasado, `pending` si es hoy (nunca rompe la racha), `future` si es posterior.
- Completar tarde sigue contando para el día planificado; las completions de planes que ya no existen se ignoran.
- **Semana regenerada in situ** (cambio de perfil o lesión): lo completado antes sigue contando para su plan y su día, aunque la sesión o la comida se haya recreado. Límite conocido: un día pasado que era de descanso y pasa a ser de entreno en la semana nueva se evalúa como día de entreno.

**Racha**: días `fulfilled` consecutivos hasta hoy (o ayer si hoy está `pending`); los `none` son transparentes y un `missed` la corta. No la limita la ventana de 8 semanas (tope técnico: 365 días).

**Cumplimiento semanal** (semanas ISO lun–dom, últimas 8): `percent = días cumplidos / días planificados × 100`, redondeado, contando solo días planificados ≤ hoy (hoy solo si está cumplido). `percent = null` si no hay días planificados (no se inventan cifras).

## 4. Generación de entrenamiento

### 4.1 Carrera (trail y asfalto)

- **Distribución 80/20:** ~80 % baja intensidad (Z1-Z2), ~20 % media-alta. Regla MVP: **máx. 1 sesión de calidad por cada 3–4 de carrera**.
- **Progresión de volumen:** (a) volumen semanal +≤10 %; (b) tirada larga ≤ +10 % sobre la más larga de los últimos 30 días; (c) descarga (−30/40 %) cada 4ª semana.
- **Fuerza para corredores:** mínimo 1, ideal 2 sesiones/semana (mejora economía de carrera).
- **Trail vs asfalto:** misma arquitectura; trail añade desnivel, fuerza unilateral de pierna y estabilidad de tobillo/core.
- **Concurrente (carrera + fuerza):** días duros duros y fáciles fáciles; si coinciden, separar ≥6 h; fuerza pesada nunca la víspera de la tirada larga.

> Fuentes: [80/20 revisión 2024](https://pmc.ncbi.nlm.nih.gov/articles/PMC11679080/) · [tirada larga BJSM 2025](https://pmc.ncbi.nlm.nih.gov/articles/PMC12421110/) · [fuerza y economía de carrera 2024](https://pmc.ncbi.nlm.nih.gov/articles/PMC11052887/) · [entreno concurrente 2025](https://www.frontiersin.org/journals/sports-and-active-living/articles/10.3389/fspor.2025.1692399/full).

#### 4.1.1 Qué hacer en una sesión de carrera (NUTRI-107) — PROVISIONAL

> **PROVISIONAL: ningún valor de este apartado está validado por el socio experto** (§5, punto 11). Viven en `config/rules_engine.yml` → `run_sessions`.

El motor guarda de una carrera solo el tipo (`run`, `run_quality`) y los minutos. `Rules::RunSessionGuide` convierte eso, al leer el plan, en calentamiento, parte principal, vuelta a la calma e intensidad. No guarda nada ni cambia el plan. Solo se aplica a sesiones del motor, sin ejercicios y de **10 minutos o más**.

**Reparto de los minutos**

| Bloque | Parte de la sesión | Mínimo y máximo |
|---|---|---|
| Calentamiento | 33 % | 5–10 min |
| Vuelta a la calma | 17 % | 5–10 min |
| Parte principal | el resto | — |

Calentamiento y vuelta a la calma no pasan juntos del 50 % de la sesión; si pasan, se reducen en proporción.

**Formato e intensidad** (RPE: esfuerzo percibido de 1 a 10)

| Sesión | Fase del objetivo | Formato | Zona | RPE |
|---|---|---|---|---|
| `run` | cualquiera | continua | Z2 | 3–4 |
| `run_quality` | `base` | tempo | Z3 | 5–6 |
| `run_quality` | `build`, `peak`, `taper` o sin fase | series | Z4 | 7–8 |

**Por nivel** (sin nivel en el perfil: principiante)

| Nivel | Tempo continuo máximo | Series (trabajo / recuperación) | Series máximas |
|---|---|---|---|
| Principiante | 20 min | 2 / 2 min | 6 |
| Intermedio | 30 min | 4 / 2 min | 5 |
| Avanzado | 40 min | 5 / 2 min | 6 |

- Los minutos de la parte principal que sobran (tras el tempo máximo o las series) se corren suaves.
- Las series son las que caben (trabajo + recuperación), hasta el máximo del nivel.
- Si no caben al menos 2, se usan series de 1 min con 1 min de recuperación.
- En `taper` se hace el 60 % de las series que cabrían (mínimo 2, sin pasar de las que caben).

### 4.2 Fuerza (por nivel — base ACSM)

| Nivel | Frecuencia | Series/ejercicio | Reps/carga | RPE (RIR) |
|---|---|---|---|---|
| Principiante | 2–3 d/sem, full-body | 1–3 | 8–12RM (~60–70 % 1RM) | 6–7 (RIR 3–4) |
| Intermedio | 3–4 d/sem | 3–4 | 6–12 énfasis | 7–8 (RIR 2–3) |
| Avanzado | 4–6 d/sem | múltiple, periodizado | bloques 1–6RM | 7–9 (RIR 1–3) |

- Multiarticulares grandes antes que accesorios.
- Volumen semanal por grupo como variable de progresión (~8–10 series/grupo/sem al inicio; subir gradual; deload al acumular fatiga).
- **Material** (`casa`/`gimnasio`): filtrar catálogo `EJERCICIO.material` + tabla de equivalencias por patrón (empuje/tracción/rodilla/cadera/core). En casa: compensar con tempo, pausas, unilaterales, más reps.
- **Lesión/zona:** excluir ejercicios cuyo patrón implique `LESION.zona`; sustituir + bloque de movilidad.

> Fuente: [ACSM Progression Models 2009](https://tourniquets.org/wp-content/uploads/PDFs/ACSM-Progression-models-in-resistance-training-for-healthy-adults-2009.pdf) · [RP volume landmarks](https://rpstrength.com/blogs/articles/training-volume-landmarks-muscle-growth).

### 4.3 Mapeo días × minutos → sesión

| `dias_semana` | Corredor | Fuerza |
|---|---|---|
| 2 | 1 rodaje fácil + 1 mixta (calidad corta + fuerza 20') | 2 full-body |
| 3 | 2 fáciles + 1 calidad; fuerza 2×20' | 3 full-body |
| 4 | 2 fáciles + 1 calidad + 1 tirada larga; 1–2 bloques fuerza | 4 (torso/pierna ×2) |
| 5–6 | 3 fáciles + 1 calidad + 1 larga + 1 fuerza dedicada | 4–5 periodizado |

| `min_sesion` | Fuerza | Carrera |
|---|---|---|
| 30 | 4–5 multiarticulares, 2–3 series, descansos 60–90 s o superseries | Rodaje corto Z2 o intervalos (10'+15'+5') |
| 45 | 5–6 ejercicios, 3 series | Rodaje Z2 40' o calidad estándar |
| 60+ | 6–8 ejercicios, 3–4 series, descansos 2–3' | Tirada larga (cap +10 %) o calidad completa |

Estructura fija de toda sesión: `calentamiento (5–10') → bloque principal → accesorio/core → vuelta a la calma/movilidad`, recortando por la cola cuando faltan minutos (lo esencial primero).

### 4.4 Alcance por deporte (NUTRI-049)

El catálogo de deportes (`sports`, ver `docs/02-datos/esquema-bd.md` §SPORT) tiene once claves, pero el motor del MVP 1 solo sabe planificar cuatro. Lo marca la columna `engine_supported`:

| Reglas propias del motor | Deportes (`key`) |
|---|---|
| Sí (`engine_supported: true`) | `gym`, `trail`, `road` (running), `strength`. También un perfil **sin deporte** |
| No: plan general de fuerza sin entrenador; planificación manual con entrenador | `boxing`, `padel`, `hyrox`, `crossfit`, `cycling`, `swimming`, `general` |

- **Gimnasio (`gym`, NUTRI-115) — PROVISIONAL:** el motor lo trata como `strength`: plantilla de fuerza (no corredor, §4.3), niveles y volumen de §4.2 y MET de fuerza. Sus candidatos son los ejercicios publicados de `gym` y de `strength` (comparten catálogo: `Sport.content_keys`, sin filas duplicadas), de `general` o sin deporte. Es la respuesta por defecto, no una metodología propia de gimnasio (hipertrofia, splits por grupo muscular): pendiente de validar por el socio experto (§5, punto 14).
- **Deporte no soportado sin entrenador activo (NUTRI-108, PROVISIONAL):** se genera un **plan general**, el más cercano que sabe hacer el motor: la plantilla de fuerza (no corredor, §4.3), todas las sesiones de fuerza, con ejercicios sin deporte, `general` o de deportes `engine_supported` y respetando las lesiones. No es un plan específico del deporte. Pendiente de validar por el socio experto (§5).
- **Deporte no soportado con entrenador activo:** el perfil se guarda, pero `POST /training-plans/generate` responde `422 { error }` con un mensaje i18n y no crea nada: lo planifica el entrenador.
- **Job semanal** (`RegenerateWeeklyPlansJob`): sin entrenador regenera la nutrición y el plan general; con entrenador (y planes automáticos activos) regenera la nutrición y **omite el entreno** sin error, para que Sidekiq no reintente algo que nunca puede salir bien.
- **Ejercicios candidatos:** el motor solo elige ejercicios publicados **sin deporte**, de `general` o de un deporte `engine_supported` (para `gym`, también los de `strength`). Los ejercicios de boxeo, Hyrox, CrossFit… del catálogo (aunque sean de tipo `strength`) no entran nunca en un plan del MVP 1, tampoco en el general.
- **Calorías:** el MET de los deportes no soportados es el de fuerza (fallback PROVISIONAL, §1.2).
- La metodología de cada deporte nuevo (plantillas de sesión, progresión) es trabajo del MVP 2 con el socio experto. Cuando un deporte la tenga, se marca `engine_supported` en `config/sports.yml`.

---

## 4.5. Referencia: nivel de detalle del socio experto (visión, no MVP 1)

El socio experto genera hoy manualmente planes con un nivel de detalle bastante
por encima de lo que produce el motor de reglas del MVP 1. Ejemplo real
(anonimizado, recibido 2026-07-26) para un objetivo de pérdida de grasa con
oposición física:

- **Múltiples opciones por comida** (3–5 alternativas intercambiables por
  desayuno/almuerzo/cena, con gramajes exactos por ingrediente), no una receta
  fija por slot.
- **Periodización explícita de 4 semanas** (adaptación → carga → intensificación
  → puesta a punto), con volumen/intensidad ajustados semana a semana — el MVP 1
  genera una semana sin periodización multi-semana.
- **Suplementación recomendada** (creatina, omega 3, vitamina D, cafeína,
  proteína whey) — fuera de scope del motor de reglas actual.
- **Objetivo secundario específico** (pruebas físicas de oposición con baremos
  numéricos) más allá de los `objetivo`/`deporte` que contempla `PERFIL` hoy.
- **Preferencias/aversiones en texto libre** ("no le gusta pescado guisado",
  horarios de comida exactos) — el MVP 1 solo tiene `diet_prefs`/`allergies`
  como campos de texto simples, sin ese nivel de granularidad en el generador.

**No implica cambios de scope para el MVP 1** — es la referencia de a dónde
apunta el producto cuando el generador se apoye en IA (MVP 3, ver
`docs/01-producto/documento-maestro.md` y la nota de "IA generativa de
catálogo" en `CLAUDE.md`) y en un motor de reglas más rico validado por el
experto. Vale como criterio al resolver varios puntos del checklist §5 —
especialmente 3 (matriz de macros), 4 (periodización), 6 (progresión), 7
(plantillas de sesión) y 8 (tablas de equivalencia) — y como semilla de
requisitos si en el futuro se amplía `PLAN_NUTRICION`/`PLAN_ENTRENO` a
opciones múltiples por comida o periodización multi-semana explícita.

---

## 5. Decisiones para el socio experto (checklist de validación)

Cada punto tiene un default propuesto arriba; el experto confirma o cambia:

1. **Fórmula BMR y factor de actividad** — ¿Mifflin default + Katch-McArdle con %grasa? ¿Modelo partido NEAT+EAT o multiplicadores clásicos a la baja? ¿METs por tipo de sesión? ¿MET propio para boxeo, pádel, Hyrox, CrossFit, ciclismo y natación (hoy fallback al de fuerza, §1.2)?
2. **Magnitud déficit/superávit por perfil** — punto exacto dentro de −15/−25 % y +5/+20 % según %grasa/sexo/nivel. ¿Suelo EA 30 kcal/kg MLG como hard cap? ¿Qué hacer si no informan %grasa (estimar por CUN-BAE/Deurenberg, o suelo kcal absoluto)?
3. **Matriz de macros objetivo × deporte** — ¿2,0 o 2,4 g/kg proteína en déficit? ¿HC 5–7 o 6–8 para el corredor de 4 días? ¿% grasa default 25 %?
4. **Periodización de HC** — ¿2 o 3 niveles? ¿delta ±1 o ±2 g/kg? ¿a todos o solo a `rendimiento`?
5. **Umbrales del check-in (R1–R11)** — corte de adherencia (¿80 %?), definición de "estancado" (±0,25 %/sem), ventana de confirmación (2 sem), magnitud de ajuste (±5–10 %), gatillos del diet break (8 o 12 sem), y la **semántica de cada escala 1–5** (qué significa "energía 2") para respuestas consistentes.
6. **Progresión de carrera** — ¿cap semanal 10 % o más permisivo con cap estricto solo en tirada larga? ¿descarga cada 4ª semana fija o disparada por fatiga (R7/R8)?
7. **Plantillas de sesión (§4.3)** — validar tablas días×minutos, RPE por nivel, regla "duro con duro".
8. **Tablas de equivalencia** — ejercicios por patrón/material/lesión, y recetas por etiqueta (contenido experto puro, no hay paper que lo dé hecho).
9. **Criterios de derivación (red flags)** — dolor persistente, síntomas de RED-S, pérdida >1,5 %/sem no buscada, digestión crónica baja: cuándo el motor deja de ajustar y recomienda profesional. Relevante también legalmente.
10. **Plan general para deportes sin reglas (§4.4)** — ¿vale la plantilla de fuerza para un deportista sin entrenador de boxeo, pádel, natación…, o hay deportes en los que es preferible no generar nada?
11. **Sesiones de carrera (§4.1.1)** — ¿reparto de calentamiento y vuelta a la calma (33 % y 17 %, 5–10 min)? ¿Zonas y RPE por formato (Z2 3–4, Z3 5–6, Z4 7–8)? ¿Tempo en base y series en el resto, también sin fase y para principiantes? ¿Series, recuperaciones y tempo máximo por nivel? ¿Recorte al 60 % en `taper`? ¿Mínimo de 10 min para dar guía? ¿Deben suavizarse las carreras con fatiga (R7), descarga (R8) o lesión (R11)? Hoy la guía no tiene en cuenta los check-ins (NUTRI-109).
12. **Racha y cumplimiento (§3.5)** — ¿Qué es un día cumplido? Hoy: entreno = todas las sesiones hechas; día sin entreno = ≥ 2 comidas marcadas. ¿Basta con 2 comidas o hay que exigir un porcentaje? ¿Los días de descanso sin comidas deben contar o ser neutros? ¿Una semana con pocos días planificados debe mostrar el porcentaje?
13. **Catálogo y plantillas multideporte (NUTRI-114) — PROVISIONAL** — revisar los ejercicios de `backend/db/catalog/exercises/*.yml` (nombres, pasos, métricas, nivel y material) y las plantillas de `backend/db/catalog/templates/*.yml` (sesiones, semanas, programas y días de dieta; progresiones de las descripciones). Los pesos y distancias oficiales de Hyrox están escritos de memoria y hay que contrastarlos con la normativa. Los ejercicios nuevos nacen con `engine_candidate = false`: se activa uno a uno, tras revisarlo, para que el motor automático pueda prescribirlo (hoy el motor excluye lesiones por grupo muscular y no conoce `full_body`).
14. **Gimnasio planificado como fuerza (§4.4, NUTRI-115) — PROVISIONAL** — ¿vale la plantilla de fuerza (niveles, volumen, MET de fuerza) para un cliente de gimnasio sin entrenador, o hace falta una metodología propia (hipertrofia, división por grupos musculares, MET propio)? ¿Es correcto que gimnasio y fuerza compartan ejercicios y plantillas?
