# Manual del entrenador

> **En construcción.** El panel del entrenador todavía no existe. Se está
> construyendo dentro de la épica
> [Plataforma del entrenador](../../../tasks/epics/mvp4-plataforma-entrenador.md)
> (tickets NUTRI-043 a NUTRI-061 en el [backlog](../../../tasks/README.md)). Cada
> capítulo se escribirá, con sus capturas, cuando su pantalla esté lista.

El panel del entrenador será la herramienta del profesional para preparar los planes
de entreno y de dieta de sus clientes. Se usará sobre todo en el navegador del
ordenador, y también en tablet y móvil. La visión completa está en
[Plataforma del entrenador — visión y decisiones](../../11-plataforma-entrenador/vision.md).

## Capítulos previstos

| Capítulo | Qué explicará | Estado |
|---|---|---|
| Tus clientes | Invitar a un cliente y ver su ficha, su progreso y sus check-ins. | Próximamente (ver nota) |
| Tu biblioteca | Tus ejercicios, recetas y alimentos propios, con buscador y filtros. | Próximamente |
| Bloques reutilizables | Guardar una sesión, un día de comidas, una semana o un programa para reutilizarlo. | Próximamente |
| Cómo planificar 4 semanas con bloques | Aplicar bloques al calendario del cliente en un gesto, duplicar semanas y deshacer. | Próximamente |
| Planificar la dieta | Montar los días de comidas viendo calorías y macros frente al objetivo del cliente. | Próximamente |
| Generar con IA | Crear ejercicios, recetas, sesiones o programas desde una descripción, siempre como borrador que tú revisas. | Próximamente |
| Estilo de las imágenes | Elegir el estilo con el que se generan las fotos de recetas y ejercicios. | Próximamente |
| Revisar check-ins | Ver cómo le ha ido la semana a cada cliente y ajustar su plan. | Próximamente |
| Mensajes y avisos | Hablar con tus clientes y elegir qué avisos recibes. | Próximamente |

## Nota: invitar a tus clientes antes de que exista el panel

La invitación de clientes ya funciona por dentro (NUTRI-044), pero todavía no
tiene pantalla para el entrenador: de momento solo se crea por la API
(`POST /v1/organizations/{organization_id}/clients`, ver el
[contrato de API](../../03-api/contrato-api.md) §10). La pantalla llegará con el
panel del entrenador (NUTRI-050). La invitación devuelve un **código** (8 letras
y números) y un **enlace**. Lo que conviene saber:

- La invitación caduca a los **7 días**.
- Puede ir a un email concreto (solo esa cuenta podrá aceptarla) o ser solo un
  código, que vale para quien lo tenga.
- Nutriforma aún no envía emails: tú le pasas el código o el enlace a tu cliente.
- Mientras sea tu cliente, la app **no le genera planes automáticos**: los
  preparas tú. Lo que ve el cliente está en
  [Tu entrenador](../cliente/entrenador.md).
