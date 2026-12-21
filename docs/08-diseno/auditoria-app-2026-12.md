# Auditoría de diseño y usabilidad de la app — diciembre 2026

**NUTRI-110 · 2026-12-20.** Mide la distancia entre la app del deportista
(`mobile/`) y el sistema visual claro v2 ([`diseno-y-ux.md`](diseno-y-ux.md)
§Sistema visual claro y [`sistema-visual.md`](sistema-visual.md)). No cambia
pantallas: es la lista de trabajo de **NUTRI-111** (navegación y estructura),
**NUTRI-112** (coherencia visual y estados) y **NUTRI-113** (movimiento,
accesibilidad y feedback).

## Cómo se ha hecho

- **Capturas.** Todas las `cliente-*` de `tools/screenshots/screens.json`,
  regeneradas a 390 px (DPR 2) el 2026-12-20. Están en
  [`docs/manual/img/`](../manual/img/), con el nombre de la tabla y el sufijo
  `-mobile.png`. 111–113 las regenerarán: para ver las que se auditaron, abre el
  commit de este documento.
- **Capturas nuevas para la auditoría** (solo móvil):
  - `cliente-estado-{error,carga,sin-conexion}-*`: estados de las pantallas con
    datos. La herramienta simula la API con el campo `api` de `screens.json`:
    **error** responde 500, **carga** no contesta nunca y **sin conexión** hace
    fallar la petición. La puerta de sesión sí contesta.
  - `cliente-deporte-{gimnasio,padel,trail}-*`: revisión multideporte con tres
    clientas de la demo de NUTRI-115. El 20 de diciembre es domingo, día de
    descanso para las tres; sus sesiones se abren por URL.
  - `cliente-panel-web`, `cliente-no-encontrada` y `cliente-cambiar-ejercicio`:
    rutas y hojas que no tenían captura.
- **Código.** Cada pantalla se ha leído contra los tokens, los componentes de
  `mobile/src/components/ui/` y las reglas de accesibilidad. Lo que solo pasa en
  el teléfono (zona segura, texto grande del sistema, lector de pantalla) se ha
  juzgado por el código y va marcado **(código)**.
- **Gravedad.**
  - 🔴 engaña o bloquea a la persona, o rompe a la vista una regla dura del
    sistema: texto de cuerpo de menos de 15 px, objetivo táctil de menos de
    44 px, estado equivocado, carrera en una pantalla general o acción
    destructiva sin confirmar.
  - 🟠 incoherencia clara entre pantallas o estado que falta.
  - 🟡 pulido.
- **Ticket.**
  - **111**: cómo se llega, pestañas, cabecera y «atrás», Perfil, enlaces.
  - **112**: componentes, tokens, tipografía, espaciado, imágenes, contenido de
    cada deporte y estados vacío, carga, error y sin conexión.
  - **113**: animaciones, *Reduce Motion*, etiquetas y roles, objetivos
    táctiles, contraste, texto grande, respuesta al pulsar y al guardar, y
    confirmaciones.

Rutas de los ficheros relativas a `mobile/src/`.

## Resumen

| | 🔴 | 🟠 | 🟡 | Total |
|---|---|---|---|---|
| NUTRI-111 | 2 | 15 | 8 | 25 |
| NUTRI-112 | 9 | 35 | 42 | 86 |
| NUTRI-113 | 10 | 19 | 16 | 45 |
| **Total** | **21** | **69** | **66** | **156** |

**Estado de NUTRI-111.** Resueltos los 25 hallazgos: A1, B17, A2, T8, A3, C23,
A6, A7, C7, C19, B54, A15, A20, B5, B7, B10 (parcial), B18, B21, B42, C6, C8,
C26, A51, A32 y A59 (marcados con ✅ 111 en su fila). Cabecera común con zona
segura (`ScreenHeader` y `use-top-inset`), pestaña de origen marcada en las
pantallas ocultas y en los detalles, Perfil por secciones, y Mensajes y Avisos
también desde Perfil. B10 es parcial: las filas de «Tu día» ahora son entradas
útiles (llevan a su sesión o a las comidas de ese día) y la foto del entreno
abre la sesión; con dos sesiones, cada tarjeta lleva el título de su sesión y ya no
la etiqueta «Entreno de hoy» repetida. Pero el entreno y las comidas siguen saliendo en su tarjeta y en «Tu día».
T8: las pantallas de Bienvenida y del panel web (`/coach-web`), que no estaban en
la lista, siguen con relleno superior fijo; quedan para NUTRI-112.

**Estado de NUTRI-112.** Resueltos 81 hallazgos (marcados con ✅ NUTRI-112 en su
fila): tokens nuevos (`Spacing.screen`, `Type.step`, `Type.badge`, `AuthMaxWidth`,
`missed`, `dangerText`, `dangerSoft`), componentes comunes de estado, ajustes y
confirmación (ver [`sistema-visual.md`](sistema-visual.md) §Componentes de estado y
ajustes) y estados de carga, vacío, error y sin conexión en las pantallas con datos.
Pendientes (🟡): C18, parcial (Progreso enseña las sesiones hechas con el nombre
del deporte; las métricas propias de cada deporte pasan a NUTRI-119), A40, B28,
B43 y B57. Para NUTRI-113: las preguntas del check-in y del objetivo siguen en
`Type.subtitle` mientras la del formulario inicial usa `Type.title`; conviene
unificar el tamaño de la «pregunta grande» al revisar el movimiento y los textos.

**Estado de NUTRI-113.** Resueltos los 45 hallazgos marcados con ✅ NUTRI-113 en su
fila: tokens comunes `Motion`, `Pressed`, `Disabled` y `FocusRing` y el hook
`useMotion` (con *Reduce Motion* no se anima nada), envoltorio de `expo-haptics`,
componentes `Sheet`, `NumberStepper` y `SwitchControl`, chips y botones de texto de
48 px, `Button` con `minHeight`, feedback en Hoy («¡Día completado!», racha con
efecto *pop*), confirmaciones (desmarcar entreno con valoración, cerrar sesión,
eliminar lesión), campos de fecha y hora con máscara (provisional, en lugar de
selectores nativos) y cumplimiento (C15) siempre a 8 semanas en su propia sección.
Notas: A36, A41, A42, A56, C20 y A14 ya estaban resueltos por NUTRI-112
(verificados y con test). Nuevo token de color `control` (`#76837c`, 4,0:1 sobre
blanco y 3,6:1 sobre `surface`) para los anillos pendientes y las pistas apagadas
de los interruptores.

Los hallazgos llevan la letra del grupo en que se revisaron (A: acceso y
ajustes, B: Hoy y el plan, C: seguimiento, T: transversal); la numeración tiene
huecos donde un hallazgo repetido se fusionó con otro.

Lo más grave:

1. **Un fallo de la API se presenta como «no hay nada».**
   - Hoy ofrece **Generar mi plan** a quien ya tiene plan (B1).
   - Progreso dice «Aún no tienes medidas» y ofrece **Crear objetivo** (C12).
   - El entreno, las comidas, la receta y el ejercicio dicen «No encontramos…»
     (B16, B36, B38, B47).
   - El check-in se queda cargando para siempre (C1).
   - Ninguna petición tiene tiempo límite (T9).
   - Esto abre **[NUTRI-118](../../tasks/NUTRI-118-app-errores-de-red-como-estado-vacio.md)**
     (fallo funcional, antes de 112).
2. **No hay una pieza común de pantalla.**
   - Cada pantalla pone su margen superior: 0, 24, 32 o 60 px, sin zona segura.
     En un iPhone con isla, el «atrás» queda debajo de la barra de estado (A2,
     T8).
   - El margen lateral es 16 o 28 px; el sistema pide 20 (A4, T11).
   - Ninguna pestaña queda marcada en las pantallas secundarias (A1, B17).
3. **Mensajes y avisos solo se encuentran por dos iconos sin texto en Hoy**
   (A6, B9): no están en Perfil ni en «Tu entrenador».
4. **Objetivos táctiles por debajo de 44 px**: chips, «Regístrate», «Eliminar»
   lesión, interruptores en la web y el enlace de un mensaje (T4, A14, A41,
   C22).
5. **La app aún piensa en corredores**:
   - El objetivo con fecha ofrece 5 km, 10 km y maratón a gimnasio y pádel
     (A45, B48).
   - Las sesiones de pádel y trail esconden sus datos clave (desnivel, duración,
     rondas) en una línea con jerga del panel: «RPE», «RIR», «Duración (min)»
     (B23, B50, B51).
   - La app solo traduce 4 de los 18 tipos de sesión (B53).
6. **Movimiento**: casi todo respeta *Reduce Motion*. No lo respetan las dos
   hojas inferiores (T1). Falta un ayudante común y faltan los momentos que el
   sistema pide: resultado del check-in, celebración de racha y paso siguiente
   (T2, T3).

En las pantallas generales no aparecen kilómetros ni ritmo: solo en el
objetivo con fecha (A45) y, como es lógico, en la sesión de carrera
(`cliente-carrera`).

## Rutas y capturas

Todas las rutas de `mobile/src/app/`:

| Ruta | Fichero | Capturas | Sección |
|---|---|---|---|
| `/` | `app/index.tsx` | — solo redirige (bienvenida, panel web, formulario inicial o Hoy) | — |
| `+html` | `app/+html.tsx` | — documento HTML de la web, sin pantalla | — |
| `/welcome` | `app/welcome.tsx` | `cliente-bienvenida` | Bienvenida |
| `/login` | `app/login.tsx` | `cliente-acceso`, `cliente-registro-consentimiento` | Acceso |
| `/forgot-password` | `app/forgot-password.tsx` | `cliente-recuperar-contrasena` | Recuperar contraseña |
| `/reset-password` | `app/reset-password.tsx` | `cliente-nueva-contrasena` | Nueva contraseña |
| `/onboarding` | `app/onboarding.tsx` | `cliente-aviso-medico`, `cliente-onboarding`, `cliente-onboarding-error` | Aviso médico, Formulario inicial |
| `/coach-web` | `app/coach-web.tsx` | `cliente-panel-web` | Panel web |
| `+not-found` | `app/+not-found.tsx` | `cliente-no-encontrada` | No encontrada |
| `/join/[code]` | `app/join/[code].tsx` | `cliente-invitacion` | Invitación |
| `/plan` (Hoy) | `app/(app)/plan.tsx` | `cliente-hoy`, `-hoy-entrenador`, `-hoy-plan`, `-hoy-pdf`, `-deporte-*-hoy`, `-estado-{error,carga,sin-conexion}-hoy` | Hoy |
| `/training/[id]` | `app/(app)/training/[id].tsx` | `cliente-entreno`, `-carrera`, `-cambiar-ejercicio`, `-entreno-{plan,omitir,valorar,omitida}`, `-deporte-*-sesion`, `-estado-{error,carga}-entreno` | Entreno |
| `/exercise/[id]` | `app/(app)/exercise/[id].tsx` | `cliente-ejercicio` | Ejercicio |
| `/nutrition/[id]` | `app/(app)/nutrition/[id].tsx` | `cliente-comidas`, `-comidas-otro-dia`, `-comida-plan`, `-estado-error-comidas` | Comidas |
| `/recipe/[id]` | `app/(app)/recipe/[id].tsx` | `cliente-receta` | Receta |
| `/checkin` | `app/(app)/checkin.tsx` | `cliente-checkin`, `-checkin-{entrenos,revision,revisado}`, `-deporte-trail-checkin`, `-estado-{error,carga,sin-conexion}-checkin` | Check-in |
| `/progress` | `app/(app)/progress.tsx` | `cliente-progreso`, `-deporte-*-progreso`, `-estado-{error,carga}-progreso` | Progreso |
| `/profile` | `app/(app)/profile.tsx` | `cliente-perfil`, `-deporte-*-perfil` | Perfil |
| `/edit-profile` | `app/(app)/edit-profile.tsx` (reexporta `features/onboarding/edit-profile-screen.tsx`) | `cliente-editar-perfil`, `-dieta`, `-alergias`, `-deporte`, `-deporte-general`, `-estado-error-editar-perfil` | Editar perfil |
| `/injuries` | `app/(app)/injuries.tsx` | `cliente-lesiones`, `-estado-error-lesiones` | Lesiones |
| `/goal` | `app/(app)/goal.tsx` | `cliente-objetivo`, `-estado-error-objetivo` | Objetivo |
| `/meal-times` | `app/(app)/meal-times.tsx` | `cliente-horario-comidas`, `-estado-error-horario-comidas` | Horario de comidas |
| `/notices` | `app/(app)/notices.tsx` | `cliente-avisos`, `-estado-{error,carga}-avisos` | Avisos |
| `/notification-preferences` | `app/(app)/notification-preferences.tsx` | `cliente-avisos-preferencias`, `-estado-error-avisos-preferencias` | Preferencias de avisos |
| `/messages` | `app/(app)/messages.tsx` | `cliente-mensajes`, `-estado-{error,carga}-mensajes` | Mensajes |
| `/coach` | `app/(app)/coach.tsx` | `cliente-entrenador-codigo`, `-entrenador`, `-entrenador-desvincular`, `-estado-error-entrenador` | Tu entrenador |
| `/legal` | `app/(app)/legal.tsx` | `cliente-aviso-legal` | Aviso legal |
| `/privacy` | `app/(app)/privacy.tsx` | `cliente-privacidad-datos`, `cliente-eliminar-cuenta` | Privacidad |

Perfil no tiene captura de error: no llama a la API, salvo la puerta de sesión.
Los estados sin captura están al final, en
[Estados y pasos sin captura](#estados-y-pasos-sin-captura).

## Estructura y navegación

Toques desde Hoy:

| Destino | Toques | Cómo se llega |
|---|---|---|
| Perfil y sus filas: Editar perfil, Objetivo, Horario de comidas, Preferencias de avisos, Tu entrenador, Lesiones y Aviso legal | 2 | Pestaña Perfil |
| Privacidad y datos, y borrar la cuenta | 3 | Perfil → Aviso legal y privacidad → Privacidad y datos |
| Privacidad y datos, y borrar la cuenta | 2 | Perfil → Privacidad y datos (NUTRI-111; antes 3 toques) |
| Mensajes | 1 | Icono de la cabecera de Hoy, o 2 toques desde Perfil → Mensajes y desde Tu entrenador → «Escribir a tu entrenador»; solo si hay entrenador (NUTRI-111) |
| Avisos | 1 | Campana de Hoy, o 2 toques desde Perfil → Avisos (NUTRI-111) |
| Sesión de otro día | 1-2 | Desde Hoy: «Tu día», y en día de descanso «Ver próximo entreno»; dentro del entreno, las pastillas para cambiar de sesión de la semana (NUTRI-111, antes sin acceso, B54) |

| # | Hallazgo | Captura | Gravedad | Ticket |
|---|---|---|---|---|
| A1 | Ninguna pestaña queda marcada en las pantallas ocultas (`href: null`): la píldora solo se pinta si `route.key === activeKey` (`components/ui/tab-bar.tsx:36,48`). En Editar perfil, Lesiones, Objetivo, Horario, Preferencias, Aviso legal, Privacidad y Tu entrenador la persona pierde el «dónde estoy». Debería quedar marcada Perfil, o la pestaña de origen. | `cliente-editar-perfil`, `cliente-lesiones` | 🟠 | ✅ 111 |
| B17 | Tampoco se marca ninguna pestaña en los detalles (entreno, comidas, ejercicio y receta). Son rutas de las pestañas que no están en `TABS` (`tab-bar.tsx:36-48`) ni declaradas en `app/(app)/_layout.tsx`, y por eso tampoco tienen transición. | `cliente-entreno`, `cliente-ejercicio`, `cliente-comidas` | 🟠 | ✅ 111 |
| A2 | No hay zona segura arriba (código). Solo el tab bar usa `useSafeAreaInsets` (`tab-bar.tsx:34`). Las pantallas con `ScreenHeader` sin margen superior (`injuries.tsx:104`, `goal-screen.tsx:245`, `meal-times.tsx:114`, `legal.tsx:27`, `privacy.tsx:70`, `coach-screen.tsx:91`, `checkin.tsx:204`, `messages-screen.tsx:164`) pintan el «atrás» en y≈0, y en un iPhone con muesca o isla queda bajo la barra de estado. | `cliente-lesiones`, `cliente-objetivo` | 🔴 | ✅ 111 |
| T8 | Otras pantallas fijan `paddingTop: 60` (`plan.tsx:435`, `notices.tsx:120`, `notification-preferences.tsx:102`) o 64 (`disclaimer-gate.tsx:60`, `wizard.tsx:238`) en vez de la zona segura: en la web dejan un hueco de 60 px y en el teléfono no se adaptan. | `cliente-avisos` vs `cliente-mensajes` | 🔴 | ✅ 111 |
| A3 | El título de la cabecera cae a una altura distinta en cada pantalla porque cada una pone su `paddingTop`: 0 en Lesiones (título a unos 35 px), 24 en Perfil (`profile.tsx:123`), 32 en Editar perfil (`edit-profile-screen.tsx:350`, unos 65 px) y 60 en Preferencias (unos 95 px). Se nota el salto al navegar desde Perfil. | `cliente-lesiones`, `cliente-editar-perfil`, `cliente-avisos-preferencias` | 🟠 | ✅ 111 |
| C23 | En Avisos y Preferencias la `ScreenHeader` va dentro del `ScrollView`: se va con el scroll y tiene doble sangría (la flecha está en x=32 y en Mensajes en x=16) (`notices.tsx:120`, `notification-preferences.tsx:54-55`). | `cliente-avisos` vs `cliente-mensajes` | 🟠 | ✅ 111 |
| A6 | Mensajes y Avisos no aparecen en Perfil ni en «Tu entrenador»: solo se llega por los iconos de la cabecera de Hoy (`plan.tsx:203-206`), y a Mensajes solo si hay entrenador. Quien busca «escribir a mi entrenador» no lo encuentra. | `cliente-perfil`, `cliente-entrenador` | 🟠 | ✅ 111 |
| A7 | Los estados de carga y error de varias pantallas secundarias no tienen `ScreenHeader`, así que no hay «atrás» ni título: `injuries.tsx:82-98`, `goal-screen.tsx:191-206`, `meal-times.tsx:104-110` (carga) y `coach-screen.tsx:78-84` (carga). Lo mismo pasa en las pestañas Check-in (C11) y Progreso (C21). | `cliente-estado-error-lesiones`, `cliente-estado-error-objetivo` | 🟠 | ✅ 111 |
| C7 | Check-in es una pestaña raíz y lleva flecha «atrás» (`ScreenHeader … fallback="/(app)/plan"`, `checkin.tsx:204,418`). Desde el paso 2 hay además un botón «Atrás» terciario (`:373-381`): dos «atrás» que hacen cosas distintas. Progreso, también pestaña raíz, no tiene flecha. | `cliente-checkin-entrenos` | 🟠 | ✅ 111 |
| C19 | Progreso no usa una cabecera común: el título va a mano con `paddingTop: Spacing.four` (`progress.tsx:330`) y sin zona segura (código). | `cliente-progreso` | 🟠 | ✅ 111 |
| B54 | En día de descanso no se puede ver la sesión de mañana ni las de otros días: no hay vista de la semana de entreno, aunque las comidas sí tienen selector de días. Solo se llega desde un mensaje o por URL. | `cliente-deporte-padel-hoy`, `cliente-deporte-gimnasio-hoy` | 🟠 | ✅ 111 |

## Pantallas de acceso y primer uso

### Bienvenida — `/welcome` (`app/welcome.tsx`)

| # | Hallazgo | Captura | Gravedad | Ticket |
|---|---|---|---|---|
| A12 | La marca «N» no es la misma que en acceso, invitación y recuperación: aquí usa `Radius.md` y `Type.title` con `fontSize: 26` sobrescrito (`welcome.tsx:74-81`); allí, `Radius.lg` y `Type.subtitle` (`auth-shell.tsx:69-70`, `join-screen.tsx:189`). | `cliente-bienvenida` vs `cliente-acceso` | 🟡 | ✅ NUTRI-112 |
| A13 | El margen lateral es 16 aquí (`welcome.tsx:72`) y 28 en Acceso, la pantalla siguiente: el formulario se estrecha al pulsar «Ya tengo cuenta». | `cliente-bienvenida` | 🟡 | ✅ NUTRI-112 |

### Acceso y registro — `/login` (`app/login.tsx`, `features/auth/auth-shell.tsx`)

| # | Hallazgo | Captura | Gravedad | Ticket |
|---|---|---|---|---|
| A14 | «¿No tienes cuenta? Regístrate» y «¿Ya tienes cuenta? Entra» son un `<Text onPress>` (`login.tsx:113-118`): no tienen `accessibilityRole`, el área táctil mide unos 22 px de alto y no usan `TextButton`. | `cliente-acceso` | 🔴 | ✅ NUTRI-113 |
| A15 | No hay forma visible de volver a Bienvenida: la pantalla no tiene `ScreenHeader` (`login.tsx:79`) y en iOS solo queda el gesto. | `cliente-acceso` | 🟡 | ✅ 111 |
| A16 | Valores fuera de la rejilla y de los tokens. En `AuthShell`: padding 28, gap 32, gap 10 y `maxWidth: 460` (`auth-shell.tsx:67-68`). En login: `marginTop: -8`, 4, 12, padding 14 y gap 2 (`login.tsx:127-131`). | `cliente-acceso` | 🟡 | ✅ NUTRI-112 |
| A17 | Lenguaje y ayudas. La etiqueta dice «Email» (`i18n/es.ts:280`) y «Bienvenido de vuelta» va en masculino. La contraseña no se puede mostrar. El registro no dice que hacen falta 6 caracteres; solo se avisa al restablecerla (`reset-password.tsx:103`). | `cliente-registro-consentimiento` | 🟡 | ✅ NUTRI-113 |
| A18 | La casilla `Check` vive en `features/legal/disclaimer-gate.tsx:12` y la importa login: es un componente base escondido en una función concreta. Marcada usa `green` sobre blanco, con un contraste de 2,34:1, por debajo del 3:1 que pide un control. | `cliente-registro-consentimiento` | 🟠 | ✅ NUTRI-112 |

### Recuperar contraseña — `/forgot-password` (`app/forgot-password.tsx`)

| # | Hallazgo | Captura | Gravedad | Ticket |
|---|---|---|---|---|
| A19 | Cumple casi todo: un `Field` con error, `AuthNotice` con `Reveal` y una vuelta clara. Solo arrastra los valores fuera de tokens de `AuthShell` (A16). | `cliente-recuperar-contrasena` | 🟡 | ✅ NUTRI-112 |

### Nueva contraseña — `/reset-password` (`app/reset-password.tsx`)

| # | Hallazgo | Captura | Gravedad | Ticket |
|---|---|---|---|---|
| A20 | El formulario no ofrece volver a iniciar sesión: «Pedir un enlace nuevo» solo sale si el servidor responde 422 (`reset-password.tsx:93-125`). Quien abre el enlace por error no tiene salida visible. | `cliente-nueva-contrasena` | 🟡 | ✅ 111 |

### Aviso médico — `/onboarding` (`features/legal/disclaimer-gate.tsx`)

| # | Hallazgo | Captura | Gravedad | Ticket |
|---|---|---|---|---|
| A21 | «Cerrar sesión» va antes que el título en el orden de lectura (`disclaimer-gate.tsx:40`): el lector de pantalla anuncia primero la salida. | `cliente-aviso-medico` | 🟡 | ✅ NUTRI-113 |

### Formulario inicial — `/onboarding` (`app/onboarding.tsx`, `features/onboarding/wizard.tsx`)

| # | Hallazgo | Captura | Gravedad | Ticket |
|---|---|---|---|---|
| A23 | Si falla al guardar el perfil, el error sale en una barra arriba con `paddingTop: 50` y padding 24 a mano (`onboarding.tsx:98-101,114`). Empuja todo el formulario hacia abajo, lejos del botón que lo provocó, y no se anuncia: no tiene `accessibilityRole="alert"` ni región viva. | `cliente-onboarding` | 🟠 | ✅ NUTRI-112 |
| A24 | La pregunta de cada paso no lleva `accessibilityRole="header"` (`wizard.tsx:137`) y el foco no salta a la pregunta nueva al pulsar «Siguiente». No hay transición entre pasos (`wizard.tsx:136-209`): `Reveal` solo envuelve el aviso de deporte. | `cliente-onboarding` | 🟡 | ✅ NUTRI-113 |
| A25 | En la web, el campo con error enseña el anillo azul de foco del navegador en vez del borde `danger`: `Field` no define un estado de foco (`components/ui/field.tsx:27-28`). | `cliente-onboarding-error` | 🟡 | ✅ NUTRI-112 |
| A26 | La pregunta va en `Type.subtitle` 26 (`wizard.tsx:242`) y el sistema pide «pregunta grande» en los flujos de una decisión por pantalla. Objetivo repite el mismo tamaño. | `cliente-onboarding` | 🟡 | ✅ NUTRI-112 |

### Panel web (cuenta de entrenador) — `/coach-web` (`features/coach-web/coach-web-screen.tsx`)

| # | Hallazgo | Captura | Gravedad | Ticket |
|---|---|---|---|---|
| A27 | El texto sobre el título va en `Type.label` 14 px y en minúsculas (`coach-web-screen.tsx:109`); la regla es mayúsculas, 15 px y `letterSpacing 1`. La etiqueta de la dirección también va a 14 px (`:113`), tamaño reservado al tab bar. | `cliente-panel-web` | 🟡 | ✅ NUTRI-112 |
| A28 | La caja de la dirección lleva borde sobre `surface` (`coach-web-screen.tsx:69,112`), contra la regla «surface sin borde ni sombra». `maxWidth: 480` (`:100`) no es un token. | `cliente-panel-web` | 🟡 | ✅ NUTRI-112 |

### Página no encontrada — `+not-found` (`app/+not-found.tsx`)

| # | Hallazgo | Captura | Gravedad | Ticket |
|---|---|---|---|---|
| A29 | Solo tiene un título y «Ir al inicio»: no explica qué ha pasado ni ofrece «atrás». Padding 28 y `maxWidth: 460` a mano (`+not-found.tsx:26`). | `cliente-no-encontrada` | 🟡 | ✅ NUTRI-112 |

### Invitación — `/join/[code]` (`features/coach/join-screen.tsx`)

| # | Hallazgo | Captura | Gravedad | Ticket |
|---|---|---|---|---|
| A30 | Copia a mano la cabecera de marca y el contenedor de `AuthShell` en vez de reutilizarlos (`join-screen.tsx:165-172,179-189`: padding 28, `maxWidth: 460`, gap 10). | `cliente-invitacion` | 🟡 | ✅ NUTRI-112 |
| A31 | El error de red es una `Card` con un título y «Reintentar», sin decir qué hacer (`join-screen.tsx:74-86`). El indicador de carga (`:62`) no tiene `accessibilityLabel`. | `cliente-invitacion` | 🟡 | ✅ NUTRI-112 |

## Hoy y el plan

### Hoy — `/plan` (`app/(app)/plan.tsx`)

| # | Hallazgo | Captura | Gravedad | Ticket |
|---|---|---|---|---|
| B1 | Si la API falla (500 o sin red), Hoy enseña «Aún no tienes plan» y **Generar mi plan** a una clienta que sí tiene plan; al pulsarlo se genera un plan nuevo encima del suyo. Los `.catch(() => null)` (`plan.tsx:112-113`) dejan `hasPlan=false` y se pinta el estado vacío (`:244-254`). Hace falta un estado de error con «Reintentar» (NUTRI-118). | `cliente-estado-error-hoy`, `cliente-estado-sin-conexion-hoy` | 🔴 | ✅ NUTRI-112 |
| B2 | Mientras carga solo hay un spinner pequeño en una pantalla en blanco, sin texto ni esqueleto. Como no hay tiempo límite, si la API no contesta se queda así para siempre (`plan.tsx:171-177`). | `cliente-estado-carga-hoy` | 🟠 | ✅ NUTRI-112 |
| B3 | Si falla solo el plan de entreno, la pantalla enseña las comidas sin el entreno y sin ningún aviso (`plan.tsx:112`). La racha y el contador de avisos también desaparecen en silencio (`:116,120`). | `cliente-estado-error-hoy` (código) | 🟠 | ✅ NUTRI-112 |
| B5 | La tarjeta «Calorías» es la única entrada al detalle de comidas, pero no parece pulsable: no tiene flecha ni «Ver comidas» (`plan.tsx:335-338`). Las filas de «Tu día» repiten lo mismo y tampoco se pueden pulsar (`:362-379`). | `cliente-hoy`, `cliente-hoy-pdf` | 🟠 | ✅ 111 |
| B6 | Al ser una `Card` pulsable, el lector de pantalla solo dice «Calorías, botón» (`components/ui/card.tsx:28`): no anuncia el `accessibilityLabel` del anillo, que lleva «934 de 2 233 kcal». | `cliente-hoy` | 🟠 | ✅ NUTRI-113 |
| B7 | La foto del entreno no se puede pulsar (`plan.tsx:283-288`) y las de las comidas sí (`:394-401`): el mismo componente se comporta distinto en la misma pantalla. | `cliente-hoy`, `cliente-hoy-plan` | 🟡 | ✅ 111 |
| B8 | «Hacer check-in» es un botón terciario `surface` dentro de una `Card` `surface`: no parece un botón, parece texto (`plan.tsx:417-421`). | `cliente-deporte-gimnasio-hoy`, `cliente-deporte-trail-hoy` | 🟠 | ✅ NUTRI-112 |
| B9 | Mensajes y avisos son botones solo con icono. Tienen `accessibilityLabel` pero no texto visible, y la regla dice «iconos siempre con texto». El número del globo va a 12 px (`messages-button.tsx:53`, `notice-bell.tsx:53`). | `cliente-hoy-entrenador`, `cliente-deporte-trail-hoy` | 🟠 | ✅ NUTRI-112 |
| B10 | Contenido repetido: el entreno sale en su tarjeta y otra vez en «Tu día», y las comidas en «Tu día» y en el carrusel «Comidas de hoy». Con dos sesiones, las dos tarjetas se titulan «Entreno de hoy» (`plan.tsx:286,365`). | `cliente-hoy-plan` | 🟡 | ✅ 111 (parcial) |
| B11 | El punto de «pendiente» de «Tu día» es `track` sobre `surface` (1,1:1, `plan.tsx:74,452`): casi no se ve. | `cliente-hoy-pdf` | 🟡 | ✅ NUTRI-113 |
| B12 | Dos sesiones distintas llevan la misma foto, porque se usa la imagen del primer ejercicio (`plan.tsx:284`). | `cliente-hoy-plan` | 🟡 | ✅ NUTRI-112 |
| B13 | Racha. Los días fallados van en `danger`, el rojo de los errores de formulario, con un tono de castigo (`features/progress/compliance.tsx:61,67`). Si la racha es 0, la tarjeta se titula «Tu racha» sin ninguna cifra (`:92`). Las iniciales y los símbolos ✓/✕ son caracteres de texto a 14 px, no iconos (`:187-188`). | `cliente-hoy`, `cliente-deporte-padel-hoy` | 🟠 | ✅ NUTRI-112 |
| B14 | La tarjeta del carrusel de comidas mide 200 de ancho y su foto 180 de alto, con un título de 2 líneas: el título se corta («Avena de recuperación c…») y, sin foto, la «N» se pega al título (`plan.tsx:465`, `photo-card.tsx:48,56`). Con texto grande, el chip y el título se pisarían (código). | `cliente-deporte-padel-hoy` | 🟡 | ✅ NUTRI-112 |
| B15 | No hay celebración al completar el día ni la racha, aunque el sistema la prevé en «Movimiento» (código). | `cliente-hoy` | 🟡 | ✅ NUTRI-113 |
| B4 | Margen lateral de 16 en vez de 20 (`plan.tsx:435`); lo mismo en `training/[id].tsx:602`, `nutrition/[id].tsx:308`, `exercise/[id].tsx:177` y `recipe/[id].tsx:197`. | `cliente-hoy` | 🟠 | ✅ NUTRI-112 |

### Entreno — `/training/[id]` (`app/(app)/training/[id].tsx`)

| # | Hallazgo | Captura | Gravedad | Ticket |
|---|---|---|---|---|
| B16 | Un 500 o un fallo de red sale como «No encontramos este entreno», sin reintentar (`training/[id].tsx:169` `.catch(() => null)` y `:392-395`). | `cliente-estado-error-entreno` | 🔴 | ✅ NUTRI-112 |
| B18 | El título es siempre «Entreno de hoy» (`training/[id].tsx:387`, `i18n/es.ts:587`), también al abrir una sesión de otro día desde un mensaje (`features/messages/messages.ts:59`). | `cliente-deporte-gimnasio-sesion` (domingo, sesión del lunes) | 🟠 | ✅ 111 |
| B19 | Una sesión marcada como no hecha sigue enseñando el primer ejercicio como «Ahora», con «Cambiar» y las casillas activas: `isCurrent` solo mira `!sessionDone` (`training/[id].tsx:455`). | `cliente-entreno-omitida`, `cliente-deporte-padel-sesion` | 🟠 | ✅ NUTRI-112 |
| B20 | Una sesión completada dice «0 de 4 ejercicios hechos» con todas las casillas vacías: la pantalla se contradice (`training/[id].tsx:447-449`). | `cliente-entreno-valorar`, `cliente-deporte-trail-sesion` | 🟠 | ✅ NUTRI-112 |
| B21 | El pie fijo (aviso de completado y «Desmarcar») ocupa casi un 25 % del alto y tapa contenido: el aviso «Los ejercicios… fijados» sale cortado y «¿Cómo ha ido?» queda bajo toda la lista, sin que se vea sin hacer scroll (`training/[id].tsx:500-580`). | `cliente-entreno-valorar` | 🟠 | ✅ 111 |
| B22 | El esfuerzo es una escala del 1 al 10 con números sueltos, y la regla dice «nunca un número solo en una escala» (`features/plan/session-feedback.tsx:59-77`). Rótulo con jerga: «Esfuerzo percibido (RPE)». | `cliente-carrera`, `cliente-deporte-trail-sesion` | 🟠 | ✅ NUTRI-112 |
| B23 | La pauta va en una línea de 15 px con las etiquetas del panel del entrenador: «RPE: 8», «RIR: 2», «75 % 1RM», «Duración (min): 4» (`training/[id].tsx:68-70,94`; las etiquetas vienen de `backend/app/serializers/prescription_serializer.rb` y de `sports.metrics`). No es lenguaje llano y la unidad va metida en la etiqueta. | `cliente-entreno-plan`, `cliente-deporte-gimnasio-sesion` | 🟠 | ✅ NUTRI-112 |
| B24 | El enlace «Cambiar» de cada fila no lleva `accessibilityLabel`: el lector dice «Cambiar, botón» siete veces sin el nombre del ejercicio (`training/[id].tsx:122`). | `cliente-entreno` | 🟠 | ✅ NUTRI-113 |
| B25 | El anillo de «pendiente» de `CheckButton` es `track` sobre blanco (unos 1,3:1, `check-button.tsx:47`), por debajo del 3:1 que piden los elementos gráficos. | `cliente-entreno-plan` | 🟠 | ✅ NUTRI-113 |
| B26 | Las etiquetas de las fichas (Duración, Intensidad, Material) van a 14 px (`Type.label`, `training/[id].tsx:607`), tamaño reservado al tab bar. Las tres fichas comparten una fila que no salta de línea, y con texto grande se cortarían (código). | `cliente-entreno` | 🟡 | ✅ NUTRI-112 |
| B27 | `Button` tiene un alto fijo de 56 (`components/ui/button.tsx:64`). «Siguiente: Rueda abdominal (intermedio)» ya llena el botón, y con texto grande se recortaría (código). | `cliente-entreno` | 🟠 | ✅ NUTRI-113 |
| B28 | Los nombres del catálogo arrastran el nivel («Curl de bíceps con mancuernas (intermedio)»), así que son largos y se repiten. | `cliente-entreno` | 🟡 | 🟡 pendiente (112): los nombres del catálogo siguen con el nivel |
| B29 | «Desmarcar entreno» no pide confirmación (`training/[id].tsx:520-526`) y puede deshacer la valoración ya guardada; «No la he hecho» sí confirma. | `cliente-carrera` | 🟡 | ✅ NUTRI-113 |
| B30 | Al completar la sesión, el aviso «Entreno completado» del pie aparece de golpe, sin `Reveal` (`training/[id].tsx:511-519`). | `cliente-carrera` | 🟡 | ✅ NUTRI-113 |
| B31 | Si fallan las alternativas, la hoja «Cambiar» dice «No hay alternativas disponibles» en vez de un error (`training/[id].tsx:350-352`, `features/plan/substitution-sheet.tsx:63-64`). | `cliente-cambiar-ejercicio` (código) | 🟠 | ✅ NUTRI-112 |
| B32 | Hoja «Cambiar»: los títulos se cortan a 2 líneas y dos alternativas parecen la misma («Curl de bíceps con…»). La elegida solo se distingue por el color del borde, sin icono ni `selected` para el lector (`substitution-sheet.tsx:72-79`). El velo es un `rgba(…, 0.35)` fijo y no el token `overlay` (`:126`). «Confirmar cambio» sale desactivado sin decir por qué. | `cliente-cambiar-ejercicio` | 🟠 | ✅ NUTRI-113 |

### Ejercicio — `/exercise/[id]` (`app/(app)/exercise/[id].tsx`)

| # | Hallazgo | Captura | Gravedad | Ticket |
|---|---|---|---|---|
| B33 | La ficha «Hoy» solo recibe series × repeticiones por parámetros (`training/[id].tsx:108-109`, `exercise/[id].tsx:67`): se pierden el peso, el descanso, RIR/RPE, la duración y el desnivel. En un ejercicio sin repeticiones, la ficha no sale. | `cliente-ejercicio` | 🟠 | ✅ NUTRI-112 |
| B34 | Las fichas de datos usan otro patrón que las del entreno: aquí `minWidth: 96` con salto de línea, allí `flex: 1`; la etiqueta va a 14 px (`exercise/[id].tsx:181-183`). Es la misma pieza resuelta de dos maneras. | `cliente-ejercicio`, `cliente-entreno` | 🟡 | ✅ NUTRI-112 |
| B35 | Los pasos van a 20 px, un tamaño que no está en `Type` (`features/plan/steps-list.tsx:28`); afecta también a la receta. | `cliente-ejercicio`, `cliente-receta` | 🟡 | ✅ NUTRI-112 |
| B36 | Un error de la API sale como «No encontramos este ejercicio», sin reintentar (`exercise/[id].tsx:52,119-122`). | `cliente-ejercicio` (código) | 🟠 | ✅ NUTRI-112 |
| B37 | Después de «Cambiar», la pantalla vuelve atrás sin avisar de que el cambio se ha hecho (`exercise/[id].tsx:102-103`); la receta hace lo mismo (`recipe/[id].tsx:102-103`). | `cliente-ejercicio` (código) | 🟡 | ✅ NUTRI-113 |

### Comidas — `/nutrition/[id]` (`app/(app)/nutrition/[id].tsx`)

| # | Hallazgo | Captura | Gravedad | Ticket |
|---|---|---|---|---|
| B38 | Un 500 o un fallo de red sale como «No encontramos este plan de comidas», sin reintentar (`nutrition/[id].tsx:62,160-163`). | `cliente-estado-error-comidas` | 🔴 | ✅ NUTRI-112 |
| B39 | La casilla de hecho va a la izquierda de la comida (`nutrition/[id].tsx:220`) y en el entreno a la derecha (`training/[id].tsx:126`): el mismo gesto en dos sitios. | `cliente-comidas`, `cliente-entreno` | 🟠 | ✅ NUTRI-112 |
| B40 | En una fila conviven la casilla, un texto que se parte («12 / gramos de proteína») y dos enlaces pegados, «Ver receta» y «Cambiar» (`nutrition/[id].tsx:219-257`). «Cambiar» no lleva el nombre de la comida en `accessibilityLabel` (`:254`). | `cliente-comidas` | 🟠 | ✅ NUTRI-113 |
| B41 | Las etiquetas de la receta (chips que no se pulsan) son iguales que los chips pulsables de motivo, y mezclan franjas de comida con dieta: «Merienda» en un desayuno (`nutrition/[id].tsx:276-281`). | `cliente-comida-plan`, `cliente-comidas` | 🟡 | ✅ NUTRI-112 |
| B42 | El título «Comida del día» no encaja: la pantalla es la semana entera con un selector de días. | `cliente-comidas-otro-dia` | 🟡 | ✅ 111 |
| B43 | Lista larga: cada comida lleva una foto de 180 px y chips, y con 4 o 5 comidas hay mucho scroll sin índice (`nutrition/[id].tsx:211-283`). Las alternativas de «Cambiar comida» son todo el catálogo, sin filtrar por franja (`:120`). | `cliente-comida-plan` | 🟡 | 🟡 pendiente (112): la lista de comidas sigue sin índice ni filtro por franja |
| B44 | El selector de días usa `accessibilityRole="button"` con `selected` en vez de pestañas, y las iniciales van a 14 px (`features/nutrition/day-selector.tsx:63,97`). | `cliente-comidas` | 🟡 | ✅ NUTRI-113 |

### Receta — `/recipe/[id]` (`app/(app)/recipe/[id].tsx`)

| # | Hallazgo | Captura | Gravedad | Ticket |
|---|---|---|---|---|
| B45 | El chip «1 ración» tiene el estilo de seleccionado (`selected`): parece un interruptor activo y solo informa (`recipe/[id].tsx:129`). | `cliente-receta` | 🟡 | ✅ NUTRI-112 |
| B46 | Los macros van en una línea de 15 px («Por ración: 260 kcal · Proteína 9 g · …», `recipe/[id].tsx:131-137`) y en Comidas en barras: la misma información presentada de dos formas. | `cliente-receta` | 🟡 | ✅ NUTRI-112 |
| B47 | Un error de la API sale como «No encontramos esta receta», sin reintentar (`recipe/[id].tsx:59,119-122`). | `cliente-receta` (código) | 🟠 | ✅ NUTRI-112 |

## Seguimiento

### Check-in — `/checkin` (`app/(app)/checkin.tsx`, `features/checkin/review-card.tsx`)

| # | Hallazgo | Captura | Gravedad | Ticket |
|---|---|---|---|---|
| C1 | Si la API falla, la pantalla se queda cargando para siempre: `load()` no tiene `try/catch` (`checkin.tsx:81-105`) y `loading` nunca pasa a `false`. Sale un spinner en blanco sin cabecera, sin mensaje y sin «Reintentar»; las capturas de error, carga y sin conexión son iguales (NUTRI-118). | `cliente-estado-error-checkin`, `cliente-estado-sin-conexion-checkin` | 🔴 | ✅ NUTRI-112 |
| C2 | El peso solo se puede ajustar de 0,1 en 0,1: en cuanto hay un peso válido, el campo se cambia por el selector −/+ (`checkin.tsx:230-260`). De 63,9 a 70 kg son 61 toques. Si se escribe «81,5», al teclear «81» el campo desaparece y se cierra el teclado. | `cliente-checkin` | 🔴 | ✅ NUTRI-113 |
| C3 | Los chips del número de entrenos miden unos 34 px de alto (`Chip`, padding 8 y línea de 14, `components/ui/chip.tsx:46-52`), por debajo de 44–48 px, y entre ellos solo hay 4 px (`checkin.tsx:479`). | `cliente-checkin-entrenos` | 🔴 | ✅ NUTRI-113 |
| C4 | La cifra del peso usa `fontSize: 48, fontWeight: '700'` sin familia (`checkin.tsx:491`): sale en la fuente del sistema y no en Barlow Condensed `metric` 72. Los signos −/+ igual (`:489`). | `cliente-checkin` | 🟠 | ✅ NUTRI-112 |
| C5 | El resultado no tiene la aparición progresiva que pide el sistema: solo `ReviewCard` usa `Reveal`. La tarjeta de ajuste (`checkin.tsx:427`) y la de «sin cambios» (`:454`) aparecen de golpe, y no hay transición entre preguntas (`:368`). | (resultado sin captura) | 🟠 | ✅ NUTRI-113 |
| C6 | El resultado no tiene salida: no hay «Ver mi plan» ni «Volver a Hoy» (`checkin.tsx:416-465`). Las cifras «2.100 → 2.200 kcal» van en `bodyStrong` (`:497`) y no en `subtitle` o `metric`. | (resultado sin captura) | 🟠 | ✅ 111 |
| C8 | La tarjeta de la revisión del entrenador va encima de la pregunta 1 (`checkin.tsx:206-208`) y la empuja a media pantalla: deja de ser una decisión por pantalla. | `cliente-checkin-revisado` | 🟡 | ✅ 111 |
| C9 | Margen de 16 (`checkin.tsx:471`) en vez de 20. Los botones −/+ llevan borde (`borderWidth: 1`, `:485`), y `surface` va sin borde ni sombra. | `cliente-checkin` | 🟡 | ✅ NUTRI-112 |
| C10 | Textos. «Tu entrenador ha ajustado el cambio» (`checkin.review.modifiedTitle`) no se entiende bien. El error de envío dice «Revisa los datos» (`checkin.error`), aunque lo normal es que falle la red. | `cliente-checkin-revisado` | 🟡 | ✅ NUTRI-112 |
| C11 | Mientras carga no hay cabecera (`checkin.tsx:175-181`); luego aparece de golpe y el contenido salta. | `cliente-estado-carga-checkin` | 🟡 | ✅ NUTRI-112 |

### Progreso — `/progress` (`app/(app)/progress.tsx`, `features/progress/*`)

| # | Hallazgo | Captura | Gravedad | Ticket |
|---|---|---|---|---|
| C12 | Un 500 sale como «no tienes datos»: las tres peticiones tragan el error (`.catch(() => null)`, `progress.tsx:91-99`) y la pantalla enseña «Aún no tienes medidas» y «Aún no tienes un objetivo con fecha» con **Crear objetivo**, sin aviso ni reintento. Así se puede acabar duplicando el objetivo (NUTRI-118). | `cliente-estado-error-progreso` | 🔴 | ✅ NUTRI-112 |
| C13 | La hoja «Registrar medida» usa `Modal animationType="slide"` (`progress.tsx:273`) e ignora *Reduce Motion*. El velo es un `rgba(12,26,18,0.35)` a mano (`:346`) y no el token `overlay`. | `cliente-progreso` (hoja sin captura) | 🔴 | ✅ NUTRI-113 |
| C14 | El texto de las barras de cumplimiento (porcentajes y «–») va en `Type.label` 14 px fuera del tab bar (`compliance.tsx:187-191`). Las barras no dicen a qué semana corresponden ni qué significa «–». | `cliente-deporte-gimnasio-progreso` | 🔴 | ✅ NUTRI-112 |
| C15 | Los chips de rango (4, 8 y 12 semanas) miden unos 34 px (`chip.tsx:46-52`). Además, el rango no cambia los bloques de cumplimiento: con «12 semanas» marcado, la tarjeta dice «21 en las últimas 8 semanas» y lista 6 filas (`compliance.tsx:157-158`). | `cliente-deporte-padel-progreso`, `cliente-progreso` | 🔴 | ✅ NUTRI-113 |
| C16 | El chip de variación («−0,2 kg desde la última medida») es `surface` sobre una tarjeta `surface`: no se ve el chip, solo un texto sangrado sin motivo. Además usa `Chip` como etiqueta que no se pulsa (`progress.tsx:192-196`). | `cliente-progreso` | 🟠 | ✅ NUTRI-112 |
| C17 | Las gráficas de línea no tienen ejes, valores, fechas ni unidades (`features/progress/line-chart.tsx:19-21`): «Adherencia», «Rendimiento» y «Energía» son solo una forma que no se puede leer. | `cliente-deporte-gimnasio-progreso` | 🟠 | ✅ NUTRI-112 |
| C20 | La cifra destacada lleva `numberOfLines={1}` (`progress.tsx:186`): con texto grande, «63,9 kg» se corta con puntos suspensivos (código). | `cliente-progreso` | 🟠 | ✅ NUTRI-113 |
| C21 | Al cargar, solo hay un spinner a pantalla completa, sin cabecera ni esqueleto (`progress.tsx:142-148`). Hay dos botones primarios verdes seguidos, «Registrar medida» y «Crear objetivo», cuando el verde debe ser la única acción. | `cliente-estado-carga-progreso`, `cliente-progreso` | 🟡 | ✅ NUTRI-112 |

### Avisos — `/notices` (`app/(app)/notices.tsx`, `features/notices/*`)

| # | Hallazgo | Captura | Gravedad | Ticket |
|---|---|---|---|---|
| C26 | «Preferencias de avisos» y «Marcar todo como leído» van apilados y a la derecha en dos filas (`notices.tsx:58-60,79-83`) y ocupan unos 130 px antes del primer aviso. El hueco `right` de `ScreenHeader` está libre. | `cliente-avisos` | 🟡 | ✅ 111 |
| C27 | Los no leídos pintan la tarjeta entera en `greenSoft` y añaden un punto verde (`notices.tsx:97,109`). `greenSoft` es el fondo de selección: si todo está sin leer, la lista parece seleccionada. Las filas no tienen chevron, y las que no llevan a ningún sitio (`noticeRoute` → `null`, `notices.ts:120-121`) parecen pulsables. | `cliente-avisos` | 🟡 | ✅ NUTRI-112 |
| C28 | El error es un texto alineado a la izquierda, sin icono y con un botón terciario (`notices.tsx:65-70`; igual en preferencias, `:60-70`), y en Mensajes va centrado: no hay un componente común. | `cliente-estado-error-avisos` | 🟡 | ✅ NUTRI-112 |
| C29 | «Marcar todo como leído» y cada interruptor de preferencias guardan sin ninguna confirmación. Si falla, «marcar todo» lo ignora en silencio (`notices.tsx:52`). | `cliente-avisos` | 🟡 | ✅ NUTRI-113 |

### Preferencias de avisos — `/notification-preferences` (`app/(app)/notification-preferences.tsx`)

| # | Hallazgo | Captura | Gravedad | Ticket |
|---|---|---|---|---|
| C22 | En la web, los `Switch` miden unos 20 px de alto y la fila no se puede pulsar entera (`notification-preferences.tsx:83-90`). | `cliente-avisos-preferencias` | 🔴 | ✅ NUTRI-113 |
| A50 | Apagado, el interruptor apenas se distingue: la pista `border` sobre `surface` da 1,1:1 (`notification-preferences.tsx:88`). Encendido, la bola sale verde azulado, el color por defecto de React Native web, porque falta `thumbColor`. | `cliente-avisos-preferencias` | 🟠 | ✅ NUTRI-113 |
| A51 | Sin historial, el «atrás» lleva a Avisos (`fallback="/(app)/notices"`) aunque la entrada principal es Perfil. | `cliente-avisos-preferencias` | 🟡 | ✅ 111 |
| A52 | Las filas de los interruptores no tienen alto mínimo (`switchRow`, `:109`) y pulsar la etiqueta no cambia el interruptor. El error de guardar sale arriba de la lista (`:74-78`), fuera de la vista si se cambia un aviso de abajo. | `cliente-avisos-preferencias` | 🟡 | ✅ NUTRI-113 |
| A53 | Seis tarjetas casi iguales con «En la app / Por correo»: debería ser una lista de ajustes, una fila por aviso con los dos canales. | `cliente-avisos-preferencias` | 🟡 | ✅ NUTRI-112 |

### Mensajes — `/messages` (`features/messages/messages-screen.tsx`, `use-thread.ts`)

| # | Hallazgo | Captura | Gravedad | Ticket |
|---|---|---|---|---|
| C30 | El enlace de un mensaje al día del plan tiene `minHeight: TouchTarget - 8` = 40 px (`messages-screen.tsx:257`). | `cliente-mensajes` (mensaje con enlace) | 🔴 | ✅ NUTRI-113 |
| C31 | Si falla la carga, el compositor sigue activo y se puede enviar sin haber cargado el hilo (`showComposer` incluye `'error'`, `messages-screen.tsx:157`). | `cliente-estado-error-mensajes` | 🟠 | ✅ NUTRI-112 |
| C32 | Si la API no contesta, el spinner se queda para siempre (T9), sin esqueleto de burbujas. | `cliente-estado-carga-mensajes` | 🟠 | ✅ NUTRI-112 |
| C33 | Ancho máximo de 640 en el contenido y el compositor (`messages-screen.tsx:238,268`) en vez de `AppMaxWidth` 560. La burbuja es un estilo suelto (radio 20, padding 16, `:252`) que no está en el sistema. | `cliente-mensajes` | 🟡 | ✅ NUTRI-112 |
| C34 | En la web, el compositor multilínea no deja enviar con el teclado: Enter mete un salto de línea y no hay `onSubmitEditing` (`messages-screen.tsx:192-200`) (código). | `cliente-mensajes` | 🟡 | ✅ NUTRI-113 |

## Perfil y ajustes

### Perfil — `/profile` (`app/(app)/profile.tsx`)

| # | Hallazgo | Captura | Gravedad | Ticket |
|---|---|---|---|---|
| A32 | El grupo «Entrenamiento» solo contiene «Tu entrenador» (`profile.tsx:46`, `i18n/es.ts:407`) y suena a «mi plan de entreno». «Privacidad y datos», con el borrado de la cuenta, está escondido dentro de «Aviso legal y privacidad», y esa pantalla se titula solo «Aviso legal» (`es.ts:364` frente a `:398`). Falta un grupo «Tu entrenador · Mensajes · Avisos» (ver A6). | `cliente-perfil` | 🟠 | ✅ 111 |
| A33 | El chip del plan («Gratis») no se ve: el `Chip` neutro es `surface` sobre la tarjeta `surface` (`profile.tsx:78`, `chip.tsx:19`). | `cliente-perfil` | 🟡 | ✅ NUTRI-112 |
| A34 | `borderRadius: 16` a mano en la tarjeta y en las listas (`profile.tsx:124,129`); las tarjetas son `Radius.lg` (20). | `cliente-perfil` | 🟡 | ✅ NUTRI-112 |
| A35 | «Cerrar sesión» va en `danger` sobre `surface`: 4,21:1, por debajo del 4,5:1 del cuerpo de 17 px (`profile.tsx:102-103`). Se ejecuta sin confirmar y sin respuesta visible (`:30-33`). | `cliente-perfil` | 🟠 | ✅ NUTRI-113 |
| A36 | El título «Perfil» y los títulos de grupo no llevan `accessibilityRole="header"` (`profile.tsx:72,86`): con lector de pantalla no se puede saltar de sección en sección. | `cliente-perfil` | 🟡 | ✅ NUTRI-113 |
| A37 | Perfil no enseña el deporte en ningún sitio: los perfiles de pádel, trail y gimnasio solo se distinguen por el nombre. | `cliente-deporte-padel-perfil`, `cliente-deporte-gimnasio-perfil` | 🟡 | ✅ NUTRI-112 |

### Editar perfil — `/edit-profile` (`features/onboarding/edit-profile-screen.tsx`)

| # | Hallazgo | Captura | Gravedad | Ticket |
|---|---|---|---|---|
| A38 | Al salir con cambios sin guardar se pierden sin avisar: el borrador se descarta en cada `useFocusEffect` (`edit-profile-screen.tsx:85-93`). Horario de comidas hace lo mismo (`meal-times.tsx:57-64`). | `cliente-dieta` | 🟠 | ✅ NUTRI-113 |
| A39 | El error es un texto de ayuda de 15 px y un botón primario a todo el ancho (`edit-profile-screen.tsx:226-232`). Es otro diseño distinto de los de Lesiones, Objetivo, Horario, Tu entrenador y Preferencias. | `cliente-estado-error-editar-perfil` | 🟠 | ✅ NUTRI-112 |
| A40 | Algunos iconos del selector de deportes no representan su deporte: Boxeo es una mano, Running una persona andando y Trail una señal. «Buscar deporte» no tiene texto de ejemplo ni icono. | `cliente-deporte`, `cliente-deporte-general` | 🟡 | 🟡 pendiente (112): iconos del selector de deportes sin cambiar |
| A11 | Un `TextButton` dentro de una columna queda centrado (`text-button.tsx:36`) mientras las etiquetas de alrededor van a la izquierda: pasa con «Cambiar deporte» (`edit-profile-screen.tsx:274`) y con «Desvincularme» y «Cancelar». | `cliente-editar-perfil`, `cliente-entrenador` | 🟡 | ✅ NUTRI-112 |
| A10 | `OptionGroup` marca la opción elegida solo con el color (`greenSoftStrong` frente a blanco o `surface`, `option-group.tsx:36`), sin icono ni borde, y no responde al pulsar porque no tiene estilo `pressed`. | `cliente-editar-perfil`, `cliente-objetivo` | 🟠 | ✅ NUTRI-113 |

### Lesiones — `/injuries` (`app/(app)/injuries.tsx`)

| # | Hallazgo | Captura | Gravedad | Ticket |
|---|---|---|---|---|
| A41 | «Eliminar» borra la lesión al momento, sin confirmar. Es un `Pressable` sin `accessibilityRole`, sin `accessibilityLabel` con la zona y con un área táctil del tamaño del texto (menos de 44 px), en `danger` sobre `surface` (4,21:1) (`injuries.tsx:129-135,162`). | `cliente-lesiones` | 🔴 | ✅ NUTRI-113 |
| A42 | El aviso de «plan actualizado» aparece sin `Reveal` ni región viva y con colores fijos `Brand.*` en vez de `useColors` (`injuries.tsx:107-111,164-165`). El error de guardar no se anuncia (`:143`). | `cliente-lesiones` | 🟡 | ✅ NUTRI-113 |
| A43 | Espaciados fuera de la rejilla: padding 24, 20, 18 y 14, gap 12 y `paddingBottom: 40` (`injuries.tsx:153-164`). | `cliente-lesiones` | 🟡 | ✅ NUTRI-112 |

### Objetivo con fecha — `/goal` (`features/goal/goal-screen.tsx`)

| # | Hallazgo | Captura | Gravedad | Ticket |
|---|---|---|---|---|
| A44 | Al confirmar el borrado del objetivo, el botón de borrar es el primario verde (`goal-screen.tsx:308`): el verde es avanzar, no destruir, y en Privacidad la misma acción va en rojo (A55). | `cliente-objetivo` | 🟠 | ✅ NUTRI-112 |
| A45 | A una clienta de gimnasio o pádel se le ofrecen 5 km, 10 km, media maratón y maratón: solo cambia el orden (`goal-screen.tsx:20-32`). Las pruebas de correr no deberían salir fuera de running y trail. | `cliente-objetivo` | 🟠 | ✅ NUTRI-112 |
| A46 | La fecha se escribe a mano en «dd/mm/aaaa» y el ejemplo `"15/06/2027"` está fijo fuera de i18n (`goal-screen.tsx:270-278`). No hay selector de fecha, lo que pone difícil el formulario a parte de las personas. | `cliente-objetivo` | 🟠 | ✅ NUTRI-113 |
| A47 | El error es un subtítulo a la izquierda con el botón centrado y sin texto de ayuda (`goal-screen.tsx:199-206`): se ve desalineado. Los errores de guardar o borrar no llevan `role="alert"` (`:295`). | `cliente-estado-error-objetivo` | 🟡 | ✅ NUTRI-112 |

### Horario de comidas — `/meal-times` (`app/(app)/meal-times.tsx`)

| # | Hallazgo | Captura | Gravedad | Ticket |
|---|---|---|---|---|
| A48 | Pisa los estilos de `Field` con `style` (`meal-times.tsx:143,184`) y pinta su propio error (`:145-149`) en vez de usar la prop `error`; su `accessibilityHint` sustituye al de error del componente. | `cliente-horario-comidas` | 🟡 | ✅ NUTRI-112 |
| A49 | Las horas se escriben como texto «HH:MM» (`meal-times.tsx:131-141`), sin selector de hora. | `cliente-horario-comidas` | 🟡 | ✅ NUTRI-113 |

### Aviso legal — `/legal` (`app/(app)/legal.tsx`)

| # | Hallazgo | Captura | Gravedad | Ticket |
|---|---|---|---|---|
| A54 | «Privacidad y datos» es un botón terciario suelto (`legal.tsx:38`) y no una fila de ajustes como en Perfil. «Términos» y «Política» no avisan de que se abren fuera de la app. | `cliente-aviso-legal` | 🟡 | ✅ NUTRI-112 |

### Privacidad y datos — `/privacy` (`app/(app)/privacy.tsx`)

| # | Hallazgo | Captura | Gravedad | Ticket |
|---|---|---|---|---|
| A55 | Hay tres maneras de confirmar algo destructivo. Borrar la cuenta: `danger` con un `Button` terciario (`privacy.tsx:100-108`). Desvincularse del entrenador: secundario tinta con un `TextButton` (`coach-card.tsx:66-72`). Borrar el objetivo: primario verde con un terciario (`goal-screen.tsx:308-314`). La variante `danger` no está documentada en el sistema. | `cliente-eliminar-cuenta`, `cliente-entrenador-desvincular` | 🟠 | ✅ NUTRI-112 |
| A56 | «Esta acción no se puede deshacer…» va en `danger` sobre `surface` a 15 px (4,21:1, por debajo de AA, `privacy.tsx:86`). «Cancelar», terciario sobre la tarjeta `surface`, pierde la píldora y parece texto (`:108`). | `cliente-eliminar-cuenta` | 🟠 | ✅ NUTRI-113 |
| A57 | Jerga: «Obtén una copia en JSON…» (`i18n/es.ts:381`). Los títulos de tarjeta van en `bodyStrong` (`privacy.tsx:122`) y en Lesiones y Editar perfil en `subtitle`. | `cliente-privacidad-datos` | 🟡 | ✅ NUTRI-112 |

### Tu entrenador — `/coach` (`features/coach/coach-screen.tsx`, `coach-card.tsx`, `code-form.tsx`)

| # | Hallazgo | Captura | Gravedad | Ticket |
|---|---|---|---|---|
| A58 | El campo del código no se ve: el `Field` va dentro de una `Card` `surface` sin `onSurface` (`code-form.tsx:79-93`) y queda gris sobre gris, así que el texto de ejemplo parece ya escrito. Es la acción principal de la pantalla. | `cliente-entrenador-codigo` | 🔴 | ✅ NUTRI-112 |
| A59 | Con entrenador, la tarjeta solo ofrece «Desvincularme» (`coach-card.tsx:30-78`): no hay acción para escribirle (ir a Mensajes). | `cliente-entrenador` | 🟠 | ✅ 111 |
| A60 | Valores fuera de tokens: padding 20 y 40, `maxWidth: 640` (más que `AppMaxWidth`) y padding 14 en el aviso (`coach-screen.tsx:159-170`). | `cliente-entrenador` | 🟡 | ✅ NUTRI-112 |

## Multideporte

Clientas de la demo de NUTRI-115 (gimnasio, pádel y trail), domingo 2026-12-20,
día de descanso para las tres. El check-in de trail es correcto y genérico: no
habla de km ni de ritmo (`cliente-deporte-trail-checkin`).

| # | Hallazgo | Captura | Gravedad | Ticket |
|---|---|---|---|---|
| B48 | El objetivo con fecha ofrece pruebas de correr a todos los deportes (A45; `i18n/es.ts:221-225`). El texto vacío de Progreso habla de «una prueba» a quien hace gimnasio o pádel (`es.ts:219`). | `cliente-deporte-gimnasio-progreso`, `cliente-deporte-padel-progreso` | 🔴 | ✅ NUTRI-112 |
| B49 | Gimnasio: la sesión enseña series × repeticiones, descanso y RIR, pero no el peso. Si lo hubiera, saldría como «Peso (kg): 60» al final de la línea de 15 px (`training/[id].tsx:68-70`), y no junto a «4 × 5-6». | `cliente-deporte-gimnasio-sesion` | 🟠 | ✅ NUTRI-112 |
| B50 | Trail: los datos clave (105 min y 400 m de desnivel) van enterrados en la línea de pauta del único ejercicio. Las fichas de la sesión solo dicen «Intensidad: Moderada»: `duration_minutes` llega nulo y no hay ficha de desnivel (`training/[id].tsx:198-208`). | `cliente-deporte-trail-sesion` | 🟠 | ✅ NUTRI-112 |
| B51 | Pádel: no hay rondas ni partido. «Series: 2 · Duración (min): 5 · RPE: 4» va en una línea aparte de «Descanso 60 s», porque sin repeticiones las series pasan a la pauta (`training/[id].tsx:72-82`). No hay ficha de duración de la sesión. | `cliente-deporte-padel-sesion` | 🟠 | ✅ NUTRI-112 |
| B52 | Se usa el vocabulario del gimnasio para todo: «Ejercicios», «0 de 1 ejercicios hechos» (falla la concordancia, `es.ts:607`) y «¿Te molesta algo? Toca Cambiar.» en una tirada de montaña o un partido. En Hoy, `workoutMeta` diría «1 ejercicio» de una tirada de 105 min (`features/hoy/hoy.ts:255-264`). | `cliente-deporte-trail-sesion`, `cliente-deporte-padel-sesion` | 🟠 | ✅ NUTRI-112 |
| B53 | La app solo traduce 4 tipos de sesión (`strength`, `run`, `run_quality`, `mobility`; `hoy.ts:47-52`) de los 18 del backend (`Sport::SESSION_TYPES`: `match`, `technique`, `long_run`, `hill_repeats`, `conditioning`…). Una sesión de pádel o trail sin nombre se llama «Entreno». | `cliente-deporte-padel-sesion` (código) | 🟠 | ✅ NUTRI-112 |
| C18 | Progreso es igual para los tres deportes: el peso es la única cifra destacada y no hay ninguna métrica propia (carga o volumen en gimnasio, partidos en pádel, desnivel u horas en trail). | `cliente-deporte-gimnasio-progreso`, `cliente-deporte-padel-progreso`, `cliente-deporte-trail-progreso` | 🟠 | 🟡 parcial NUTRI-112: Progreso muestra las sesiones hechas con el nombre del deporte junto al peso; las métricas propias de cada deporte pasan a NUTRI-119 |
| B57 | Fotos de otro deporte: corredores en las sesiones de gimnasio y de pádel, y un corredor urbano en la tirada de montaña. Ya lo llevan NUTRI-057/058. | `cliente-deporte-gimnasio-sesion`, `cliente-deporte-padel-sesion`, `cliente-deporte-trail-sesion` | 🟡 | 🟡 pendiente (112): fotos de otro deporte: lo llevan NUTRI-057/058 |

## Transversal

| # | Hallazgo | Captura | Gravedad | Ticket |
|---|---|---|---|---|
| T1 | **Movimiento y *Reduce Motion*.** Todas las animaciones de reanimated respetan `useReducedMotion` y duran entre 150 y 250 ms: `Reveal` 220, `CheckButton` 200, selector de días 180, foto 150 y el scroll animado. Solo lo ignoran las dos hojas con `Modal animationType="slide"`: `progress.tsx:273` y `substitution-sheet.tsx:53`. | `cliente-cambiar-ejercicio` | 🔴 | ✅ NUTRI-113 |
| T2 | **No hay un ayudante común de movimiento.** `Reveal` es el único componente; las duraciones (150, 180, 200 y 220) están escritas a mano y no hay tokens `Motion`. Cada sitio responde al pulsar con una opacidad distinta: 0,6 (`chip.tsx:53`, `text-button.tsx:38`), 0,7 (`notices.tsx:139`, `screen-header.tsx:59`) y 0,75 (`button.tsx:72`). | `cliente-avisos` | 🟡 | ✅ NUTRI-113 |
| T3 | **Falta la respuesta que pide el sistema.** El resultado del check-in solo aparece de forma progresiva cuando hay revisión del entrenador (C5). No hay transición entre preguntas, ni celebración de racha (`compliance.tsx:91-98`), ni transición entre pestañas (`Tabs` sin `animation`, `app/(app)/_layout.tsx:22`). Guardar preferencias o marcar avisos no confirma nada. Marcar como hecho sí responde (`CheckButton`). | `cliente-checkin` | 🟠 | ✅ NUTRI-113 |
| T4 | **Objetivos táctiles por debajo de 44 px.** El `Chip` pulsable mide unos 34 px (`chip.tsx:46-52`; se usa en check-in, progreso y la hoja «Cambiar»). También el enlace de un mensaje (40 px, C30), el `Switch` en la web (C22), «Regístrate» (A14) y «Eliminar» lesión (A41). | `cliente-checkin-entrenos` | 🔴 | ✅ NUTRI-113 |
| T5 | **Pulsables sin rol ni etiqueta.** Además de «Eliminar» lesión (A41) y los «Cambiar» (B24, B40), el velo de la hoja de cambio no tiene rol (`substitution-sheet.tsx:55`). El resto de la app pone rol y etiqueta en cada pulsable. | `cliente-cambiar-ejercicio` | 🟠 | ✅ NUTRI-113 |
| T6 | **Texto por debajo de 15 px fuera del tab bar.** `Type.label` 14 px en `compliance.tsx:187-191`, `training/[id].tsx:607`, `exercise/[id].tsx:183`, `plan/coach-tag.tsx:29`, `nutrition/day-selector.tsx:97` y `coach-web-screen.tsx:109,113`. Los globos de mensajes y avisos van a 12 px. | `cliente-deporte-gimnasio-progreso` | 🔴 | ✅ NUTRI-112 |
| T7 | **Texto grande del sistema.** Ninguna pantalla desactiva el escalado (`allowFontScaling={false}`), y eso está bien. Pero `numberOfLines={1}` corta el título de `ScreenHeader`, que ya se corta con el tamaño normal («Preferencias de avi…», `screen-header.tsx:35`), y también la cifra de progreso, las etiquetas del tab bar (`tab-bar.tsx:71`), `plan.tsx:63` y `profile.tsx:107`. `Button` tiene un alto fijo (A8). En la web no hay estilos de foco propios: todo depende del navegador (código). | `cliente-avisos-preferencias` | 🟠 | ✅ NUTRI-113 |
| A8 | `Button` usa `height: ButtonHeight` y no `minHeight` (`button.tsx:64`): con texto grande la etiqueta se recorta en todos los botones (código). | `cliente-acceso` | 🟠 | ✅ NUTRI-113 |
| A9 | Un botón desactivado y uno pulsado tienen la misma opacidad, 0,75 (`button.tsx:50`): «Siguiente», «Crear cuenta», «Añadir lesión» o «Continuar» desactivados parecen casi activos, y nada dice por qué no avanzan. | `cliente-onboarding`, `cliente-registro-consentimiento` | 🟠 | ✅ NUTRI-113 |
| T9 | **Carga, error y sin conexión.** Ninguna pantalla tiene esqueleto. Spinner a pantalla completa sin cabecera en check-in, progreso, Hoy, entreno, receta, comidas y ejercicio; spinner bajo la cabecera en avisos, preferencias y mensajes. Tienen «Reintentar» avisos, preferencias, mensajes, horario, lesiones, entrenador, invitación, editar perfil, objetivo y el selector de deportes; **no lo tienen** check-in, progreso, Hoy, entreno, receta, comidas ni ejercicio. `api/client.ts:49` no tiene tiempo límite: si la API no contesta, el spinner es eterno en toda la app. | `cliente-estado-carga-checkin`, `cliente-estado-carga-hoy` | 🟠 | ✅ NUTRI-112 |
| T10 | **Sin conexión se ve igual que un error del servidor.** No se distingue el `TypeError` de `fetch` (`api/client.ts:49`) ni se usa NetInfo; solo la invitación separa «no existe» de «red» (`join-screen.tsx:42`). Un 500 sin JSON sale como «Error de red» (`common.networkError`, `client.ts:61`): culpa a la red y no dice qué hacer. | `cliente-estado-sin-conexion-checkin` | 🟠 | ✅ NUTRI-112 |
| T11 | **El margen de pantalla de 20 no tiene token.** Casi todas las pantallas usan `Spacing.three` (16); Lesiones y Tu entrenador escriben 20 a mano y el acceso 28. `Spacing.half` (2) está fuera de la rejilla documentada y se usa en 13 ficheros. Los anchos máximos varían: 560, 640 (mensajes, Tu entrenador), 460 (acceso, no encontrada) y 480 (panel web). | `cliente-progreso`, `cliente-lesiones` | 🟠 | ✅ NUTRI-112 |
| T12 | **Valores a mano en `app/` y `features/`.** Colores: ningún hex, solo dos `rgba` de velo (C13, B32). Espaciados fuera de la rejilla: `injuries.tsx` 5, `login.tsx` 5, `auth-shell.tsx` 5, `notices.tsx` 3 y `coach-screen.tsx` 3. `fontSize` sueltos: `checkin.tsx` 2 (32, 48), `notice-bell.tsx` y `messages-button.tsx` (12), `welcome.tsx` (26) y `steps-list.tsx` (20). `borderRadius` a mano: `profile.tsx` 2. El problema no son los colores, sino la estructura: márgenes y cabeceras (A2–A4, T8, T11). | `cliente-lesiones` (código) | 🟡 | ✅ NUTRI-112 |

## Lo que falta en el sistema de diseño (propuesta para NUTRI-112)

| Pieza | Qué es | Pantallas que la piden |
|---|---|---|
| `Screen` | Contenedor con zona segura, margen 20 (token nuevo `Spacing.screen` o similar), `ScreenHeader` fijo en variante raíz (pestaña, sin «atrás») o secundaria, hueco de acción a la derecha, título en dos líneas, y carga y error que mantienen la cabecera | Todas (A2–A4, A7, C7, C19, C23, T8, T11) |
| `ErrorState` | Icono, texto que dice qué hacer y «Reintentar», con variante **sin conexión**; necesita tiempo límite en `api/client.ts` y separar la falta de red del error del servidor | Hoy, entreno, comidas, ejercicio, receta, check-in, progreso, avisos, preferencias, mensajes, lesiones, objetivo, horario, editar perfil, Tu entrenador, invitación (hoy hay seis versiones distintas) |
| `EmptyState` | Icono, título, texto y acción opcional | Avisos, mensajes, progreso |
| `Skeleton` | Tarjeta, lista y cifra destacada en carga | Hoy, entreno, comidas, check-in, progreso, avisos, mensajes |
| `SettingsSection` + `SettingRow` | Título de grupo con rol de cabecera; fila con icono, etiqueta, detalle y chevron o interruptor, de 56 px como mínimo; variante de peligro con contraste AA | Perfil, preferencias de avisos, aviso legal, Tu entrenador |
| `Switch` con tokens | `thumbColor`, pista apagada con 3:1 o más, fila entera pulsable | Preferencias de avisos |
| `InlineNotice` | Aviso éxito / información / peligro con `Reveal` y región viva | Editar perfil, horario, lesiones, Tu entrenador, formulario inicial, `AuthNotice` |
| `ConfirmBlock` + `Button` `danger` | Una sola forma de confirmar lo destructivo, con la variante documentada | Privacidad, Tu entrenador, objetivo, lesiones, desmarcar entreno, cerrar sesión |
| `Chip` en dos piezas | Pulsable con 44–48 px de alto y `Tag` estático con contraste sobre `surface` (sin el aspecto de `selected`) | Check-in, progreso, hoja «Cambiar», Perfil, comidas, receta |
| `Checkbox` | En `components/ui/`, marcado con 3:1 o más | Registro, aviso médico |
| `MetricTile` | Ficha de dato única (etiqueta de 15 px, salta de línea) | Entreno, ejercicio, métricas por deporte (peso, rondas, desnivel, duración) |
| `PrescriptionRow` | Pauta con los valores principales grandes («4 × 6 · 60 kg») y etiquetas en lenguaje llano; pide etiquetas para el deportista en `sports.metrics`, separadas de las del entrenador | Entreno, ejercicio, sesiones de pádel y trail |
| `TaskRow` | Fila de lista con la casilla siempre en el mismo lado, acción secundaria y nombre accesible | Entreno, comidas |
| `IconButton` con contador | Globo de 14 px y texto visible opcional (hoy duplicado en `MessagesButton` y `NoticeBell`) | Hoy |
| `EffortScale` | Escala de esfuerzo 1–10 con texto y barras, como `ScaleOption` | Valoración de la sesión |
| `NumberStepper` | Cifra editable y ajustable a pasos, en `metric` | Peso del check-in, hoja de medida |
| `Sheet` | Hoja inferior común con velo `overlay` y *Reduce Motion* | Registrar medida, cambiar ejercicio o comida |
| `Motion` | Tokens (`fast` 150, `base` 220, *easing*) y `useMotion`; transición de paso y celebración de racha | Check-in, formulario inicial, Hoy, racha |
| Gráfica legible | Ejes mínimos, primer y último valor, fechas y unidades; barras de cumplimiento con la semana debajo | Progreso |
| `MessageBubble` y `Composer` | Burbuja y caja de escribir como componentes | Mensajes |
| Selector de fecha y de hora | O campo con máscara | Objetivo, horario de comidas |
| `BrandMark` | Una sola marca de la app | Bienvenida, acceso, invitación |
| Token de estado «no cumplido» | Distinto de `danger` | Racha |
| Tamaño de los pasos | Rol de `Type` para instrucciones (hoy 20 px sueltos) | Ejercicio, receta |
| `Button` | `minHeight` en vez de alto fijo y un estado desactivado distinto del pulsado | Todas |
| `Field` | Estado de foco propio en la web | Todas las de formulario |
| Métricas por deporte | Qué cifra destaca cada deporte en Progreso y en la sesión | Progreso, entreno |

## Fallos funcionales (fuera de alcance)

| Fallo | Evidencia | Qué se hace |
|---|---|---|
| Un fallo de la API se muestra como «no hay datos»: Hoy ofrece **Generar mi plan** y puede sobrescribir el plan, Progreso ofrece **Crear objetivo**, el check-in carga para siempre y no hay tiempo límite | B1, C1, C12, B16, B38, T9 | **[NUTRI-118](../../tasks/NUTRI-118-app-errores-de-red-como-estado-vacio.md)**, antes de 112 |
| El peso del check-in no se puede escribir con decimales: al ser válido, el campo se cambia por el selector | C2 | ✅ Hecho en NUTRI-113 (C2) |
| Si la lesión se guarda pero falla la recarga de la lista, sale «No pudimos guardar» y al reintentar se duplica; lo mismo al borrar (`injuries.tsx:53-61,71-76`) | código | Anotado; entra en NUTRI-118 por ser el mismo patrón |
| Mensajes deja enviar con el hilo sin cargar (`messages-screen.tsx:157`) | C31 | En 112 |
| Una sesión completada cuenta «0 de N ejercicios hechos»: completar la sesión no marca sus ejercicios | B20 | Decidir en 112 si es lo esperado |
| El rango de 4/8/12 semanas no afecta a los bloques de cumplimiento | C15 | ✅ Hecho en NUTRI-113 |
| Fechas con idioma fijo: `legal.tsx:34` (`toLocaleDateString('es')`), ejemplo y formato de `goal-screen.tsx:275` y `features/goal/dates.ts`, contra la regla de i18n | código | En 112 |
| «Cerrar sesión» sin conexión deja una promesa sin capturar (`profile.tsx:30-33`); el token sí se borra y la puerta redirige | código | ✅ Hecho en NUTRI-113 junto a A35 |
| Datos de la demo y del catálogo: receta «(pre-entreno)» en día de descanso y el mismo menú para las tres clientas; etiquetas de franja que no casan («Tostada de miso» como «Merienda»); fotos de receta equivocadas | `cliente-deporte-*-hoy`, `cliente-comida-plan`, `cliente-comidas` | Datos de la demo y catálogo; las fotos, NUTRI-057/058 |
| Dos avisos «Tu entrenador ha actualizado tu plan» en el mismo minuto | `cliente-avisos` | Probablemente sale del seed de capturas; comprobar en el backend si se evitan los duplicados |

## Estados y pasos sin captura

Juzgados por el código. 111–113 deberían añadir sus capturas al resolverlos:

- **Check-in:** resultado tras enviar (ajuste, sin cambios, con revisión), pasos
  2 y 4–6 con escalas, paso digestivo opcional con el aviso clínico. Para
  capturarlos habría que enviar un check-in en la BD de desarrollo.
- **Progreso:** hoja «Registrar medida» y tarjeta de objetivo activo (ninguna
  cuenta de demo tiene objetivo).
- **Hoy:** «Tu semana ha terminado», «Tu plan empieza el…», «Faltan algunas
  comidas», «Sin plan de entrenamiento» (422) y error del PDF.
- **Avisos y mensajes:** lista vacía, sin entrenador, solo lectura y mensaje con
  enlace al plan.
- **Entreno:** «¿Cómo ha ido?» queda bajo el pie fijo en `cliente-entreno-valorar`;
  «Ver cómo» de un ejercicio de pádel o trail.
- **Comidas:** carga y hoja «Cambiar comida». **Ejercicio y receta:** carga y error.
- **Acceso:** «enlace enviado» de recuperar contraseña, nueva contraseña sin
  token, formulario inicial con error del servidor, invitación caducada,
  inexistente o ya aceptada.
- **Objetivo:** después de guardar (con aviso de viabilidad) y confirmando el borrado.
- **Carga** de Perfil, Lesiones, Objetivo, Horario, Preferencias y Tu entrenador;
  **sin conexión** de progreso, avisos y mensajes (es igual que el error, T10).
- **Movimiento** (celebración, aparición, transiciones): no se puede capturar
  quieto; se ha revisado en el código.
- **Escritorio** (ancho máximo 560): no es objetivo de esta auditoría; las
  capturas `-desktop.png` del manual siguen al día.
