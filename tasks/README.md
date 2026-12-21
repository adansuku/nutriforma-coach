# Backlog — tickets para nova-spec

Cada fichero de esta carpeta es un **ticket** listo para arrancar con
`/nova-start <TICKET-ID>`. `novaspec/config.yml` tiene `ticket_system: none`,
así que los IDs los definimos aquí (no hay Jira detrás).

## Cómo usarlo

```bash
/nova-start NUTRI-002        # crea la rama y arranca el flujo
/nova-spec                   # redacta la spec (usa este fichero como entrada)
/nova-plan                   # genera tasks.md
/nova-build                  # implementa
/nova-review → /nova-wrap    # revisa, commitea y PR
```

El fichero de `tasks/` es la **entrada** (el "ticket de Jira" que no tenemos);
la spec de verdad la genera `/nova-spec` en `context/changes/active/<ID>/`.
Al cerrar un ticket (PR creado tras `/nova-wrap`): marcarlo como hecho en la
tabla de abajo **y** mover su fichero a `tasks/done/`. No borrar el fichero.

## Roadmap por fases (épicas)

El backlog de abajo es casi todo **MVP 1**. Las fases siguientes viven como
**épicas** en [`epics/`](epics/), no como tickets sueltos — para no llenar
`tasks/` de trabajo que depende de decisiones aún abiertas (socio experto,
proveedor de imágenes, histórico real de usuarios):

- [MVP1 — huecos pendientes](epics/mvp1-huecos.md) — accionable ya (dietas, alergias, fotos)
- [MVP2 — Hyrox + CrossFit](epics/mvp2-hyrox-crossfit.md) — amplía enums + metodología (experto)
- [MVP3 — IA](epics/mvp3-ia.md) — chat, catálogo generativo, imágenes, ajuste adaptativo
- [MVP4 — Plataforma del entrenador](epics/mvp4-plataforma-entrenador.md) — **objetivo principal desde 2026-12-16** (NUTRI-043…066)

Cuando una fase se activa, sus candidatos se convierten en ficheros `NUTRI-NNN`
aquí y se arrancan con `/nova-start`.

## Convención de IDs

`NUTRI-NNN`, correlativos. Rama: `<type>/NUTRI-NNN-<slug>` con los tipos de
`novaspec/config.yml` (feature, fix, bugfix, hotfix, docs, refactor, chore, arch).

## Estado

Leyenda: 📋 pendiente · ✅ hecho · ⏸ aparcado (necesita algo que solo tiene una persona: credenciales, cuentas). La factoría (`bin/factory`, ver `README.dev.md`) se salta los aparcados.

| ID | Título | Área | Prioridad | Estado |
|---|---|---|---|---|
| NUTRI-001 | Onboarding / formulario inicial | mobile | — | ✅ hecho (PR #1) |
| NUTRI-002 | Regla R11: lesión/molestia nueva | backend | 🔴 alta | ✅ hecho (PR #6) · [done/](done/NUTRI-002-regla-r11-lesion.md) |
| NUTRI-003 | Infra de tests + CI en mobile | mobile | 🔴 alta | ✅ hecho (PR #3) · [done/](done/NUTRI-003-tests-ci-mobile.md) |
| NUTRI-004 | API base URL configurable (dispositivo real) | mobile | 🔴 alta | ✅ hecho (PR #2) · [done/](done/NUTRI-004-api-base-url.md) |
| NUTRI-005 | Políticas Pundit reales | backend | 🟠 media | ✅ hecho (PR #7) · [done/](done/NUTRI-005-politicas-pundit.md) |
| NUTRI-006 | Lesiones en la app móvil | mobile | 🟠 media | ✅ hecho (PR #9) · [done/](done/NUTRI-006-lesiones-mobile.md) |
| NUTRI-007 | Seed del catálogo (alimentos, recetas, ejercicios) | backend | 🔴 alta | ✅ hecho (PR #4) · [done/](done/NUTRI-007-seed-catalogo.md) |
| NUTRI-008 | Check-in semanal en la app móvil | mobile | 🟠 media | ✅ hecho (PR #5) · [done/](done/NUTRI-008-checkin-mobile.md) |
| NUTRI-009 | Progreso y medidas en la app móvil | mobile | 🟠 media | ✅ hecho (PR #8) · [done/](done/NUTRI-009-progreso-medidas-mobile.md) |
| NUTRI-012 | Objetivo con fecha: modelo de datos | arch | 🟠 media | ✅ hecho (PR #11) · [done/](done/NUTRI-012-objetivo-fecha-datos.md) |
| NUTRI-019 | Sustituir comida/ejercicio desde la app | mobile | 🟠 media | ✅ hecho (PR #10) · [done/](done/NUTRI-019-sustituciones-mobile.md) |
| NUTRI-013 | Objetivo con fecha: fases y viabilidad | backend | 🟠 media | ✅ hecho (PR #12) · [done/](done/NUTRI-013-objetivo-fecha-fases.md) |
| **1 · Nuevo UX — rediseño claro** | | | | |
| NUTRI-010 | Sistema de diseño claro en la app (tokens + componentes) | mobile | 🔴 alta | ✅ hecho (PR #13) · [done/](done/NUTRI-010-sistema-diseno-claro-mobile.md) |
| NUTRI-011 | Imágenes del catálogo (recetas y ejercicios) | backend | 🔴 alta | ✅ hecho (PR #15) · [done/](done/NUTRI-011-imagenes-catalogo.md) |
| NUTRI-014 | Pantalla "Hoy" (sustituye a Plan) | mobile | 🔴 alta | ✅ hecho (PR #16) · [done/](done/NUTRI-014-rediseno-pantalla-hoy.md) |
| NUTRI-015 | Detalle de entreno y comida del día (rediseño + cambio) | mobile | 🟠 media | ✅ hecho (PR #17) · [done/](done/NUTRI-015-rediseno-entreno-comida.md) |
| NUTRI-016 | Check-in paso a paso y resultado del ajuste | mobile | 🟠 media | ✅ hecho (PR #18) · [done/](done/NUTRI-016-rediseno-checkin.md) |
| NUTRI-017 | Rediseño de Progreso y Perfil | mobile | 🟠 media | 📋 pendiente |
| NUTRI-018 | Rediseño de bienvenida, login y onboarding | mobile | 🟠 media | ✅ hecho (PR #20) · [done/](done/NUTRI-018-rediseno-onboarding.md) |
| NUTRI-020 | Rediseño visual del backoffice (+ buscador) | backend | 🟠 media | ✅ hecho (PR #22) · [done/](done/NUTRI-020-rediseno-backoffice.md) |
| **2 · Funcionalidades para una demo completa** | | | | |
| NUTRI-021 | Cerrar el bucle semanal: aplicar el ajuste y generar la semana siguiente | backend+mobile | 🔴 crítica | ✅ hecho (PR #23) · [done/](done/NUTRI-021-bucle-semanal-ajuste.md) |
| NUTRI-022 | Respetar dieta y alergias en el generador | backend | 🔴 alta | ✅ hecho (PR #27) · [done/](done/NUTRI-022-dieta-alergias-generador.md) |
| NUTRI-023 | Plan por fecha: "hoy" real, selector de días, horario de comidas | backend+mobile | 🔴 alta | ✅ hecho (PR #38) · [done/](done/NUTRI-023-plan-por-fecha-hoy.md) |
| NUTRI-024 | Marcar como hecho (entreno, ejercicios, comidas) + kcal consumidas | backend+mobile | 🟠 media | ✅ hecho (PR #31) · [done/](done/NUTRI-024-marcar-como-hecho.md) |
| NUTRI-025 | Racha y cumplimiento en Progreso | backend+mobile | 🟡 baja-media | ✅ hecho (PR #72) · [done/](done/NUTRI-025-racha-cumplimiento.md) |
| NUTRI-026 | Detalle de receta y de ejercicio en la app | mobile | 🟠 media | ✅ hecho (PR #73) · [done/](done/NUTRI-026-detalle-receta-ejercicio.md) |
| NUTRI-027 | Ampliar el catálogo para que los planes tengan variedad | backend | 🟠 media-alta | ✅ hecho (PR #74) · [done/](done/NUTRI-027-ampliar-catalogo.md) |
| NUTRI-028 | Objetivo con fecha en la app | mobile | 🟠 media | ✅ hecho (PR #75) · [done/](done/NUTRI-028-objetivo-fecha-app.md) |
| NUTRI-029 | Avisos dentro de la app | backend+mobile | 🟡 baja-media | ✅ hecho (PR #65) · [done/](done/NUTRI-029-avisos-en-app.md) |
| NUTRI-030 | Usuario y datos de demo listos para enseñar | backend | 🔴 alta | ✅ hecho (PR #77) · [done/](done/NUTRI-030-datos-demo.md) |
| NUTRI-067 | Selector cerrado de dieta y alergias en la app | mobile | 🔴 alta | ✅ hecho (PR #39) · [done/](done/NUTRI-067-selector-dieta-alergias-mobile.md) |
| **3 · Más adelante (aparcados)** | | | | |
| NUTRI-031 | Despliegue con Kamal (staging) | chore | 🟡 baja | ⏸ aparcado (VPS y credenciales de Kamal) |
| NUTRI-032 | Demo accesible para clientes (web/instalable + staging) | mobile+infra | 🟠 media | ⏸ aparcado (depende de NUTRI-031) |
| NUTRI-033 | Recuperación de contraseña | backend+mobile | 🔴 alta para lanzar | ✅ hecho (PR #88) · [done/](done/NUTRI-033-recuperar-contrasena.md) |
| NUTRI-034 | GDPR: borrar cuenta, exportar, consentimiento | backend+mobile | 🔴 alta para lanzar | ✅ hecho (PR #81) · [done/](done/NUTRI-034-gdpr-cuenta-datos.md) |
| NUTRI-035 | Disclaimers médicos y legales en la app | mobile | 🔴 alta para lanzar | ✅ hecho (PR #80) · [done/](done/NUTRI-035-disclaimers-legal-app.md) |
| NUTRI-036 | Suscripciones con Stripe | backend | 🟡 baja | ⏸ aparcado (cuenta y claves de Stripe) |
| NUTRI-037 | Build y publicación en stores (EAS) | mobile/infra | 🟡 baja-media | ⏸ aparcado (cuentas de Apple/Google) |
| NUTRI-038 | Push: recordatorio de check-in | mobile+backend | 🟡 baja-media | ⏸ aparcado (credenciales de EAS/push) |
| ~~NUTRI-039~~ | Exportar e imprimir el plan en PDF (panel y app) + jobs Sidekiq | backend (+ backoffice) + mobile | 🟠 media | ✅ hecho (PR #92) · [done/](done/NUTRI-039-pdf-jobs.md) |
| ~~NUTRI-040~~ | Manual interno en el admin | backend | 🟡 baja | ✅ hecho (PR #95) · [done/](done/NUTRI-040-manual-interno-admin.md) |
| ~~NUTRI-041~~ | Perfil: aversiones alimentarias en texto libre | backend+mobile | 🟡 baja | ✅ hecho (PR #90) · [done/](done/NUTRI-041-perfil-aversiones-texto-libre.md) |
| NUTRI-042 | Perfil: objetivo secundario / prueba física específica | backend+mobile | 🟡 baja | ✅ hecho (PR #91) · [done/](done/NUTRI-042-perfil-objetivo-secundario.md) |
| NUTRI-068 | Volver a poner en verde el CI del backend (Ruby, Rails, crass) | backend+infra | 🔴 crítica | ✅ hecho (PR #29) · [done/](done/NUTRI-068-ci-backend-verde.md) |
| NUTRI-069 | Inicio de sesión del admin con estilo y en español | backend | 🟡 baja | ✅ hecho (PR #45) · [done/](done/NUTRI-069-login-admin-estilo-i18n.md) |
| NUTRI-070 | Subir el backend a Ruby 3.4 (3.3 sin soporte el 2027-03-31) | backend+infra | 🟠 media | ✅ hecho (PR #96) · [done/](done/NUTRI-070-ruby-3-4.md) |
| NUTRI-071 | Admin sin valores internos en inglés (perfil, suscripción, etiquetas) | backend | 🟡 baja | ✅ hecho (PR #46) · [done/](done/NUTRI-071-backoffice-valores-traducidos.md) |
| NUTRI-072 | App: textos fuera de i18n y fallos de maquetación | mobile | 🟠 media | ✅ hecho (PR #97) · [done/](done/NUTRI-072-app-pulido-i18n-maquetacion.md) |
| **4 · Plataforma del entrenador** ([épica](epics/mvp4-plataforma-entrenador.md)) | | | | |
| NUTRI-043 | Roles, organizaciones y permisos | backend | 🔴 crítica | ✅ hecho (PR #34) · [done/](done/NUTRI-043-roles-organizaciones-permisos.md) |
| NUTRI-044 | Vínculo entrenador ↔ cliente e invitaciones | backend+mobile | 🔴 crítica | ✅ hecho (PR #35) · [done/](done/NUTRI-044-vinculo-entrenador-cliente.md) |
| NUTRI-045 | Biblioteca privada del entrenador (ejercicios, recetas, alimentos) | backend | 🔴 crítica | ✅ hecho (PR #36) · [done/](done/NUTRI-045-biblioteca-entrenador.md) |
| NUTRI-046 | Bloques reutilizables de entrenamiento (sesión, semana, programa) | backend | 🔴 crítica | ✅ hecho (PR #40) · [done/](done/NUTRI-046-bloques-entrenamiento.md) |
| NUTRI-047 | Bloques reutilizables de dieta (comida, día, semana) | backend | 🔴 crítica | ✅ hecho (PR #41) · [done/](done/NUTRI-047-bloques-nutricion.md) |
| NUTRI-048 | Aplicar bloques al calendario del cliente | backend | 🔴 crítica | ✅ hecho (PR #42) · [done/](done/NUTRI-048-aplicar-bloques-calendario.md) |
| NUTRI-049 | Deportes configurables (trail, boxeo, pádel, fuerza…) | backend | 🔴 alta | ✅ hecho (PR #33) · [done/](done/NUTRI-049-deportes-configurables.md) |
| NUTRI-050 | Panel del entrenador: estructura, navegación y clientes (en la app; sustituido por NUTRI-073) | mobile | 🔴 crítica | ✅ hecho (PR #43) · [done/](done/NUTRI-050-panel-entrenador-shell.md) |
| NUTRI-073 | Panel del entrenador en el backoffice `/admin` (acceso, navegación y clientes) | backend (backoffice) | 🔴 crítica | ✅ hecho (PR #47) · [done/](done/NUTRI-073-panel-entrenador-backoffice.md) |
| NUTRI-074 | Borrar de la app el panel del entrenador (sin código muerto) | mobile+backend | 🔴 crítica | ✅ hecho (PR #48) · [done/](done/NUTRI-074-retirar-panel-entrenador-app.md) |
| NUTRI-051 | Editor de bloques de entrenamiento en el panel web | backend (backoffice) | 🔴 crítica | ✅ hecho (PR #49) · [done/](done/NUTRI-051-editor-bloques-entreno-ui.md) |
| NUTRI-052 | Editor de bloques de dieta en el panel web | backend (backoffice) | 🔴 crítica | ✅ hecho (PR #51) · [done/](done/NUTRI-052-editor-bloques-dieta-ui.md) |
| NUTRI-053 | Calendario del cliente en el panel web (aplicar bloques) | backend (backoffice) | 🔴 crítica | ✅ hecho (PR #57) · [done/](done/NUTRI-053-calendario-cliente-ui.md) |
| NUTRI-075 | El staff abre el panel de cualquier organización (modo soporte) | backend (backoffice) | 🟠 alta | ✅ hecho (PR #52) · [done/](done/NUTRI-075-staff-abre-panel-organizacion.md) |
| NUTRI-054 | El cliente ve y sigue el plan de su entrenador | mobile+backend | 🔴 alta | ✅ hecho (PR #63) · [done/](done/NUTRI-054-cliente-plan-entrenador.md) |
| NUTRI-055 | IA: generar ejercicios y recetas para la biblioteca | backend (+ backoffice) | 🟠 alta | ✅ hecho (PR #68) · [done/](done/NUTRI-055-ia-generar-items.md) |
| NUTRI-056 | IA: generar sesiones, días de dieta, semanas y programas | backend (+ backoffice) | 🟠 alta | ✅ hecho (PR #69) · [done/](done/NUTRI-056-ia-generar-bloques.md) |
| NUTRI-057 | Panel de estilos de imagen (proveedor, modelo, prompt base) | backend (+ backoffice) | 🟠 alta | ✅ hecho (PR #70) · [done/](done/NUTRI-057-panel-estilos-imagen.md) |
| NUTRI-058 | Generar imágenes de recetas y ejercicios con el estilo elegido | backend (+ backoffice) + mobile | 🟠 alta | ✅ hecho (PR #71) · [done/](done/NUTRI-058-generar-imagenes-items.md) |
| NUTRI-059 | Notificaciones del entrenador, email y preferencias | backend (+ backoffice) + mobile | 🟠 media-alta | ✅ hecho (PR #66) · [done/](done/NUTRI-059-notificaciones-entrenador-email.md) |
| NUTRI-060 | Mensajes entrenador ↔ cliente | backend (+ backoffice) + mobile | 🟠 media | ✅ hecho (PR #67) · [done/](done/NUTRI-060-mensajes-entrenador-cliente.md) |
| NUTRI-061 | Revisión de check-ins y ajustes por el entrenador | backend (+ backoffice) + mobile | 🟠 alta | ✅ hecho (PR #64) · [done/](done/NUTRI-061-revision-checkins-entrenador.md) |
| NUTRI-062 | Planes para entrenadores (límites por número de clientes) | backend | 🟡 baja | ⏸ aparcado (cuenta de Stripe) |
| NUTRI-063 | Manual de usuario con capturas automáticas | docs+tooling | 🔴 alta | ✅ hecho (PR #30) · [done/](done/NUTRI-063-manual-usuario-capturas.md) |
| NUTRI-064 | Preparar el despliegue (Kamal, workflow, web estática) sin credenciales | infra | 🟠 media | ✅ hecho (PR #79) · [done/](done/NUTRI-064-preparar-despliegue.md) |
| NUTRI-065 | Datos de demo del entrenador | backend | 🟠 media-alta | ✅ hecho (PR #76) · [done/](done/NUTRI-065-demo-entrenador.md) |
| NUTRI-066 | Tests end-to-end de los flujos del entrenador y del cliente | tests | 🟠 media | ✅ hecho (PR #78) · [done/](done/NUTRI-066-e2e-web.md) |
| **5 · Revisión QA con Chrome (2026-12-17)** | | | | |
| NUTRI-100 | Alta de entrenadores y aceptación de invitaciones de miembro en la web | backend (backoffice) | 🔴 alta | ✅ hecho (PR #53) · [done/](done/NUTRI-100-alta-entrenador-y-aceptar-invitacion-miembro-web.md) |
| NUTRI-101 | Ficha del cliente: asignar asistentes y cambiar de entrenador | backend (backoffice) | 🟠 media | ✅ hecho (PR #58) · [done/](done/NUTRI-101-ficha-cliente-asignar-asistentes-y-entrenador.md) |
| NUTRI-102 | Páginas de error 404 y 500 propias en `/admin` | backend | 🟠 media | ✅ hecho (PR #56) · [done/](done/NUTRI-102-paginas-error-404-500-admin.md) |
| NUTRI-103 | Contraseña y cuenta propia del entrenador en la web | backend (backoffice) | 🟠 media | ✅ hecho (PR #89) · [done/](done/NUTRI-103-contrasena-y-cuenta-del-entrenador-web.md) |
| NUTRI-104 | Backoffice: pulido de detalles en staff y panel | backend (backoffice) | 🟡 baja | ✅ hecho (PR #62) · [done/](done/NUTRI-104-backoffice-pulido-staff-y-panel.md) |
| NUTRI-105 | App: «atrás» vuelve a Hoy, Enter no envía el acceso, título y textos del check-in | mobile | 🟠 media | ✅ hecho (PR #59) · [done/](done/NUTRI-105-app-navegacion-atras-y-login-teclado.md) |
| NUTRI-106 | App: editar el perfil sin recorrer 13 pasos y poder salir del formulario inicial | mobile | 🟠 media | ✅ hecho (PR #60) · [done/](done/NUTRI-106-app-editar-perfil-por-secciones-y-salida-onboarding.md) |
| NUTRI-107 | App: la sesión de carrera no dice qué hay que hacer | backend+mobile | 🟠 media | ✅ hecho (PR #61) · [done/](done/NUTRI-107-app-sesion-carrera-sin-contenido.md) |
| NUTRI-109 | Las carreras ignoran la fatiga, la descarga y las lesiones del check-in | backend | 🟡 baja | ⏸ aparcado (fuera de foco: motor automático de carrera; propietario, 2026-12-18) |
| NUTRI-108 | App: el deportista elige cualquier deporte configurado | backend+mobile | 🔴 alta | ✅ hecho (PR #54) · [done/](done/NUTRI-108-app-elegir-cualquier-deporte.md) |
| **6 · Multideporte y diseño de la app (2026-12-18)** | | | | |
| NUTRI-114 | Catálogo global y plantillas de bloques para cada deporte | backend | 🔴 alta | ✅ hecho (PR #98) · [done/](done/NUTRI-114-catalogo-plantillas-multideporte.md) |
| NUTRI-115 | Deporte «Gimnasio» y demo multideporte | backend + mobile | 🔴 alta | ✅ hecho (PR #99) · [done/](done/NUTRI-115-gimnasio-y-demo-multideporte.md) |
| NUTRI-116 | Las recetas sin ingredientes no declaran alérgenos | backend | 🔴 alta | 📋 pendiente |
| NUTRI-117 | Cambiar peso u objetivo no recalcula las calorías | backend | 🟠 media | 📋 pendiente |
| NUTRI-110 | App: auditoría de diseño y usabilidad con capturas | mobile + docs | 🔴 alta | ✅ hecho (PR #101) · [done/](done/NUTRI-110-app-auditoria-diseno-usabilidad.md) |
| NUTRI-118 | App: un fallo de la API se muestra como «no hay datos» o deja la pantalla cargando | mobile | 🔴 alta | ✅ hecho en NUTRI-112 (PR #103) · [done/](done/NUTRI-118-app-errores-de-red-como-estado-vacio.md) |
| NUTRI-111 | App: navegación y estructura de pantallas | mobile | 🔴 alta | ✅ hecho (PR #102) · [done/](done/NUTRI-111-app-navegacion-estructura.md) |
| NUTRI-112 | App: coherencia visual y estados de todas las pantallas | mobile | 🔴 alta | ✅ hecho (PR #103) · [done/](done/NUTRI-112-app-coherencia-visual-estados.md) |
| NUTRI-113 | App: microanimaciones, accesibilidad y feedback | mobile | 🟠 media | ✅ hecho (PR #104) · [done/](done/NUTRI-113-app-movimiento-accesibilidad-feedback.md) |
| NUTRI-119 | App: Progreso con métricas propias de cada deporte | backend + mobile | 🟡 baja | 📋 pendiente |

> **Renumeración 2026-10-25:** los pendientes se renumeraron para que el ID
> siga el orden de ejecución (nuevo UX primero). Los hechos conservan su ID.
> Equivalencias con la numeración anterior: 010→036, 011→039, 014→040,
> 015→031, 016→034, 017→035, 018→033, 020→038, 021→037, 022→041, 023→042.
> Las specs archivadas en `context/changes/archive/` citan la numeración antigua.

## Orden de ejecución recomendado

> **Revisión 2026-12-17 (decisión del propietario):** el entrenador, el centro y su equipo
> gestionan a sus clientes desde la web **`/admin`** (backoffice ERB + Hotwire, escritorio
> primero y adaptado a móvil); la app es solo del deportista (marcar entrenos y comidas,
> check-in, avisos, mensajes). El panel de NUTRI-050 en la app se sustituye (NUTRI-073) y
> se borró sin dejar código muerto (NUTRI-074, hecho). Por eso 069 y 071 suben en la cola.
>
> **Revisión 2026-12-16 (decisión del propietario):** el objetivo final es una
> **herramienta premium para entrenadores** de cualquier deporte (visión en
> `docs/11-plataforma-entrenador/vision.md`). La factoría (`bin/factory`,
> orden real en `factory/queue.txt`) ejecuta: ~~022~~ → ~~063 (manual)~~ → ~~023~~ → ~~024~~ → ~~067~~ →
> cimientos del entrenador (~~049~~, ~~043~~, ~~044~~, ~~045~~) → planificador (~~046~~, ~~047~~, ~~048~~) →
> panel web en `/admin` (~~069 login~~, ~~071 textos del admin~~, ~~073 panel del entrenador~~, ~~074 borrar el panel de la app~~, ~~051 editor de entreno~~, ~~052 editor de dieta~~, ~~075 modo soporte del staff~~, ~~053 calendario~~) → cliente (~~054~~, ~~061~~) → comunicación (~~029~~, ~~059~~, ~~060~~) → IA
> (~~055~~, ~~056~~, ~~057~~, ~~058~~ (PR #71), ~~025~~) → ~~resto del bloque 2 (025–028)~~ → ~~demo (065, 030)~~ → ~~e2e (066)~~ →
> ~~despliegue preparado (064)~~ → ~~legal y cuenta (035, 034, 033)~~ → ~~103~~ (PR #89) → ~~041~~ (PR #90) → ~~042~~ (PR #91) → ~~040~~ (PR #95) → ~~039~~ (PR #92). Siguiente según `factory/queue.txt`: ~~070~~ (PR #96) → ~~072~~ (PR #97) → ~~114~~ (PR #98) → ~~115~~ (PR #99) → ~~110~~ (PR #101) → ~~111~~ (PR #102) → ~~118~~ y ~~112~~ (PR #103) → ~~113~~ (PR #104) → 119 **← siguiente**.
> ~~**NUTRI-068**~~ (CI del backend en verde, PR #29) iba delante de todo: desbloquea
> la puerta de merge de los PR del backend. Mantenimiento al día: ~~NUTRI-070~~
> (Ruby 3.4, PR #96) y ~~NUTRI-072~~ (i18n y maquetación de la app, PR #97).
> El orden de abajo es el histórico del 2026-10-25.
> Bloque 5 (revisión QA del 2026-12-17): ~~100~~ (PR #53); ~~108~~ (PR #54); ~~102~~ (PR #56); ~~101~~ (PR #58); ~~105~~ (PR #59); ~~106~~ (PR #60); ~~107~~ (PR #61); ~~104~~ (PR #62); ~~103~~ (PR #89); 109 queda aparcado (fuera de foco).

Revisión 2026-10-25 (decisión de producto): **primero el nuevo UX**, después
las funcionalidades que hacen la demo completa y vendible, y al final lo
aparcado (pagos, legal, stores…). No se lanza a público sin el bloque legal.
Diseño de referencia y tokens en
`docs/08-diseno/diseno-y-ux.md §Sistema visual claro` (incluye el enlace al canvas).

**Hechos:** ~~NUTRI-001~~ · ~~002~~ · ~~003~~ · ~~004~~ · ~~005~~ · ~~006~~ · ~~007~~ · ~~008~~ · ~~009~~ · ~~010~~ · ~~011~~ · ~~012~~ · ~~013~~ · ~~014~~ · ~~015~~ · ~~016~~ · ~~017~~ · ~~018~~ · ~~019~~ · ~~020~~ · ~~021~~ · ~~022~~ · ~~023~~ · ~~024~~ · ~~049~~ · ~~063~~ (PRs #1-#23, #27, #30, #31, #33, #38).

### 1 · Nuevo UX — **bloque completo**
1. ~~**NUTRI-010** — sistema de diseño en la app.~~ ‖ ~~**NUTRI-011** — imágenes del catálogo.~~
2. ~~**NUTRI-014** — pantalla Hoy.~~ ~~**NUTRI-015** — entreno y comida del día.~~
3. ~~**NUTRI-016** — check-in paso a paso.~~
4. ~~**NUTRI-017** — progreso y perfil.~~
5. ~~**NUTRI-018** — onboarding.~~
6. ~~**NUTRI-020** — backoffice (sistema visual + buscador global).~~

Las pantallas usan los datos que ya existen; lo que pide funcionalidad nueva
(estado "hecho", racha, día real del plan…) se pinta solo si existe y se
completa en el bloque 2.

### 2 · Funcionalidades para una demo completa
5. ~~**NUTRI-021** — cerrar el bucle semanal.~~
6. ~~**NUTRI-022** — dieta y alergias.~~ ‖ ~~**NUTRI-023** — día real del plan + horario de comidas.~~
7. ~~**NUTRI-024** — marcar como hecho.~~ → ~~**NUTRI-025** — racha y cumplimiento.~~
8. ~~**NUTRI-026** — detalle de receta/ejercicio.~~ ‖ ~~**NUTRI-027** — ampliar catálogo.~~ (PR #74)
9. ~~**NUTRI-028** — objetivo con fecha en la app.~~ (PR #75) ‖ ~~**NUTRI-029** — avisos.~~
10. ~~**NUTRI-030** — datos de demo (la demo se enseña en local).~~ (PR #77)

### 3 · Más adelante (aparcados)
11. **NUTRI-031** — staging → **NUTRI-032** — demo por enlace.
12. Legal y cuenta (imprescindible para lanzar): ~~**NUTRI-033**~~ (PR #88) · ~~**034**~~ · ~~**035**~~.
13. Cobro y stores: **NUTRI-036** (Stripe) → **NUTRI-037** (stores).
14. Resto: NUTRI-038 (push), ~~039 (PDF/jobs)~~ (PR #92), ~~040 (manual admin)~~ (PR #95), ~~041~~ (PR #90), 042 (perfil).

### Ajustes de dependencia (revisión)
- **NUTRI-002 (R11) ya implementada.** Lee `Injury` del perfil, no
  `Checkin.discomfort` (sigue sin uso — mapa zona→muscle_group provisional en
  `Rules::InjuryZoneMap`, pendiente de validación del experto). **NUTRI-006
  (lesiones en la app) ya implementada** — alimenta ese filtro de seguridad
  real desde un selector cerrado de zona (ver
  `context/decisions/injury-area-closed-selector.md`), no solo un CRUD sin
  efecto.
- **NUTRI-012 ya implementada (PR #11)** — `Goal`/`Phase` como tablas
  separadas, ver `context/decisions/goal-phase-separate-tables.md`.
  **NUTRI-013 hecha (PR #12)**: fases y viabilidad sobre ese modelo.

## Ruta crítica al MVP (lanzar cuanto antes)

> Desde 2026-10-25 esta ruta es el **bloque 3** del orden de arriba: se aborda
> después del nuevo UX y la demo funcional. Sigue siendo imprescindible para lanzar.

Objetivo: sacar el MVP lo antes posible **sin riesgo legal**. Lo imprescindible
para poder lanzar, en orden:

**Funciona de punta a punta:**
1. ~~NUTRI-004~~ · ~~NUTRI-003~~ · ~~NUTRI-007~~ · ~~NUTRI-008~~ · ~~NUTRI-009~~ · ~~NUTRI-006~~ · ~~NUTRI-019~~ (hechos)

**No se puede lanzar sin esto (legal/cuenta):**
4. ~~NUTRI-033~~ (recuperar contraseña, hecho; necesita una cuenta SMTP en producción) · 5. ~~NUTRI-034~~ (GDPR, hecho) · 6. ~~NUTRI-035~~ (disclaimers, hecho)

**Salir a producción y stores:**
7. NUTRI-031 (Kamal/producción) · 8. NUTRI-037 (build + stores) · 9. NUTRI-036 (Stripe, para cobrar)

**Después del lanzamiento (mejora continua):**
~~039 (PDF/jobs)~~, 038 (push), ~~040 (manual)~~, ~~041~~→042 (perfil: aversiones/objetivo secundario, referencia en `motor-reglas.md §4.5`). Metas con fecha: ~~012~~ · ~~013~~ hechas; 028 (app) en el bloque 2.

> Nota: R11 (NUTRI-002) ya está implementada (PR #6) — el motor excluye
> ejercicios de la zona lesionada con máxima prioridad, sobre un mapa
> zona→muscle_group provisional pendiente de validación del experto. NUTRI-006
> (declarar lesiones desde la app, PR #9) ya está implementada — un usuario
> real puede alimentar esta regla sin pasar por el admin.
>
> Nota: Pundit (NUTRI-005) ya implementada (PR #7) — autorización real en API
> y admin, manteniendo 404 en accesos cross-user (ver
> `context/decisions/pundit-scope-first-then-authorize.md`). Solo
> `Backoffice::UsersController#subscription` está restringida a superadmin.

## Antes de tocar `mobile/`

`mobile/AGENTS.md` es tajante: **leer https://docs.expo.dev/versions/v57.0.0/
antes de escribir código**. Expo SDK 57 + RN 0.86 + React 19.2 son versiones
recientes; la API ha cambiado y las recetas de memoria o de blogs suelen estar
desactualizadas. Aplica a cualquier ticket de `mobile/` (pendientes: 010,
014-018, 021, 023-026, 028, 029, 032-035, 037, 038, 041, 042).

## Nota sobre `docs/09-implementacion/plan-arranque.md`

Ese roadmap está **desactualizado respecto al código**: las fases 0–3 están en
su mayoría implementadas y el motor de reglas (fase 4) existe con specs, cosa
que el documento aún da por pendiente. Este backlog parte del estado real del
repo, no del roadmap. Conviene actualizar el roadmap en algún momento.
