# HZ-020: Marca de la organización en la app y en los emails

- **Área:** backend (+ backoffice) + mobile
- **Tipo:** funcionalidad
- **Valor:** 🟡 bajo · **Esfuerzo:** M

## Qué hace Harbiz

El profesional sube su logo y elige el color principal y el secundario, con una
vista previa de cómo verá la app su cliente. Hay un complemento de pago que
cambia también el icono, la pantalla de inicio y el email de bienvenida.
Además ofrece plantillas de marketing y una web sencilla.

## Problema para el entrenador

El entrenador vende su servicio, no la herramienta. Que su cliente vea su logo
le da valor profesional sin tener que publicar una app propia.

## Propuesta para Nutriforma

- En Ajustes de la organización (owner): logo y color de acento, con
  comprobación de contraste (AA) frente al fondo claro del sistema de diseño.
  Vista previa en el panel.
- La app del deportista con entrenador muestra en «Tu entrenador» y en Hoy el
  logo y el acento de la organización; el resto del sistema visual no cambia.
- Los emails al cliente (invitación, avisos) llevan el logo y el nombre de la
  organización.
- El PDF del plan (NUTRI-039) también lleva el logo.

## Alcance

### Dentro
- Logo (Active Storage) y color en `organizations`, API de lectura para la app,
  y uso en la app, los emails y el PDF.

### Fuera
- Icono propio y app en las stores con su marca.
- Constructor de webs y kit de marketing.

## Criterios de aceptación
- Un color sin contraste suficiente se rechaza con un mensaje claro.
- Un cliente sin entrenador sigue viendo la marca Nutriforma.

## Relación con el backlog
- Toca NUTRI-010 (sistema de diseño), NUTRI-039 (PDF) y NUTRI-059 (emails).
  Posible ventaja de un plan de pago para entrenadores (NUTRI-062).
