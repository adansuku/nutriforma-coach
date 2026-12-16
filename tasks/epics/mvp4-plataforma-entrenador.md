# Épica MVP4 — Plataforma del entrenador

- **Fase:** MVP 4 (adelantada a objetivo principal el 2026-12-16) · **Estado:** 🟢 activa
- **Visión y decisiones:** [`docs/11-plataforma-entrenador/vision.md`](../../docs/11-plataforma-entrenador/vision.md)

Herramienta premium para entrenadores de cualquier deporte: planificador de
entreno y de dieta con **bloques reutilizables**, IA que genera contenido y
planes, e imágenes de pago con estilo configurable. Absorbe las capacidades A–C de
la [épica MVP3](mvp3-ia.md) en lo que toca al entrenador (la D, ajuste adaptativo,
sigue esperando histórico real).

## Tickets

| Bloque | Tickets |
|---|---|
| Cimientos | 049 deportes · 043 roles/organizaciones/permisos · 044 vínculo entrenador↔cliente · 045 biblioteca privada |
| Planificador | 046 bloques de entreno · 047 bloques de dieta · 048 aplicar al calendario |
| Panel | 050 estructura y clientes · 051 editor de entreno · 052 editor de dieta · 053 calendario del cliente |
| Cliente | 054 sigue el plan del entrenador · 061 revisión de check-ins |
| Comunicación | 059 notificaciones + email · 060 mensajes |
| IA | 055 ítems · 056 bloques y programas · 057 estilos de imagen · 058 generación de imágenes |
| Transversal | 063 manual + capturas · 064 preparar despliegue · 065 demo del entrenador · 066 e2e |
| Aparcado | 062 planes para entrenadores (Stripe) |

## Claves que hacen falta (las pide la factoría cuando llega el momento)

- `ANTHROPIC_API_KEY`: uso real de 055/056. Sin ella se desarrolla y se prueba con `Ai::FakeClient`.
- `FAL_KEY` (o `OPENAI_API_KEY`): uso real de 057/058. Sin ella se usa el proveedor falso.
- SMTP (059), VPS y registro de contenedores (031/064), Stripe (036/062), EAS y stores (037/038).
