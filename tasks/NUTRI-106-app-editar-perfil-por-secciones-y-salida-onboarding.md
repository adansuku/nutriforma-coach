# NUTRI-106: App — editar el perfil sin recorrer 13 pasos y poder salir del formulario inicial

- **Área:** mobile · **Tipo de rama:** `feature`
- **Prioridad:** 🟠 media · **Depende de:** —
- **Origen:** revisión QA con Chrome (2026-12-17)

## Problema

Vistos en la web de Expo (`http://localhost:8082`, 375 px):

**Editar perfil** (`manual.cliente@nutriforma.dev`, Perfil → «Editar perfil»):
- Reutiliza el asistente inicial tal cual: **13 pasos, uno por pregunta**. Para
  añadir una alergia (paso 13) hay que pulsar «Siguiente» doce veces; «Guardar
  cambios» solo aparece al final.
- La pantalla **no tiene cabecera**: ni título «Editar perfil», ni flecha atrás,
  ni «Cancelar». La única salida sin guardar es tocar otra pestaña.
- No avisa de que cambiar el deporte, los días o el objetivo afecta al plan.

**Formulario inicial** (`manual.nuevo@nutriforma.dev`, `/onboarding`):
- **No se puede cerrar sesión.** Quien entra con la cuenta equivocada queda
  atrapado en el paso 1 (no hay barra de pestañas ni enlace de salida).
- **«Siguiente» se desactiva sin decir por qué.** En el paso 2, con edad «999»
  el botón queda gris y no aparece ningún mensaje ni el rango válido. Pasa igual
  en peso, altura, días y minutos.
- El paso 1 («¿Cómo te defines?») no explica para qué se pide el dato (cálculo
  de calorías).

## Alcance

### Dentro
- «Editar perfil» como **una pantalla con secciones** (Datos personales,
  Objetivo, Entrenamiento, Dieta y alergias) que muestra los valores actuales;
  cada sección se edita y se guarda por separado. Cabecera con título y atrás.
- Aviso breve al cambiar campos que regeneran el plan.
- En el formulario inicial: enlace «Cerrar sesión» discreto, y mensaje de
  validación bajo el campo con el rango aceptado cuando el valor no vale.
- Una frase de ayuda en la pregunta de sexo.
- Tests de Jest y capturas del manual del cliente actualizadas.

### Fuera
- Campos nuevos del perfil (NUTRI-041, NUTRI-042).
- Ampliar la lista de deportes del formulario (hoy solo Trail, Asfalto y Fuerza;
  ver NUTRI-054).
- Cambios en la API de perfil.

## Criterios de aceptación
- Añadir una alergia desde Perfil requiere como mucho tres toques y no pasa por
  preguntas sin relación.
- Se puede salir de «Editar perfil» sin guardar y se vuelve a Perfil.
- En el formulario inicial se puede cerrar sesión desde cualquier paso.
- Un valor fuera de rango muestra un mensaje que dice qué valores se aceptan.
- Typecheck, lint, Jest y export web en verde; textos vía i18n (`es`).
