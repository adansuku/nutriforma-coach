# NUTRI-105: App — «atrás» vuelve a Hoy, Enter no envía el acceso y la web no tiene título

- **Área:** mobile · **Tipo de rama:** `fix`
- **Prioridad:** 🟠 media · **Depende de:** —
- **Origen:** revisión QA con Chrome (2026-12-17)

## Problema

Vistos en la web de Expo (`http://localhost:8082`, 375 px) con
`manual.cliente@nutriforma.dev`:

1. **La flecha «atrás» de las pantallas de Perfil lleva a Hoy.** Perfil → «Tu
   entrenador» → flecha atrás: se llega a `/plan` en vez de volver a `/profile`.
   Pasa igual con las demás pantallas ocultas del grupo de pestañas
   (`edit-profile`, `injuries`, `coach`, `meal-times` en
   `mobile/src/app/(app)/_layout.tsx`): son pestañas con `href: null` y el
   navegador de pestañas vuelve por defecto a la primera. El usuario pierde el
   sitio cada vez que consulta algo del perfil.
2. **Enter no envía el formulario de acceso.** En `/login`, tras escribir email y
   contraseña, pulsar Enter no hace nada; hay que pulsar «Entrar» con el ratón.
   `login.tsx` no define `onSubmitEditing` (en el teléfono, la tecla «Ir» del
   teclado tampoco envía). Lo mismo en el modo «Crear cuenta».
3. **El marcador de la contraseña parece un valor ya escrito** («••••••••» en el
   mismo tono que un texto real), tanto en acceso como en registro.
4. **La web no tiene título ni idioma**: la pestaña del navegador muestra la URL
   (`<title>` vacío) y el documento declara `<html lang="en">` con todo el
   contenido en español (los lectores de pantalla lo leen con voz inglesa).
5. **Check-in, pregunta 2:** «¿Has seguido el plan de comidas?» se responde con
   «Muy baja / Baja / Media / Alta / Total», que no concuerda con la pregunta.
6. **Una entrenadora que abre `/join/<su propio código>`** ve «Aceptar invitación»
   de su propia invitación (no se pulsó). Debería ver que es su propio código.

## Alcance

### Dentro
- Volver a la pantalla anterior desde las pantallas secundarias
  (`backBehavior="history"` en las pestañas o moverlas a un stack); comprobar
  también el gesto y el botón atrás de Android.
- `onSubmitEditing` y `returnKeyType` en acceso y registro (email → pasa a la
  contraseña; contraseña → envía).
- Marcador de contraseña con el color de marcador o sin marcador.
- Título por pantalla («Hoy · Nutriforma»…) y `lang="es"` en la exportación web.
- Respuestas del check-in que concuerden con cada pregunta (textos vía i18n).
- `/join/<código>` del propio entrenador: mensaje claro, sin botón de aceptar
  (comprobar también que la API lo rechaza).
- Tests de Jest para la navegación atrás y el envío con teclado.

### Fuera
- Los fallos de maquetación ya recogidos en NUTRI-072 (etiqueta «Check-in»
  partida, texto de calorías sobre el anillo, «kg» descolgado, ancho máximo en
  escritorio).
- Recuperación de contraseña (NUTRI-033).

## Criterios de aceptación
- Desde Perfil → Tu entrenador / Editar perfil / Lesiones / Horario de comidas,
  «atrás» vuelve a Perfil.
- Enter en el campo de contraseña inicia sesión o crea la cuenta.
- La pestaña del navegador muestra un título con «Nutriforma» y el documento
  declara `lang="es"`.
- Typecheck, lint, Jest y export web en verde; textos vía i18n (`es`).
