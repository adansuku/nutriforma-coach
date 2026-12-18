# HZ-008: Medidas y fotos de progreso pedidas automáticamente

- **Área:** backend (+ backoffice) + mobile
- **Tipo:** automatización + funcionalidad
- **Valor:** 🟠 medio · **Esfuerzo:** M

## Qué hace Harbiz

En la ficha del cliente hay una sección de evolución con:
- muchas métricas corporales (peso, cuello, hombros, pecho, bíceps,
  cintura…), un objetivo por métrica y métricas propias;
- **fotos de progreso**;
- un panel de progreso con tarjetas que el entrenador monta (progreso de
  peso, de volumen…);
- datos de pulseras y relojes (pasos, kcal, pulso, sueño).

Para pedir medidas y fotos, el entrenador crea una tarea «registrar evolución»
en el calendario de cada cliente, una por una o con repetición.

## Problema para el entrenador

Pedir medidas y fotos cada 2 o 4 semanas es un trabajo de calendario
repetido en cada cliente, y comparar fotos de distintas fechas obliga a
buscarlas a mano.

## Propuesta para Nutriforma

1. **Pauta de seguimiento** por organización, con excepciones por cliente:
   qué medir (peso, perímetros de la lista estándar y métricas propias) y cada
   cuánto (con el check-in, cada 2 semanas, cada 4…). La app lo pide sola en el
   check-in que toca, sin tareas manuales.
2. **Fotos de progreso** (frente, perfil, espalda) con Active Storage, privadas:
   solo las ven el cliente y su equipo según `view_client_data`. Nunca se
   mandan a la IA ni a proveedores externos.
3. **Comparador** en la ficha: dos fechas lado a lado, con las medidas de esas
   fechas.
4. **Objetivo por métrica** y gráfica con la línea del objetivo.

## Alcance

### Dentro
- Pauta por organización y por cliente; preguntas en el check-in de la app.
- Fotos: subir desde la app, borrar desde la app (GDPR: entran en la
  exportación y el borrado de NUTRI-034).
- Comparador y gráficas en la ficha del panel.

### Fuera
- Integración con relojes y pulseras (ticket aparte si interesa).
- Compartir el progreso en redes sociales.

## Criterios de aceptación
- Con la pauta «perímetros cada 4 semanas», el cliente ve las preguntas en el
  check-in de la semana 4 y no en las demás.
- Las fotos no son accesibles por URL pública ni para otra organización (404).
- Borrar la cuenta borra las fotos.

## Relación con el backlog
- Completa NUTRI-009 (medidas en la app) y la épica `mvp1-huecos` C3 (fotos de
  progreso; `measurements.photo_url` ya existe). Requiere almacenamiento de
  producción (NUTRI-031/064).
