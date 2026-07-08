# Contrato de API — MVP 1

Endpoints que conectan la app (frontend) con el servidor (backend). **Stack cerrado:** API REST en **Rails 8 (modo API)** — ver `04-stack/stack-tecnologico.md`. Incorpora las decisiones de `07-decisiones/decisiones-modelado.md` y las señales de microbiota de `06-microbiota/`.

> **Admin:** existe además un **panel de administración web interno** (catálogos, suscripciones, soporte) que no forma parte de esta API pública de la app; se implementa con una solución de admin de Rails sobre los modelos. Ver §Administración en `02-datos/esquema-bd.md`.

## Convenciones

- **Formato:** JSON en peticiones y respuestas.
- **Autenticación:** token JWT en la cabecera `Authorization: Bearer <token>` en todos los endpoints salvo registro y login.
- **Base URL (ejemplo):** `https://api.nutriforma.app/v1`
- **IDs:** `uuid`.
- **Errores:** código HTTP estándar + cuerpo `{ "error": "mensaje" }`.
  - `400` datos inválidos · `401` sin autenticar · `403` sin permiso · `404` no encontrado · `409` conflicto · `500` error de servidor.

---

## 1. Autenticación y usuario

### POST /auth/registro
Crea una cuenta. Público.
```
Body:    { "email": "...", "password": "...", "nombre": "..." }
200:     { "token": "...", "usuario": { "id", "email", "nombre", "suscripcion" } }
```

### POST /auth/login
Inicia sesión. Público.
```
Body:    { "email": "...", "password": "..." }
200:     { "token": "...", "usuario": { ... } }
```

### GET /usuarios/me
Devuelve el usuario autenticado.
```
200:     { "id", "email", "nombre", "suscripcion", "creado" }
```

---

## 2. Perfil y formulario inicial

### POST /perfil
Crea el perfil tras el formulario inicial. Uno por usuario.
```
Body:    { "edad", "sexo", "peso", "altura", "grasa_pct", "objetivo",
           "deporte", "nivel", "dias_semana", "min_sesion", "material",
           "prefs_dieta", "alergias" }
201:     { "id", ...perfil }
```

### GET /perfil/me
Devuelve el perfil del usuario.
```
200:     { "id", "usuario_id", ...campos }
```

### PUT /perfil/me
Actualiza el perfil (p. ej. cambia días disponibles o material).
```
Body:    { ...campos a modificar }
200:     { ...perfil actualizado }
```

### Lesiones

```
POST   /perfil/lesiones      Body: { "zona", "nota" }        201: { lesion }
GET    /perfil/lesiones                                      200: [ lesiones ]
DELETE /perfil/lesiones/{id}                                 204
```

---

## 3. Catálogos (biblioteca)

### GET /ejercicios
Lista de ejercicios con filtros opcionales (query params).
```
Query:   ?deporte=trail&material=casa&nivel=principiante&grupo=pierna
200:     [ { "id", "nombre", "tipo", "grupo", "material", "deporte", "nivel", "video_url" } ]
```

### GET /ejercicios/{id}
```
200:     { ...ejercicio }
```

### GET /recetas
Lista de recetas con filtros opcionales.
```
Query:   ?etiquetas=vegetariano,sin_gluten&kcal_max=600
200:     [ { "id", "nombre", "kcal", "proteina", "hidratos", "grasa", "etiquetas" } ]
```

### GET /recetas/{id}
```
200:     { ...receta, "raciones_base",
             "alimentos": [ { "alimento": {...}, "cantidad_g", "nota" } ] }
```

> En el MVP 1 los catálogos se gestionan desde el **panel de administración web interno** (Rails), no hay CRUD público en esta API. Los alimentos y las recetas se crean/editan allí. El CRUD público (para el panel de entrenador) llega en MVP 4.

---

## 4. Plan de entrenamiento

### POST /planes-entreno/generar
Genera el plan de la semana a partir del perfil (llama al motor de reglas).
```
Body:    { "semana": 1 }   (opcional; por defecto la siguiente)
201:     { "id", "inicio", "semana", "estado",
             "sesiones": [ { "id", "dia", "tipo", "duracion_min",
               "ejercicios": [ { "sesion_ejercicio_id", "ejercicio": {...},
                                 "series", "reps", "rpe", "descanso_seg", "orden" } ] } ] }
```

### GET /planes-entreno
Lista los planes del usuario (historial).
```
200:     [ { "id", "inicio", "semana", "estado" } ]
```

### GET /planes-entreno/{id}
Devuelve un plan completo con sus sesiones y ejercicios.
```
200:     { ...plan con sesiones y ejercicios }
```

### POST /sesion-ejercicios/{id}/sustituir
Sustituye un ejercicio por otro equivalente (respeta material/nivel/lesiones). Sobrescribe la fila y registra un evento `SUSTITUCION`.
```
Body:    { "ejercicio_id": "..." (opcional; si falta, el sistema propone uno),
           "motivo": "..." (opcional: no_gusta / no_material / molestia_lesion / falta_tiempo / otro) }
200:     { ...sesion_ejercicio actualizado, "sustitucion_id": "..." }
```

---

## 5. Plan de nutrición

### POST /planes-nutricion/generar
Genera el plan nutricional de la semana (motor de reglas: kcal y macros objetivo + selección de recetas).
```
Body:    { "semana": 1 }   (opcional)
201:     { "id", "inicio", "semana", "kcal_obj", "proteina", "hidratos", "grasa",
             "comidas": [ { "id", "dia", "tipo", "receta": {...} } ] }
```

### GET /planes-nutricion
```
200:     [ { "id", "inicio", "semana", "kcal_obj" } ]
```

### GET /planes-nutricion/{id}
```
200:     { ...plan con comidas }
```

### POST /comidas/{id}/sustituir
Sustituye la receta de una comida por otra compatible (respeta alergias y preferencias). Sobrescribe la fila y registra un evento `SUSTITUCION`.
```
Body:    { "receta_id": "..." (opcional; si falta, el sistema propone una),
           "motivo": "..." (opcional: no_gusta / sin_ingredientes / otro) }
200:     { ...comida actualizada, "sustitucion_id": "..." }
```

---

## 6. Check-in y ajuste semanal

### GET /checkins/preparar
Devuelve el check-in **pre-rellenado** para bajar la fricción: `peso` de la última medida y `entrenos_hechos` calculado desde las sesiones marcadas. El frontend lo usa para pintar el formulario.
```
200:     { "semana", "peso": <última medida>, "entrenos_hechos": <calculado>,
             "entrenos_programados": <n> }
```

### POST /checkins
Envía el check-in semanal. El servidor lo guarda, ejecuta el motor de reglas y devuelve el ajuste resultante. Puede desencadenar la regeneración de los planes de la siguiente semana (job async).
```
Body (obligatorios): { "semana", "peso", "energia", "hambre", "sueno",
                       "adherencia", "entrenos_hechos" }
Body (opcionales):   { "digest_hinchazon" (0-3), "digest_transito" (1-7 Bristol),
                       "rpe", "rendimiento", "molestias", "extras": {...} }
201:     { "checkin": { ...datos },
             "ajuste": { "delta_kcal", "delta_volumen", "notas", "regla" } }
```

### GET /checkins
Historial de check-ins.
```
200:     [ { ...checkin } ]
```

### GET /ajustes
Historial de ajustes aplicados.
```
200:     [ { "id", "checkin_id", "fecha", "delta_kcal", "delta_volumen", "notas", "regla" } ]
```

### GET /sustituciones
Historial de sustituciones del usuario (depuración en MVP 1; señal de preferencia para la IA del MVP 3).
```
Query:   ?tipo=ejercicio|comida&desde=2026-01-01
200:     [ { "id", "tipo", "entidad_id", "original_id", "nuevo_id", "motivo", "origen", "fecha" } ]
```

---

## 7. Medidas y progreso

### POST /medidas
Registra una medida (peso, % grasa, medidas corporales, foto).
```
Body:    { "fecha", "peso", "grasa_pct", "medidas", "foto_url" }
201:     { ...medida }
```

### GET /medidas
```
200:     [ { ...medida } ]
```

### GET /progreso
Series temporales para las gráficas de evolución (agrega peso, adherencia, rendimiento…).
```
Query:   ?desde=2026-01-01&hasta=2026-03-01
200:     { "peso": [ { "fecha", "valor" } ],
             "adherencia": [ ... ],
             "rendimiento": [ ... ],
             "energia": [ ... ],
             "digest_hinchazon": [ ... ],
             "fibra_dia": [ ... ], "plantas_semana": [ ... ] }
```
> Las series de microbiota (`fibra_dia`, `plantas_semana`, fermentados) solo aparecen cuando hay dato. Ver `06-microbiota/`.

---

## 8. Exportar a PDF

### GET /planes-entreno/{id}/pdf
Devuelve el plan de entrenamiento en PDF (o una URL de descarga).

### GET /planes-nutricion/{id}/pdf
Devuelve el plan nutricional en PDF.

---

## Notas

- **El motor de reglas vive en el backend**, detrás de los endpoints `/generar` y `POST /checkins`. El frontend no calcula nada: pide "genera" o "envío mi check-in" y recibe el resultado. La lógica concreta (fórmulas de calorías/macros, criterios de ajuste) se define en `05-reglas/motor-reglas.md` con el socio experto.
- **Subida de fotos:** en el MVP 1 puede resolverse con una URL ya subida a almacenamiento; el flujo de subida de archivos se detalla al cerrar el stack.
- **Paginación:** los endpoints de listado (`GET /checkins`, `GET /medidas`, etc.) admitirán `?pagina=` y `?limite=` cuando el historial crezca.
