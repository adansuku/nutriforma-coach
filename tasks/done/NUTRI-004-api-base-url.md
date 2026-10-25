# NUTRI-004: API base URL configurable (dispositivo real)

- **Área:** mobile · **Tipo de rama:** `fix`
- **Prioridad:** 🔴 alta (bloquea probar en móvil físico)

## Problema

En `mobile/src/api/client.ts`:

```ts
const DEFAULT_BASE =
  Platform.OS === 'web' ? 'http://localhost:5002' : 'http://localhost:5002';
```

Las dos ramas del ternario devuelven **exactamente lo mismo**. El propio
comentario lo reconoce: *"a real device would need the machine's LAN IP
(configured later via app config/env)"*.

Consecuencia: en un dispositivo físico `localhost` es el propio teléfono, así
que **la app no puede hablar con el backend**. Solo funciona en web y simulador.

## Objetivo

Que la app apunte al backend correcto en web, simulador Android/iOS y
dispositivo físico, sin editar código a mano.

## Alcance

### Dentro
- Resolver la base URL en este orden: `EXPO_PUBLIC_API_BASE` (si está) →
  detección por plataforma → default.
- Android emulador necesita `10.0.2.2` en lugar de `localhost`.
- Dispositivo físico: derivar la IP LAN del host de Expo (se puede sacar de
  `expo-constants`, del `hostUri` del manifest) en desarrollo.
- Eliminar el ternario muerto y dejar el criterio explícito y comentado.
- Documentar en `mobile/README.md` cómo apuntar a otro backend.
- Test del resolutor (encaja con NUTRI-003).

### Fuera
- URLs de staging/producción reales — llegan con NUTRI-031 (Kamal).

## Criterios de aceptación
- La app conecta desde: Expo web, simulador iOS, emulador Android y móvil físico
  en la misma red, sin tocar código.
- `EXPO_PUBLIC_API_BASE` sigue teniendo prioridad sobre todo lo demás.
- No queda ninguna rama muerta en la resolución de la URL.

## Referencias
- `mobile/src/api/client.ts:6-10`
