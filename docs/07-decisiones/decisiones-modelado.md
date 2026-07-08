# Decisiones de modelado — MVP 1

**Versión 1.0 — resolución de las decisiones abiertas del esquema de BD**
Documento interno · técnico

Resuelve las tres decisiones que quedaban abiertas en `02-datos/esquema-bd.md`, pensando en el MVP 1 sin bloquear MVP 2-4. Todas evitan migraciones destructivas al escalar.

---

## Decisión 1 — Recetas cerradas vs. alimentos sueltos → **Híbrido**

`RECETA` pasa a componerse de `ALIMENTO`s con cantidades (`RECETA_ALIMENTO`). El **generador del MVP 1 sigue trabajando solo a nivel receta** (elige por etiquetas + macros cacheados), pero el dato granular existe.

**Qué se ganaría (y por qué importa a futuro):**
- Escalado de raciones con precisión para cuadrar `kcal_obj` (patrón Eat This Much).
- Sustitución de ingrediente y variantes (vegetariana, sin lactosa) sin duplicar recetas.
- Alérgenos derivados del alimento, no de etiquetas manuales frágiles.
- Señal granular para la IA del MVP 3 ("rechaza recetas con legumbres") y para el tracking real.
- Campo `fibra_g` disponible para las métricas de microbiota.

**Base de datos de alimentos:** catálogo `ALIMENTO` **propio y curado** (200–500 alimentos bastan), sembrado desde **USDA FoodData Central** (dominio público/CC0, sin riesgo legal) y contrastado con **BEDCA** para nombres/alimentos españoles. Importar una vez, no depender de la API de BEDCA en runtime. Open Food Facts (ODbL, share-alike) se reserva para escaneo de productos envasados en fase futura, en fuente separada.

> Fuentes: [USDA FDC API](https://fdc.nal.usda.gov/api-guide/) (CC0) · [BEDCA](https://www.bedca.net/) · [Cronometer: pocas fuentes verificadas > crowdsourcing](https://support.cronometer.com/hc/en-us/articles/360018239472-Data-Sources).

Esquema concreto: ver `ALIMENTO`, `RECETA_ALIMENTO` y cambios en `RECETA`/`COMIDA` en `02-datos/esquema-bd.md`.

---

## Decisión 2 — Nivel de detalle del check-in → **6 obligatorios pre-rellenados + bloque opcional**

Regla que la guía: **un dato corto y regular vale más que uno rico e intermitente**. La conversión de formularios cae bruscamente pasados 5–7 campos; un check-in que se abandona en la semana 3 mata el motor de ajuste y deja sin histórico a la IA del MVP 3.

**Obligatorio (≤60 s, todo 1 tap salvo el peso):** `peso` (pre-rellenado con la última medida), `energia`, `hambre`, `sueno`, `adherencia` (1–5), `entrenos_hechos` (pre-calculado por el sistema, el usuario confirma).

**Opcional (sección plegada):** `digest_hinchazon` (0–3), `digest_transito` (1–7 Bristol), `rpe`, `rendimiento`, `molestias`.

**Medidas corporales fuera del check-in:** van a `MEDIDA` con cadencia mensual (la cintura no cambia de forma fiable en una semana y es el campo de más fricción). El peso puede registrarse a diario vía `POST /medidas`; el check-in usa la media semanal para reducir ruido (patrón MacroFactor).

Campo `extras` (JSON) en `CHECKIN` como válvula de escape para nuevas señales sin migración.

> Fuentes: [MacroFactor (peso/tendencia)](https://help.macrofactorapp.com/en/articles/21-weight-trend) · [Bristol validada (Plop)](https://plopdiary.com/en/) · [abandono de formularios](https://formstory.io/learn/form-abandonment-statistics/).

---

## Decisión 3 — Sustituciones → **Sobrescribir la fila + evento en tabla `SUSTITUCION`**

La fila del plan (`SESION_EJERCICIO`, `COMIDA`) se **actualiza** (el plan vigente es la verdad simple que renderiza el frontend y el PDF), y además se **registra un evento** en una tabla append-only.

Por qué compensa (coste: un INSERT extra en un endpoint que ya existe):
- **IA del MVP 3:** `SELECT original_id, count(*) ... GROUP BY 1` es el vector de rechazos del usuario. El `motivo` lo multiplica: "no me gusta" penaliza para siempre; "no tenía material" solo en contexto; "molestia" dispara revisión de lesiones.
- **Depuración/soporte:** distingue "el generador eligió mal" de "el usuario lo cambió".
- **Panel de entrenador (MVP 4):** el entrenador ve qué cambia su cliente, casi gratis.

Es la asimetría clásica: registrar el evento hoy cuesta minutos; reconstruirlo después es imposible. Referencias: Hevy nunca pierde el original ("Keep Original Routine"); Eat This Much convierte la personalización en preferencia persistente.

> Fuentes: [Hevy workout log](https://www.hevyapp.com/features/workout-log/) · [Eat This Much](https://www.eatthismuch.com/).

Esquema concreto: ver `SUSTITUCION` en `02-datos/esquema-bd.md`.

---

## Resumen

| Decisión | Resolución | Regla guía |
|---|---|---|
| Recetas vs alimentos | Híbrido: `ALIMENTO` + `RECETA_ALIMENTO`; generador a nivel receta | El dato granular debe existir aunque el MVP 1 no lo explote |
| Detalle del check-in | 6 obligatorios pre-rellenados + opcionales (incl. señales digestivas) | Dato corto y regular > rico e intermitente |
| Sustituciones | Sobrescribir fila + evento `SUSTITUCION` con `motivo` | El rechazo del usuario es la señal más barata de capturar y la más cara de reconstruir |
