1. Backend + backoffice (Docker)

Desde la raíz del repo:

bin/dev up -d                          # levanta Rails + Postgres + Redis en segundo plano
bin/dev exec web bin/rails db:prepare  # crea la BD y aplica migraciones (solo la primera vez)
bin/dev exec web bin/rails db:seed     # crea el admin de desarrollo y carga el catálogo base

bin/dev logs -f web muestra los logs y bin/dev down lo para todo.

┌──────────────────┬─────────────────────────────────────┐
│                  │                 URL                 │
├──────────────────┼─────────────────────────────────────┤
│ API              │ http://localhost:5002               │
├──────────────────┼─────────────────────────────────────┤
│ Backoffice (Avo) │ http://localhost:5002/admin         │
├──────────────────┼─────────────────────────────────────┤
│ Acceso al admin  │ admin@nutriforma.dev / adminpass123 │
└──────────────────┴─────────────────────────────────────┘

Postgres queda en el puerto 5433 y Redis en el 6381 del host, para no chocar con otras apps.

2. App móvil / web (Expo)

cd mobile
npm install                              # solo la primera vez
npx expo start --web --port 8081 --clear

┌──────────────────────────────────┬─────────────────────────────────────────────────────────┐
│                                  │                      Cómo abrirla                       │
├──────────────────────────────────┼─────────────────────────────────────────────────────────┤
│ Web                              │ http://localhost:8081                                   │
├──────────────────────────────────┼─────────────────────────────────────────────────────────┤
│ Móvil (dispositivo real)         │ En la misma terminal de Expo, escanea el QR con Expo Go │
├──────────────────────────────────┼─────────────────────────────────────────────────────────┤
│ Simulador iOS / emulador Android │ Pulsa i o a en la terminal de Expo                      │
└──────────────────────────────────┴─────────────────────────────────────────────────────────┘

La app se conecta sola al backend en el puerto 5002, según dónde se ejecute (mobile/src/api/base-url.ts):
- Web y simulador iOS: localhost:5002
- Emulador Android: 10.0.2.2:5002
- Dispositivo real: la IP de tu Mac en la red local, puerto 5002. El móvil y el Mac tienen que estar en la misma red.

Para apuntar a otro servidor, define EXPO_PUBLIC_API_BASE=http://… antes de expo start.

Si Metro ya estaba arrancado y cambias de rama o de código, reinícialo con --clear. Si no, puede servir código antiguo o una pantalla en blanco.