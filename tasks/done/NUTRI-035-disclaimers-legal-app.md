# NUTRI-035: Disclaimers médicos y textos legales en la app

- **Área:** mobile · **Tipo de rama:** `feature`
- **Prioridad:** 🔴 alta (**bloquea el lanzamiento**; protección legal)

## Problema

El backend ya tiene definida la línea roja clínica (`docs/06-microbiota/`): la
app es "herramienta de bienestar y educación nutricional, no dispositivo médico,
no diagnostica ni sustituye a un profesional". Pero **la app móvil no muestra ese
disclaimer en ningún sitio**, ni enlaza a términos de uso o política de privacidad.

Una app que da planes de dieta y entrenamiento sin ese aviso expone al proyecto
(responsabilidad) y a los usuarios (falsas expectativas médicas). Las stores
(App Store / Play) además exigen enlaces a privacidad/términos para aprobar.

## Objetivo

Que el usuario vea y acepte el disclaimer médico y los textos legales, y que
estén accesibles en todo momento.

## Alcance

### Dentro
- Disclaimer médico en el **onboarding** (antes de generar el primer plan) y en
  un lugar permanente (pantalla de Perfil o "Acerca de").
- Enlaces a **Términos de uso** y **Política de privacidad** (URLs configurables).
- El texto del disclaimer: el de `docs/06-microbiota/` ("no diagnostica…, no apta
  para personas con trastornos de la conducta alimentaria, consulta a un
  profesional…"), por i18n (`es` por defecto).
- Exclusión explícita en el registro/onboarding para trastornos de conducta
  alimentaria (como hace ZOE — ya documentado en `docs/06-microbiota/`).

### Fuera
- Redacción legal final de términos/privacidad (equipo/abogado; el ticket coloca los enlaces).

## Decisiones cerradas
- El disclaimer es **texto por i18n**, no hardcodeado (regla de `CLAUDE.md`).
- Aceptación del disclaimer se registra junto al consentimiento GDPR (NUTRI-034).

## Criterios de aceptación
- El disclaimer médico aparece en onboarding y es accesible después.
- Hay enlaces funcionales a términos y privacidad.
- Los textos salen por i18n en español.

## Referencias
- `docs/06-microbiota/enfoque-microbiota.md` (§ línea roja, disclaimer sugerido).
- Depende de coordinar con NUTRI-034 (consentimiento) y NUTRI-001 (onboarding, ya hecho).
