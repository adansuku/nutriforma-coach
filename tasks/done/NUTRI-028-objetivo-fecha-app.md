# NUTRI-028: Objetivo con fecha en la app

- **Área:** mobile · **Tipo de rama:** `feature`
- **Prioridad:** 🟠 media · **Depende de:** NUTRI-013, NUTRI-010

## Problema

NUTRI-012/013 dan al backend objetivos con fecha (`Goal`/`Phase`, API en
`/v1/profiles/goals`), pero la app no permite crearlos ni verlos. El diseño
muestra en Progreso la tarjeta "Tu objetivo · Carrera 10K · 14 dic · Faltan 7
semanas".

## Objetivo

Que el usuario cree, vea y edite su objetivo con fecha desde la app, y entienda
en qué fase está.

## Alcance

### Dentro
- Crear objetivo paso a paso (tipo/distancia, fecha, punto de partida según
  decida NUTRI-013) con el estilo del onboarding (una pregunta por pantalla).
- Mostrar el **aviso de viabilidad** de NUTRI-013 tal cual llega del backend,
  en lenguaje llano, con las alternativas que proponga.
- Tarjeta de objetivo en Progreso (foto, fecha, semanas restantes, fase actual)
  y acceso desde Perfil para editar/borrar.
- Tests de pantalla (crear, editar, aviso de viabilidad).

### Fuera
- Cálculo de fases y viabilidad (NUTRI-013, backend).

## Criterios de aceptación
- Un usuario crea un objetivo con fecha y lo ve en Progreso con semanas restantes y fase.
- Un plazo corto muestra el aviso, nunca un plan irreal en silencio.

## Referencias
- `tasks/NUTRI-013-objetivo-fecha-fases.md`, `docs/10-decision-objetivos/`.
- Canvas de diseño: artboard **Progreso** (tarjeta de objetivo).
