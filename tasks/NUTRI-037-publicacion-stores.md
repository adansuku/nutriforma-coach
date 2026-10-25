# NUTRI-037: Build y publicación en stores (EAS)

- **Área:** mobile / infraestructura · **Tipo de rama:** `chore`
- **Prioridad:** 🟡 baja-media (es el paso final para "sacar el MVP")

## Problema

La app solo corre en Expo web / simulador. Para lanzar el MVP hay que generar
builds nativos y publicarlos en App Store y Google Play. No hay configuración de
EAS Build ni de submission, ni assets de store (iconos definitivos, splash,
capturas), ni el `app.json` está listo para producción (bundle id, permisos,
versión).

## Objetivo

Tener builds de producción firmados y el camino a las stores trazado.

## Alcance

### Dentro
- Configurar **EAS Build** (`eas.json`) con perfiles dev/preview/production.
- `app.json`: bundle identifier iOS + package Android, versión, permisos
  (notificaciones), orientación, splash e icono definitivos.
- Apuntar la app a la **API de producción** (URL de NUTRI-031 / Kamal).
- EAS Submit para subir a las stores.
- Checklist de store: privacidad (NUTRI-034), disclaimers (NUTRI-035), capturas.

### Fuera
- Estrategia de pagos IAP vs Stripe web (ya decidido en `docs/04-stack`: Stripe
  web para el MVP; RevenueCat/IAP si se añade luego).

## Decisiones cerradas
- Distribución vía **EAS** (managed Expo), no bare workflow. Coherente con SDK 57.
- El MVP cobra por **web (Stripe)**, no IAP (evita comisión de stores) — ya en `docs/04-stack`.

## Criterios de aceptación
- `eas build --profile production` genera build iOS y Android.
- La app de producción apunta al backend de producción.
- Assets y metadatos de store completos.

## Dependencias
- NUTRI-031 (backend en producción con Kamal) — la app necesita una URL estable.
- NUTRI-034 y NUTRI-035 (privacidad y disclaimers) — las stores los exigen.

## Referencias
- `docs/04-stack/stack-tecnologico.md` (Expo/EAS, comisiones de stores).
- ⚠️ Leer https://docs.expo.dev/versions/v57.0.0/ (EAS) antes de configurar.
