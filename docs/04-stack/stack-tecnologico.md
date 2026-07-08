# Stack tecnológico — Nutriforma

**Versión 1.0 — decisión de stack para el MVP 1**
Documento interno · técnico

Este documento cierra el stack de desarrollo. A partir de aquí, el esquema de BD (`02-datos/`) y el contrato de API (`03-api/`) se aterrizan a esta tecnología concreta.

## Contexto que condiciona la decisión

- Equipo pequeño (1-2 desarrolladores). El fundador es **experto en Rails**; prioriza robustez y "pilas incluidas" sobre un ecosistema desacoplado.
- El **móvil es el producto core** (uso diario: check-in, plan del día, notificación semanal). Una versión web es opcional / posterior.
- El **motor de reglas** del MVP 1 es determinista (fórmulas y condicionales), no ML. Vive en el backend.
- El roadmap prevé **chat IA con la API de Claude en el MVP 3** (no ML propio) y un **panel de entrenador B2B en el MVP 4**.
- Presupuesto ajustado; prioridad en velocidad de validación del MVP sin rehacer al escalar.

## Stack elegido

| Capa | Elección | Por qué |
|---|---|---|
| **Backend** | **Rails 8 (modo API)** + Ruby | Esquema claramente relacional → Active Record 1:1. CRUD, migraciones, validaciones y API REST vienen en la caja. El fundador es experto: máxima velocidad. |
| **Base de datos** | **PostgreSQL** | UUID nativo, JSONB (campo `medidas`, `extras` del check-in), CTEs para las series de `/progreso`. Soporte de primera en Rails. |
| **ORM** | Active Record | Nativo de Rails; el esquema de `esquema-bd.md` se traduce directo a migraciones y modelos. |
| **App móvil** | **Expo / React Native (TypeScript)** | App nativa real en stores, mejor UX diaria. Exporta a web (react-native-web) → la versión web sale casi gratis si se necesita. |
| **Jobs / async** | **Sidekiq + Redis** | El estándar más maduro de Rails para regenerar planes, generar PDF y programar recordatorios de check-in. Robusto y probado a escala. |
| **Auth** | **JWT emitido por Rails** (`devise` + `devise-jwt`, o `Rails 8 authentication` + JWT) | Cumple el contrato `Authorization: Bearer <token>` tal cual. Sin dependencia de terceros de pago. |
| **Almacenamiento de ficheros** | **Active Storage** (fotos de progreso, PDFs) sobre S3 / almacenamiento compatible | Nativo de Rails; `foto_url` y los PDF se resuelven con URLs firmadas. |
| **PDF** | **Grover** (Puppeteer bajo Ruby, HTML→PDF) o **Prawn** | Grover da fidelidad de diseño reutilizando plantillas HTML; Prawn si se prefiere sin Chromium. Para `GET /planes-*/{id}/pdf`. |
| **Pagos** | **Stripe** (gema oficial) | Modelo freemium (Free / PRO 19,99 € / ELITE 29,99 €). Ver nota sobre comisiones. |
| **IA (MVP 3)** | **API de Claude** vía gema `anthropic` | Chat de coaching. Se consume igual de bien desde Ruby; no requiere segundo runtime. |

## Decisiones razonadas

### Por qué Rails y no Node.js

La recomendación inicial de investigación fue Node/Fastify por "TypeScript de punta a punta". Se descarta a propósito: para un equipo de 1-2 personas donde el fundador es experto en Rails, la productividad en el lenguaje conocido pesa más que compartir tipos entre app y backend. Node exige ensamblar router + validación + ORM + auth + migraciones a mano; Rails los trae incluidos. Este proyecto —esquema relacional, CRUD, motor de reglas como lógica de negocio pura— es un caso ideal para Rails, no una concesión.

### Por qué NO Python (de momento)

El motor de reglas del MVP 1 es determinista: fórmulas de calorías/macros y condicionales. Ruby lo cubre perfectamente como service object / PORO testeable. Python solo se justificaría con ML propio (modelos entrenados sobre el histórico), que **no** está en el roadmap: el MVP 3 es chat IA con la API de Claude, consumible desde Ruby. Si algún día hiciera falta ML, sería un microservicio aislado, no ahora. **Añadir Python hoy = segundo runtime, segundo deploy, cero beneficio.**

### Por qué Expo/React Native para el móvil y no Hotwire Native

El móvil es el producto core y se usa a diario, así que merece ser nativo (push nativas, offline, presencia en la home). Hotwire Native brilla cuando la web es el producto y el móvil es un extra —lo contrario de este caso—. El "coste" de un segundo lenguaje (TypeScript) ya se asumió al elegir Rails sobre Node; Expo simplemente pone ese TS donde aporta: la UI móvil. Además, Expo exporta a web, así que la versión web opcional se obtiene con el mismo código sin comprometerse ahora.

**Plan B:** si 1-2 devs no dan abasto con dos stacks, Rails + Hotwire Native (web envuelta en carcasa nativa) es el repliegue: un solo lenguaje, un solo repo. No es la elección de entrada, pero está ahí.

### El motor de reglas, desacoplado del framework

Se implementa como **service objects / POROs puros** (`perfil → plan`, `check-in → ajuste`), sin dependencias de Rails, testeables de forma aislada. En el MVP 3, el chat IA se añade como otra capa que llama a la gema `anthropic` sin tocar el motor. Ver `05-reglas/motor-reglas.md`.

### IA generativa de catálogo (MVP 3)

Además del chat coach, la IA (API de Claude, gema `anthropic`) se usará como **herramienta interna del admin** para escalar los catálogos, siempre con **revisión humana antes de publicar**:

- **Generar recetas y ejercicios nuevos** a partir de un prompt (deporte, objetivo, restricciones), para poblar el catálogo más rápido. El resultado entra en estado *borrador* y un experto lo aprueba.
- **Enriquecer datos**: calcular macros/etiquetas/alérgenos de una receta desde sus ingredientes, o clasificar un ejercicio por patrón/material/nivel.

- **Imágenes de recetas y ejercicios** con look & feel consistente. Cada `RECETA`/`EJERCICIO` lleva `imagen_url` a una imagen generada por IA siguiendo una **plantilla de marca** (estilo, encuadre, paleta, fondo comunes) para que todo el catálogo se vea coherente. Se generan en el admin, se revisan y se almacenan en Active Storage.

**Fuera de alcance (descartado por seguridad):** generación libre de recetas/ejercicios *bajo demanda del usuario final* sin revisión — implicaría riesgo de alérgenos, macros erróneos o ejercicios contraindicados por lesión. La app del usuario siempre consume el **catálogo curado**.

**Nota técnica sobre imágenes:** la API de Claude genera texto, **no imágenes**. La generación de imágenes requiere un modelo específico de texto-a-imagen (proveedor a decidir en el MVP 3). El "look & feel por plantilla" se logra con un *prompt base de marca* fijo + parámetros por ítem, y/o post-proceso (marco/overlay) al guardar. Las directrices visuales de esa plantilla viven en `08-diseno/`.

Trazabilidad: el contenido generado por IA se marca en la BD (`origen_ia`, `estado`) para distinguirlo del curado manualmente. Ver `02-datos/esquema-bd.md`. Se prepara el modelo de datos desde ahora, pero la capacidad se activa en el MVP 3.

## Nota sobre comisiones de pago (impacta la estrategia móvil)

Con PRO a 19,99 €/mes:

- **Stripe (checkout web):** ~1,5 % + 0,25 € por transacción europea ≈ **0,55–0,70 €** (≈3 %).
- **IAP de App Store / Play Store:** ~15 % (Small Business Program) ≈ **~3,00 €** (+1 % si se usa RevenueCat).

A 1.000 suscriptores PRO, la diferencia es del orden de **~31.000 €/año**. Recomendación: **cobrar por web con Stripe** (alta y pago fuera de las stores, legítimo), y solo añadir IAP nativo con RevenueCat más adelante si mejora la conversión —sin rehacer nada—. En la UE, el DMA permite enlaces de compra externa con comisión reducida. Revisar reglas de Apple antes de publicar en App Store.

## Coste de infraestructura estimado

| Escenario | Coste mensual aproximado |
|---|---|
| MVP (<100 usuarios) | ~10–20 € (hosting Rails + Postgres + Redis en un PaaS tipo Render/Railway/Fly, o VPS) |
| ~1.000 usuarios | ~60–90 € + comisiones de pago (~3 % del revenue) |

Muy por debajo del margen de un puñado de suscriptores PRO. El coste de la IA del MVP 3 (Claude Haiku para chat de coaching) es del orden de céntimos por usuario/mes.

## Riesgos y mitigaciones

- **Dos stacks (Ruby + TypeScript):** el precio de tener móvil nativo. Mitigación: plan B Hotwire Native; el contrato de API desacopla ambos lados.
- **Redis como pieza extra a mantener:** aceptado a cambio de la madurez de Sidekiq. Alternativa si se quiere minimizar dependencias: Solid Queue (jobs sobre Postgres, nativo de Rails 8).
- **Grover requiere Chromium en el contenedor:** si el hosting lo complica, Prawn es el reemplazo sin navegador.
- **Reglas de Apple sobre pago web:** en movimiento (DMA/litigios). Riesgo bajo para lanzamiento en España/UE; RevenueCat es el plan B previsto.
