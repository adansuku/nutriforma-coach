---
title: "Motor de entreno: qué genera y qué no"
category: training
position: 1
---

El motor crea **una semana** de entreno a partir del perfil. La lanza el deportista desde la app; después se renueva tras cada check-in.

## Deportes

- Tiene reglas propias para **Trail**, **Running** y **Fuerza** (y para perfiles sin deporte).
- Otros deportes (boxeo, pádel, Hyrox, CrossFit, ciclismo, natación, general) sin entrenador: **plan general de fuerza**.
- Otros deportes con entrenador activo: no se genera entreno; lo planifica el entrenador.

## Cómo monta la semana

- Trail y Running: rodajes suaves, alrededor de un 20 % de sesiones de calidad y hasta 2 de fuerza.
- Fuerza y plan general: todas las sesiones son de fuerza.
- Cada sesión de fuerza: hasta 5 ejercicios, repeticiones 8-10 y 90 s de descanso. Las series y el RPE salen del nivel.
- Rota variantes y grupos musculares entre sesiones.
- Solo usa ejercicios **publicados** del catálogo global, sin deporte, de General, Trail, Running o Fuerza, del nivel y material del perfil.

## Sesiones de carrera

Guardan tipo y minutos. El servidor calcula al mostrarlas el calentamiento, la parte principal, la vuelta a la calma y la zona. En la fase base de un objetivo, la calidad es tempo; en el resto, series.

## Límites

- No genera tirada larga, progresión de volumen ni descargas programadas.
- La guía de carrera no tiene en cuenta check-ins ni lesiones.
- Nunca sobrescribe un plan escrito por un entrenador.
- Todos los valores son **provisionales**, pendientes del socio experto.
