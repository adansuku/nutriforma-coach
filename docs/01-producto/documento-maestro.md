# Documento Maestro de Producto — Nutriforma

**Versión 1.0 — Visión y alcance del MVP**
Documento interno · confidencial

> El sistema operativo del deportista amateur: una app que crea y adapta automáticamente dietas y entrenamientos de trail, asfalto, Hyrox, CrossFit y fuerza, ajustándose al tiempo, el material y el nivel de cada persona.

---

## 1. Resumen ejecutivo

Nutriforma no es "otra app de fitness". Es un entrenador y nutricionista digital que trabaja para cada usuario de forma continua y automática.

El usuario introduce una vez sus datos (edad, peso, altura, objetivo, deporte, nivel, lesiones, material, días y tiempo por sesión, gustos y alergias) y la app le genera un plan completo de dieta y entrenamiento adaptado a su realidad. Cada semana, un check-in breve recoge cómo le ha ido y el sistema ajusta calorías, macros, volumen e intensidad. Cuanto más lo usa, más personalizado se vuelve.

El valor central es la personalización real y la adaptación al tiempo disponible. La mayoría de apps ofrecen planes genéricos; Nutriforma parte de que una persona con 3 días y 30 minutos necesita algo muy distinto a quien tiene 5 días y una hora, y ambos merecen un plan que funcione.

En una frase: aspira a ser el "TrainingPeaks + MyFitnessPal + entrenador personal", centrado en la personalización y en una metodología propia validada, accesible para el deportista amateur.

## 2. Visión y filosofía

**Visión:** convertirnos en la plataforma de referencia para el deportista amateur que quiere entrenar y comer bien sin diseñar sus propios planes ni pagar un entrenador y un nutricionista por separado.

**Filosofía Nutriforma:**

- **Personalización primero** — cada plan se construye desde la realidad de la persona, no desde una plantilla.
- **Adaptación al tiempo** — un plan que no cabe en la vida del usuario no sirve. El tiempo disponible manda.
- **Progresión continua** — el sistema escucha el feedback semanal y ajusta. Nada es fijo.
- **Ciencia y sentido común** — la IA propone, pero las reglas y la metodología las valida un experto.
- **Simplicidad para el usuario** — planes claros, ejecutables y sostenibles.

## 3. El problema y la oportunidad

**Problema:**

- Las apps de nutrición cuentan calorías pero no entrenan. Las de entrenamiento no cuidan la dieta.
- Los planes genéricos ignoran el tiempo, el material y las lesiones reales del usuario.
- Un entrenador + nutricionista personalizado es caro y poco accesible para el amateur.
- El usuario no sabe cómo ajustar su plan cuando algo no funciona.

**Oportunidad:** el deportista amateur de trail, asfalto, Hyrox, CrossFit o simplemente fuerza y salud busca guía fiable a un precio razonable. Una app que integre nutrición + entrenamiento + fuerza aplicada + ajuste automático ocupa un hueco que hoy nadie cubre bien.

## 4. Público objetivo

**Perfil principal (MVP 1):**

- Personas de 25-50 años que entrenan por salud, estética o afición deportiva.
- Corredores de asfalto y trail que quieren mejorar y comer acorde a su entrenamiento.
- Gente que quiere perder grasa o ganar fuerza con un plan serio pero sin complicarse.
- Usuarios con poco tiempo que necesitan planes eficientes y realistas.

**Perfiles posteriores:** aficionados a Hyrox y CrossFit; clubes (trail, running, Hyrox, CrossFit, pádel) como clientes B2B.

## 5. Diferenciación

| Referente | Qué hace bien | Qué le falta | Cómo lo superamos |
|---|---|---|---|
| MyFitnessPal | Recuento de calorías y base de alimentos | No entrena ni genera planes | Generamos dieta y entreno, y ajustamos solos |
| TrainingPeaks | Planificación para deportistas | Complejo; sin nutrición; para avanzados | Simple para el amateur y con nutrición incluida |
| Apps de rutinas genéricas | Rutinas rápidas y baratas | Planes de plantilla; no se adaptan | Adaptación real a tiempo, material, nivel y feedback |
| Entrenador + nutricionista | Personalización humana total | Caro y poco accesible | Personalización cercana a coste de app |

## 6. Qué hace la app (flujo del usuario)

1. **Se registra** y responde el formulario inicial completo.
2. **Recibe un plan** de dieta y entrenamiento personalizado, con calendario semanal.
3. **Ejecuta el plan** día a día; puede sustituir alimentos o ejercicios.
4. **Hace un check-in** semanal: peso, energía, hambre, sueño, digestión, adherencia y sensaciones.
5. **El sistema ajusta** el plan de la semana siguiente según ese feedback.
6. **Ve su evolución** en gráficas: peso, medidas, fotos, rendimiento y adherencia.

## 7. Módulos

- **Nutrición:** pérdida de grasa, microbiota, antiinflamatorio, rendimiento (trail, asfalto, Hyrox, CrossFit, fuerza), y adaptaciones vegetariano / sin gluten / sin lactosa.
- **Entrenamiento:** trail running, asfalto, Hyrox, CrossFit, fuerza salud, fuerza rendimiento, pérdida de grasa, readaptación básica.
- **Fuerza aplicada:** al servicio del objetivo — fuerza para trail, asfalto, Hyrox, CrossFit, prevención de lesiones y pérdida de grasa.

## 8. Principio clave: adaptación al tiempo, material y nivel

| Situación del usuario | Cómo responde la app |
|---|---|
| 3 días y 30 min por sesión | Plan corto y muy eficiente: prioriza lo esencial |
| 5 días y 1 hora por sesión | Plan más completo: volumen, técnica, fuerza y acondicionamiento |
| Poco material (casa) | Peso corporal, bandas y mancuernas; ejercicios equivalentes |
| Gimnasio completo | Cargas, máquinas, RPE y progresiones estructuradas |
| Lesión o molestia | Sustituye ejercicios y prioriza readaptación y movilidad |

El sistema nunca entrega un plan que el usuario no pueda ejecutar con su tiempo y su material. Esa es la promesa.

## 9. Motor de personalización y feedback semanal

**El check-in pregunta:** peso y medidas; energía, hambre, sueño y digestión; adherencia y entrenos completados; molestias, RPE y rendimiento percibido.

**El sistema ajusta:** calorías, hidratos y proteína; volumen e intensidad; descanso, fuerza y movilidad.

**Evolución por fases:** en el MVP 1 el ajuste se apoya en un motor de reglas validadas por el experto (p. ej. si el peso se estanca y la adherencia es alta, se ajustan calorías). En fases posteriores, un motor de aprendizaje usa el histórico de cada usuario para afinar la personalización, siempre dentro de las reglas validadas.

## 10. Alcance del MVP 1

| Incluido (SÍ) | Fuera del MVP 1 (más adelante) |
|---|---|
| Registro y formulario inicial completo | Hyrox y CrossFit (MVP 2) |
| Generador de dieta personalizada | IA adaptativa avanzada y chat IA (MVP 3) |
| Entrenamiento trail/asfalto + fuerza básica | Integración con relojes/wearables |
| Calendario semanal y biblioteca de ejercicios | Panel de entrenador (MVP 4) |
| Check-in semanal con ajuste por reglas | Módulos de microbiota/suplementación avanzados |
| Seguimiento (peso, medidas, fotos, progreso) | Versión para clubes (B2B) |
| Exportar plan a PDF | Sustitución avanzada por IA en tiempo real |

**Objetivo del MVP 1:** validar que la gente paga por dietas + entrenos personalizados + feedback semanal que funcionan.

## 11. Formulario inicial (datos de entrada)

| Categoría | Campos |
|---|---|
| Datos físicos | Edad · sexo · peso · altura · % de grasa (si lo conoce) |
| Objetivo | Perder grasa · ganar fuerza · rendimiento · salud · readaptación |
| Deporte y nivel | Cualquier deporte configurado; planes específicos para trail · asfalto · fuerza y plan general de fuerza para el resto (+ nivel: principiante / intermedio / avanzado) |
| Disponibilidad | Días por semana · tiempo por sesión · horarios |
| Material | Casa (peso corporal/bandas/mancuernas) · gimnasio completo |
| Salud | Lesiones · molestias · limitaciones |
| Nutrición | Gustos y aversiones · alergias · vegetariano / sin gluten / sin lactosa |
| Seguimiento | Peso de partida · medidas · fotos iniciales (opcional) |

## 12. Roadmap por fases

| Fase | Qué incluye | Objetivo |
|---|---|---|
| MVP 1 | Nutrición + trail/asfalto + fuerza básica + check-in por reglas + seguimiento + PDF | Salir al mercado y validar |
| MVP 2 | Añadir Hyrox y CrossFit + fuerza aplicada específica | Ampliar público y casos de uso |
| MVP 3 | IA con feedback automático y ajustes semanales + chat IA + IA generativa de catálogo (recetas/ejercicios e imágenes, con revisión humana) | Personalización adaptativa real y escalado de contenido |
| MVP 4 | Panel de entrenador/administrador; base para clubes (B2B) | Escalar a servicios premium y B2B |

> **Nota de arquitectura:** aunque el MVP 1 use reglas y no IA avanzada, la estructura de datos debe diseñarse desde el inicio pensando en las fases siguientes, para no rehacer la base al escalar.

> **Objetivos con meta y fecha (planificador):** decisión tomada de ampliar el producto de "coach semanal" (objetivo genérico) a "planificador hacia una meta con fecha" (ej. una carrera concreta), con planificación por fases (base/build/peak/taper) y nutrición sincronizada. Se construye **después de la app móvil**, para todos los deportes desde el diseño, con IA dentro de las reglas validadas. Detalle y decisiones en `10-decision-objetivos/coach-semanal-vs-planificador-meta.md`.

> **Nota de visión (MVP 3, no MVP 1) — IA multi-modelo con juez:** idea a explorar cuando llegue MVP 3: en vez de un único LLM generando/ajustando el plan, usar varios modelos en paralelo (distintos proveedores o distintos prompts/temperaturas) y un modelo "juez" que arbitre o combine sus propuestas antes de aplicar el cambio. Requiere decidir, como parte de esa spec futura: presupuesto de tokens por usuario/mes (coste variable por suscripción, no solo fijo), cacheo de respuestas repetidas, límite de llamadas por check-in/sustitución, y un **fallback determinista al motor de reglas actual** si la IA falla o excede presupuesto — el motor de reglas de MVP 1 no desaparece, se convierte en la red de seguridad. El enfoque ya documentado hoy (`04-stack/`, `07-decisiones/`) es más acotado: IA como herramienta interna del admin con revisión humana para generar/enriquecer catálogo, no generación libre en vivo para el usuario final — el multi-LLM+juez sería una ampliación de ese alcance, a evaluar por coste antes de comprometerse.

## 13. Modelo de negocio y precios

Modelo freemium: capa gratuita para captar usuarios + suscripción de pago que desbloquea el valor completo.

| Plan | Precio | Incluye |
|---|---|---|
| Gratis | 0 € | Perfil básico · 1 plan de entreno · 1 plan nutricional básico · seguimiento limitado · sin IA adaptativa |
| PRO ⭐ | 19,99 €/mes | Dietas y entrenos ilimitados · todos los deportes · ajuste semanal · sustitución de alimentos/ejercicios · calendario · progreso |
| ELITE | 29,99 €/mes | Todo lo de PRO + revisión mensual con entrenador/experto y ajustes supervisados |
| Clubes (B2B) | A medida | Versión para clubes de trail, running, Hyrox, CrossFit o pádel |

**Precio recomendado:** 19,99 €/mes como punto de equilibrio. Por debajo de 15 € parece "una app más"; por encima de 30 € se compara con un entrenador.

**Lanzamiento:** precio de 14,99 €/mes para los primeros usuarios (early adopters), subiendo después al precio objetivo.

## 14. Marca y nombre

Nombre de trabajo: Nutriforma (Coach / IA / Performance / Training & Nutrition). Si el objetivo a largo plazo es escalar a cientos de miles de usuarios y más allá del trail, conviene reservar un nombre internacional, corto y no atado a un deporte concreto. Para el arranque amateur, "Nutriforma" funciona.

## 15. Próximos pasos

1. Validar y ajustar este documento entre los socios.
2. Definir con detalle el motor de reglas del MVP 1 (fórmulas de calorías/macros y criterios de ajuste) — con el socio experto.
3. Preparar el esquema de base de datos pensando ya en las fases 2-4. *(Hecho — ver `02-datos/esquema-bd.md`.)*
4. Diseñar los wireframes de las pantallas clave.
5. Redactar la especificación técnica y el contrato de API. *(Contrato — ver `03-api/contrato-api.md`.)*
