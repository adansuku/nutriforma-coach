# Resolución de la API base por hostUri, no por Platform.OS

**Date**: 2026-07-21

## Decision
Para resolver la URL del backend en dev, la señal principal en nativo es el
`hostUri` de Expo (la IP de Metro), no `Platform.OS`. Orden: `EXPO_PUBLIC_API_BASE`
→ web=localhost → android-emu=`10.0.2.2` → `hostUri` (deriva IP LAN, puerto 5002)
→ fallback localhost.

## Discarded alternative
Detección pura por `Platform.OS`: web/iOS→localhost, android→`10.0.2.2`. Descartada
porque un **iPhone físico también reporta `platform === 'ios'`**, así que la regla
por-plataforma habría enviado el dispositivo físico a `localhost` (su propio
teléfono), incumpliendo el criterio "la app conecta desde un móvil físico".

## Why
`Platform.OS` no distingue simulador de dispositivo físico. El `hostUri` sí es
señal fiable de "estoy servido por Metro en una IP de red": si existe, se usa esa
IP para ambos; si no (simulador iOS), se cae a localhost. El emulador Android es
la excepción (siempre `10.0.2.2`, nunca la IP LAN).

## Accepted cost
La lógica no es un simple switch por plataforma: hay que parsear el `hostUri`
(quitar el puerto de Metro, forzar 5002) y razonar sobre "con/sin hostUri". Se
mitiga extrayendo `resolveApiBase()` como función pura con test unitario.
