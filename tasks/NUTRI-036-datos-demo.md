# NUTRI-036: Usuario y datos de demo listos para enseñar

- **Área:** backend · **Tipo de rama:** `chore`
- **Prioridad:** 🔴 alta para enseñar el producto · **Depende de:** NUTRI-035 (imágenes) · **Se completa con:** NUTRI-031/032/033 y NUTRI-037

## Problema

Al arrancar la app en local o en staging, un usuario nuevo ve un plan sin
fotos, sin historial y sin progreso: la demo no refleja lo que hace el
producto. Para enseñarlo a inversores y early adopters hace falta una cuenta
con **varias semanas de uso realistas**.

## Objetivo

Un seed de demo, separado del seed de catálogo, que cree una cuenta con todo
lo que muestra el diseño: plan de la semana con fotos, comidas y ejercicios
marcados, check-ins y ajustes pasados, medidas de 8 semanas, objetivo con
fecha y racha.

## Alcance

### Dentro
- Tarea `bin/rails demo:seed` (idempotente) que crea/rehace solo la cuenta de
  demo (email y contraseña de demo documentados en `README.dev.md`), sin tocar
  ningún otro dato.
- Generar el plan con el motor real (no filas inventadas a mano) y simular
  semanas pasadas: check-ins → ajustes, medidas con tendencia creíble,
  cumplimiento marcado (cuando NUTRI-032 exista), objetivo con fecha (cuando
  NUTRI-013/037 existan) y alguna sustitución.
- Solo en `development`/`staging`; bloqueado en `production`.
- Spec que comprueba que la tarea es idempotente y que no toca otros usuarios.

### Fuera
- Datos de demo en producción.

## Criterios de aceptación
- Tras `bin/rails demo:seed`, iniciar sesión con la cuenta de demo muestra
  Hoy, Entreno, Comida, Check-in y Progreso llenos y con imágenes, como en el canvas.
- Ejecutarla dos veces deja el mismo resultado.

## Referencias
- Canvas de diseño (todas las pantallas).
- Regla de `CLAUDE.md` sobre datos de prueba en la BD de development.
