# Plan de arranque — MVP 1

**Versión 1.0 — hoja de ruta de implementación**
Documento interno · técnico

Ordena el trabajo del MVP 1 en fases. Objetivo: avanzar en todo lo que **no depende de los valores del motor de reglas** (aún pendientes de validación del socio experto) mientras esa validación llega, y llegar preparados para enchufar el motor en cuanto se cierre.

## Estructura del monorepo

```
nutriforma-coach/
├── docs/          documentación (fuente de verdad)
├── backend/       Rails 8 API + admin propio (`Backoffice::`, ERB + Tailwind)
└── mobile/        Expo / React Native
```

Cada carpeta es independiente: su propio stack, `Dockerfile`, dependencias y pipeline de CI. Comparten repositorio (PRs atómicos back+front) y el contrato de API (`docs/03-api/`) como frontera.

## Regla de dependencia con el motor de reglas

- **NO depende del motor** (se puede construir ya): auth, perfil, lesiones, catálogos, admin, medidas, la infraestructura entera, y los *endpoints* de planes/check-in como andamiaje.
- **SÍ depende del motor** (esperar validación del experto): la lógica de `POST /planes-*/generar` y el cálculo de ajuste dentro de `POST /checkins` (reglas R1–R11, fórmulas de kcal/macros).

El motor se implementa como **POROs puros** aislados, así que su lógica se puede sustituir/afinar sin tocar el resto. Mientras no esté validado, se puede trabajar con un *stub* documentado (valores provisionales marcados como tales).

## Fases

### Fase 0 — Andamiaje del backend (no depende del motor)
1. Inicializar Rails 8 API en `backend/` + PostgreSQL.
2. Docker + `docker-compose` (app + Postgres + Redis). Arranque con `docker compose up`.
3. RSpec + FactoryBot + SimpleCov + RuboCop + Brakeman configurados.
4. CI en GitHub Actions (lint + seguridad + tests) para `backend/`.
5. Health check (`/up`) y esqueleto de monitorización (Sentry).
6. Estructura de carpetas SOLID (services/, queries/, serializers/, dominio del motor aislado).

### Fase 1 — Cuentas, autenticación, roles y perfil (no depende del motor)

**Autenticación — dos mundos separados:**
- **API (app móvil):** `devise` + `devise-jwt` → autenticación por **JWT** (sin sesiones ni cookies). Cumple `Authorization: Bearer <token>` del contrato.
- **Admin web (`Backoffice::`):** `devise` clásico por **sesión** para las cuentas `ADMIN`.

**Roles y permisos:**
- **Pundit** para autorización por políticas (policies), tanto en la API como en el admin.
- Rol en `ADMIN` (`superadmin` / `operador`; futuro `entrenador` en MVP 4) y `suscripcion` en `USUARIO` (`free`/`pro`/`elite`) como base de permisos.
- Gemas: `devise`, `devise-jwt`, `pundit`. (Alternativa evaluada y descartada por ahora: `rolify`/`cancancan` — Pundit es más explícito y encaja con la arquitectura SOLID.)

**Pasos:**
1. Instalar y configurar `devise` + `devise-jwt` (JWT para API) y `pundit`.
2. Modelos y migraciones: `USUARIO`, `PERFIL`, `LESION`, `ADMIN` (con `rol`).
3. Auth API: `POST /auth/registro`, `POST /auth/login`, `GET /usuarios/me`.
4. Perfil: `POST /perfil`, `GET /perfil/me`, `PUT /perfil/me`, endpoints de lesiones.
5. Políticas Pundit base y tests de request de todo lo anterior.

### Fase 2 — Catálogos y admin (no depende del motor)
1. Modelos: `ALIMENTO`, `RECETA`, `RECETA_ALIMENTO`, `EJERCICIO` (con `estado`/`origen_ia`).
2. Endpoints de lectura: `GET /ejercicios`, `GET /recetas` (+ detalle), con filtros.
3. Admin propio (`Backoffice::`): CRUD de catálogos, gestión de `USUARIO.suscripcion`, soporte.
4. Seed inicial del catálogo (importar alimentos de USDA; recetas/ejercicios curados).

### Fase 3 — Seguimiento (no depende del motor)
1. Modelos: `PLAN_ENTRENO`, `SESION`, `SESION_EJERCICIO`, `PLAN_NUTRICION`, `COMIDA`, `CHECKIN`, `AJUSTE`, `MEDIDA`, `SUSTITUCION`.
2. Endpoints de lectura de planes, `GET /checkins/preparar`, medidas y `/progreso`.
3. Sustituciones (`POST .../sustituir`) con registro de evento.
4. Jobs (Sidekiq): esqueleto de regeneración de planes y generación de PDF.

### Fase 4 — Motor de reglas (DEPENDE del experto)
1. Implementar las fórmulas de kcal/macros y las reglas R1–R11 como POROs, con **cobertura de test exhaustiva**.
2. Conectar `POST /planes-*/generar` y el ajuste de `POST /checkins`.
3. Generación de PDF de los planes.

### Fase 5 — App móvil (Expo)
1. Inicializar Expo en `mobile/` + navegación + cliente de API.
2. Pantallas del MVP 1: onboarding, plan diario, check-in, progreso (ver `08-diseno/`).
3. Integración con auth y endpoints. Pagos (Stripe web) según estrategia del stack.

### Fase 6 — Despliegue y cierre
1. Kamal: staging + producción en VPS.
2. Monitorización completa (Sentry + APM + logs).
3. Pulido de diseño (correcciones sobre el mockup) y QA end-to-end.

## Orden recomendado

Fases 0–3 y 5 (pantallas con datos mock) **en paralelo a la validación del experto**. La Fase 4 se aborda en cuanto el socio cierre la checklist de `05-reglas/motor-reglas.md §5`. Así el camino crítico (el motor) no bloquea el resto del MVP.

## Notas

- **Nada destructivo en BD sin autorización** (ver `CLAUDE.md`): migraciones aditivas y reversibles por defecto.
- El contrato de API (`03-api/`) es la frontera entre `backend/` y `mobile/`: cambios ahí se acuerdan y se documentan.
