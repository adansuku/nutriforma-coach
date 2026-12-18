# NUTRI-104: Backoffice — pulido de detalles en staff y panel

- **Área:** backend (backoffice) · **Tipo de rama:** `fix`
- **Prioridad:** 🟡 baja · **Depende de:** —
- **Origen:** revisión QA con Chrome (2026-12-17)

## Problema

Defectos pequeños vistos al recorrer `/admin` con `admin@nutriforma.dev` (staff)
y `manual.entrenador@nutriforma.dev` (panel), a 1280 px y a 375 px:

**Staff**
1. **Ficha de organización a 375 px** (`/admin/organizations/:id`): la página
   tiene scroll horizontal (604 px de ancho) y las tablas de miembros e
   invitaciones se salen de su tarjeta, con las cabeceras pegadas
   («NOMBREEMAIL»).
2. **Decimales con punto**: Inicio («Semana 3 · 81.1 kg») y la ficha de usuario
   («81.1 kg») usan punto; el panel del entrenador y la app usan coma («81,1 kg»).
3. **La ficha de usuario no dice quién es su entrenador**: Javier Torres
   (`manual.vinculado@nutriforma.dev`) es cliente activo de Estudio Vidal Trail,
   pero su ficha muestra «No pertenece a ninguna organización». Para soporte es
   el dato que más importa.
4. **Fecha de caducidad** de la invitación en la ficha de organización:
   «24 de dic 00:05», distinta del formato del resto («24 de diciembre de 2026»).
5. **Títulos de pestaña** sin el sufijo de marca: «Buscar», «Nuevo ejercicio»,
   «Nueva receta» frente a «Usuarios · Nutriforma».
6. A 375 px, el nombre largo en la ficha de usuario se parte en dos líneas con
   las etiquetas al lado, y los botones «Nueva receta» / «Nuevo alimento» parten
   su texto en dos líneas.

**Panel del entrenador**
7. **Error de «Invitar a un miembro» fuera de la vista**: al invitar un email que
   ya es miembro, la página se recarga arriba y el mensaje («El email ya
   pertenece a un miembro de la organización») queda bajo el pliegue; parece que
   no ha pasado nada.
8. **Texto de la invitación de cliente**: dice «comparte el código o uno de los
   enlaces» cuando solo hay un enlace (`nutriforma://join/…`, el web depende de
   configuración).
9. **Avatares incoherentes**: Ajustes pinta una inicial («M», «D») y el resto del
   panel dos («MV», «DS»).

## Alcance

### Dentro
- Corregir los nueve puntos. Para el 3, mostrar en la ficha de usuario su
  relación de cliente (organización, entrenador, estado) con enlace a la
  organización.
- Para el 7, llevar el foco y el scroll al mensaje de error (o responder con
  Turbo Stream sin recargar la página).
- Un helper único para pesos y fechas en el backoffice de staff, igual que el del
  panel.
- Specs de vista o de request para los puntos 2, 3 y 7.

### Fuera
- Que el staff abra el panel de una organización (NUTRI-075).
- Rediseño de las tablas del staff.

## Criterios de aceptación
- A 375 px ninguna pantalla del staff tiene scroll horizontal de página.
- Pesos con coma decimal y fechas con el mismo formato en todo `/admin`.
- La ficha de un cliente vinculado muestra su entrenador y su organización.
- Tras un error al invitar a un miembro, el mensaje queda visible sin desplazarse.
- Tests en verde, textos vía i18n (`es`).
