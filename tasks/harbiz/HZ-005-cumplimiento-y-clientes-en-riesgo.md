# HZ-005: Cumplimiento semanal y mensual en la lista y «clientes en riesgo»

- **Área:** backend (backoffice)
- **Tipo:** automatización + UX
- **Valor:** 🔴 alto · **Esfuerzo:** S

## Qué hace Harbiz

La lista de clientes enseña, por cliente, el **% de cumplimiento de la semana y
del mes** (con una flecha que sube o baja) y la **fecha de la última
actividad**. En el inicio hay un widget para revisar cumplimiento, ordenado de
peor a mejor. Su asistente de IA sugiere preguntar «¿quién no ha entrenado en 7
días?». El panel de negocio, de pago, promete detectar clientes en riesgo de
abandono.

## Problema para el entrenador

Los datos están, pero hay que mirarlos uno a uno y decidir qué hacer con cada
cliente. En la cuenta revisada, la mitad de los clientes activos tenían 0 % de
cumplimiento esa semana y el mes, y nada avisaba de forma activa.

## Propuesta para Nutriforma

1. **Columnas nuevas en la lista de clientes** (`/admin/panel/clients`):
   cumplimiento de 7 y 30 días (sesiones hechas entre programadas, y comidas si
   las marca), tendencia frente al periodo anterior, última actividad (sesión,
   comida, check-in o mensaje) y fin del plan (HZ-001). Se ordena por cualquiera.
2. **Segmento «En riesgo»** calculado (`Clients::RiskQuery`, PORO de reglas
   provisionales): cumplimiento de 14 días < 50 %, o caída > 30 puntos, o sin
   check-in en 14 días, o plan acabado. Sale como filtro rápido y en Inicio.
3. **Acciones en lote** sobre el segmento: enviar un mensaje de plantilla
   (HZ-009), poner una etiqueta (HZ-003), abrir el calendario.
4. Un aviso semanal al entrenador (lunes) con sus clientes en riesgo, dentro
   del resumen por email que ya existe (`CoachDailyDigestJob`).

## Alcance

### Dentro
- Query de cumplimiento reutilizable (la ficha y la app ya calculan algo
  parecido en NUTRI-025: unificar).
- Columnas, orden y filtro en la lista; tarjeta en Inicio.
- Umbrales **provisionales**, anotados en `AUTOPILOT.md`.

### Fuera
- Predicción con modelos estadísticos o IA (más adelante, con histórico real).

## Criterios de aceptación
- La lista de un entrenador con 30 clientes carga en < 300 ms con las columnas
  nuevas (sin N+1; query agregada).
- Un cliente que no marca nada en 14 días aparece en «En riesgo» con el motivo.
- El asistente ve el segmento solo con sus clientes asignados.

## Relación con el backlog
- Reutiliza NUTRI-024/025 (hecho y cumplimiento), NUTRI-059 (inactivo y
  resumen diario) y NUTRI-073 (lista de clientes).
