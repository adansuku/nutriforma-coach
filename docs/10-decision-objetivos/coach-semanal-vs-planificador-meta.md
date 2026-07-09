# Decisión de producto: ¿coach semanal o planificador hacia una meta?

**Versión 1.0 — documento para decidir entre los socios**
Documento interno · producto

Uno de los socios propone que la app planifique hacia un **objetivo concreto con fecha** (ej. "una carrera de 10K el 30 de agosto") en vez de solo acompañar con objetivos genéricos permanentes. Este documento compara ambos modelos, con investigación de cómo lo hacen las apps de referencia, para decidir con criterio.

> **Contexto de la decisión ya tomado:** los objetivos con meta se consideran **centrales** al producto, y la IA debe operar **dentro de las reglas validadas por el experto** (no generación libre). Este documento recomienda el cambio y describe el camino y su coste.

---

## 1. Los dos modelos en una frase

| | **Coach semanal** (lo actual) | **Planificador hacia una meta** (lo propuesto) |
|---|---|---|
| Pregunta al usuario | "¿Qué objetivo permanente tienes?" (perder grasa, fuerza, salud) | "¿A qué meta con fecha quieres llegar?" (10K el 30/08) |
| Horizonte | Semana a semana, sin final | Desde hoy hasta la fecha del evento |
| Estructura | Un plan semanal que se ajusta con el check-in | Un plan multi-semana por **fases** hacia la fecha |
| Sensación | "Un entrenador que me acompaña" | "Un entrenador que me lleva de A a B" |

El segundo es un **superconjunto** del primero: el objetivo genérico sigue existiendo como el caso "sin fecha".

---

## 2. Cómo lo hacen las apps de referencia (investigación)

**El patrón universal: planificar "hacia atrás" desde la fecha, en 4 fases.**
Todas las apps y metodologías serias parten de la fecha de carrera y cuentan hacia atrás, repartiendo las semanas en:
- **Base** — resistencia aeróbica, volumen fácil.
- **Build** — se mete umbral e intensidad específica.
- **Peak** — máximo volumen justo antes de reducir.
- **Taper** — se baja el volumen manteniendo intensidad para llegar fresco.

TrainingPeaks lo formaliza en macrociclo (temporada) → mesociclo (bloque 3-6 semanas) → microciclo (la semana), "empezando por identificar el evento y trabajando hacia atrás".

**Cómo piden el objetivo (onboarding):**
- **Garmin Coach**: fecha de carrera + nivel actual + días/semana. Sugiere una fecha recomendada según el entrenamiento necesario.
- **Runna** (la más cercana a lo que queremos): pides distancia o fecha, y — clave — tu **tiempo ACTUAL, no el objetivo**, para fijar ritmos seguros. Si actualizas tu 5K, ajusta el 10K y la media automáticamente.
- **Nike / adidas / Hal Higdon**: eligen fecha o distancia y generan el calendario completo.

**Duraciones mínimas recomendadas (benchmark de Runna):**

| Distancia | Semanas mínimas |
|---|---|
| 5K | 8+ |
| 10K | 10+ |
| Media | 12+ |
| Maratón | 16+ |

**El caso difícil — "una carrera en un mes":** las apps o (a) comprimen fases con aviso, o (b) exigen una base de forma. Nike permite 10K en 4 semanas "solo si ya tienes base". Runna pone un suelo de ~6 semanas. **Nutriforma necesita una regla de viabilidad**: si faltan pocas semanas para el nivel del usuario, avisar ("te preparo para terminarla, no para tu mejor marca") o proponer alternativa (mover fecha, o un 5K intermedio primero).

---

## 3. El hallazgo clave: IA vs reglas

**Las apps líderes NO generan planes con IA libre.** Usan plantillas/reglas diseñadas por entrenadores + una capa algorítmica de ajuste:

- **Runna**: "Los planes no los crea la IA — los diseñan entrenadores usando principios probados. Un algoritmo los adapta. La IA se usa para monitorizar progreso e insights, **no para escribir los entrenos**."
- **Garmin**: planes de entrenadores reales; adaptación algorítmica sobre datos.
- **TrainingPeaks**: estructura + coach humano.

**Esto valida exactamente la decisión de Nutriforma** ("IA dentro de reglas validadas"). El pivote a meta+fecha **no cambia la filosofía**; solo añade una capa de plantillas de fases que el experto valida (igual que hoy valida las tablas del motor).

---

## 4. Qué cambia y qué NO cambia

### NO cambia (se reutiliza casi todo) ✅
- El motor de reglas, fórmulas de calorías/macros, las 11 reglas de ajuste del check-in.
- Los catálogos (recetas, ejercicios), el admin, la app, la infraestructura.
- Varios umbrales del motor actual ya sirven: descarga cada 4ª semana (§4.1), periodización de hidratos día alto/bajo (§2.4).
- La filosofía "IA dentro de reglas validadas".

### SÍ cambia
- **Datos:** nace `GOAL` (tipo evento, distancia, fecha objetivo, tiempo actual, nivel, prioridad), un `MACROCICLO` (deriva las semanas de la fecha) y `FASE` (base/build/peak/taper con sus parámetros). **El plan semanal actual se convierte en un microciclo con FK a una fase**, de la que hereda volumen/intensidad/hidratos. Se reutiliza la maquinaria semanal.
- **Motor:** un módulo nuevo **"repartidor de fases"** (dado n_semanas + distancia + nivel → asigna fases). Umbrales listos de la investigación: taper = reducir volumen **41-60 %**, mantener intensidad, **7-21 días** según distancia; pico ~3 semanas antes.
- **Nutrición por fase** (novedad potente y vendible): la banda de hidratos escala por fase. **Excepción crítica:** durante el taper NO bajar calorías/hidratos aunque baje el volumen (error clásico); en semana de carrera, subir hidratos (carga escalada según duración del evento, baja en fibra/grasa). Esto exige que las reglas del check-in sean **conscientes de la fase** para no "corregir" a la baja lo que la fase sube a propósito.

---

## 5. Coste y recomendación

**Esfuerzo:** medio. No es rehacer, es **añadir una capa por encima** de lo que ya funciona. El grueso del motor, catálogos, admin y API se conserva. El trabajo nuevo se concentra en: la entidad `GOAL` + fases, el repartidor de fases en el motor, la conciencia de fase en el check-in, y el onboarding + la vista de línea de tiempo.

**Riesgo principal:** la **regla de viabilidad** ("una carrera en un mes" para alguien sin base). Hay que decidir con el experto el comportamiento: comprimir con aviso honesto vs. rechazar/proponer alternativa. Es una decisión de producto además de técnica.

**Recomendación:** ir hacia el **planificador con meta**, porque (a) los socios ya lo consideran central, (b) es más vendible ("prepárate para tu carrera" vende más que "mejora tu salud"), (c) las apps líderes lo hacen así y valida la filosofía de IA+reglas, y (d) el coste es asumible porque se reutiliza casi todo. El objetivo genérico se mantiene como modo "sin fecha".

**Qué NO hacer:** IA generando planes libremente. Ni las apps líderes lo hacen, y en un producto de salud/deporte es el flanco de riesgo (lesiones, RED-S). La IA va **por encima** de las reglas del experto, ajustando y personalizando, no diseñando desde cero.

---

## 6. Decisiones tomadas por los socios

1. **Cuándo:** el planificador con meta se construye **después de la app móvil**. Primero se termina el móvil sobre el modelo actual (objetivo genérico); las metas con fecha llegan como fase siguiente. → Esto es una decisión **documentada, no trabajo inmediato**.
2. **Meta no realista:** la app **avisa al usuario** de que la meta no es realista (regla de viabilidad con mensaje honesto), en lugar de rechazarla en silencio. Puede seguir con un plan comprimido dejando claro el matiz ("te preparo para terminarla, no para tu mejor marca").
3. **Alcance de eventos:** **todos los deportes desde el diseño** (carrera asfalto/trail, Hyrox, CrossFit, fuerza…), con arquitectura extensible para **seguir añadiendo** tipos de evento. No empezar solo con carrera.
4. **Validación de plantillas de fases:** las validan **los socios (tú y tu compañero) de momento**, sin bloquear en el socio experto externo.

## 7. Implicación para el roadmap

- **No se construye ahora.** El siguiente paso del producto es la **app móvil (Expo)** sobre el modelo actual.
- Cuando la app esté, se aborda el pivote: entidad `GOAL` + fases + repartidor de fases en el motor + nutrición consciente de fase + onboarding de meta + vista de línea de tiempo. Diseñado para todos los deportes desde el inicio (decisión 3).
- El objetivo genérico permanente se mantiene como el modo "sin fecha".

> Fuentes de la investigación (TrainingPeaks, Runna, Garmin, Nike, adidas, Hal Higdon, meta-análisis de tapering PLOS One 2023, guías de carga de hidratos). Disponibles si se quieren revisar.
