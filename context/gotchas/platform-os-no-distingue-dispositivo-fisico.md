# Platform.OS no distingue simulador de dispositivo físico

`Platform.OS` devuelve `'ios'` tanto en el simulador de iOS como en un iPhone
**físico** (igual `'android'` para emulador y móvil físico). No sirve para decidir
"¿puedo alcanzar el host por localhost?": el simulador sí, el dispositivo físico
no (localhost es el propio teléfono).

Señal fiable de "servido por Metro en una IP de red": `Constants.expoConfig?.hostUri`.
Cuidado: viene con el puerto de Metro (p. ej. `192.168.1.42:8081`) — hay que
parsear solo el host (`hostUri.split(':')[0]`) y forzar el puerto real del backend.

Ver `context/decisions/api-base-hosturi-over-platform.md` y `mobile/src/api/base-url.ts`.
