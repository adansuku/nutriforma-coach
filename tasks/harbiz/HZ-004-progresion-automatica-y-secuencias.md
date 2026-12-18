# HZ-004: Progresión automática entre semanas y secuencias de bloques

- **Área:** backend (backoffice)
- **Tipo:** automatización
- **Valor:** 🔴 alto · **Esfuerzo:** M

## Qué hace Harbiz

Los programas se construyen día a día. Las plantillas de programa vienen en
**versiones separadas de 4, 6 y 8 semanas**, y en la cuenta revisada los
entrenos llevan un número de programa en el nombre («Programa 16», «Programa
17»…): cada mesociclo nuevo es una copia editada a mano del anterior. No hay
progresión de cargas ni descargas automáticas.

## Problema para el entrenador

Para pasar de un mesociclo al siguiente hay que duplicar, renombrar y editar
series, repeticiones o cargas a mano, ejercicio por ejercicio. Si el programa
dura 8 semanas en vez de 4, se hace otra copia entera.

## Propuesta para Nutriforma

1. **Reglas de progresión** en el editor de programa (NUTRI-051), al usar
   «Repetir ×N»: en vez de copiar la semana igual, aplicar una regla por
   semana:
   - +X % de carga o +N repeticiones o +1 serie por semana (con topes);
   - **descarga** cada K semanas (−30–40 % de volumen, provisional);
   - por deporte, sobre las métricas de `sports` (p. ej. +5 % de distancia en
     trail, +1 ronda en boxeo).
   Las semanas generadas son bloques nuevos en borrador y se ven y editan
   antes de guardar. Los valores por defecto son **provisionales, pendientes
   del socio experto**.
2. **Secuencias de bloques** (`block_sequences`): «Fase 1 → Fase 2 → Fase 3»
   como un programa largo, o como una cadena que HZ-001 usa para proponer el
   siguiente bloque cuando el plan se acaba.
3. **Ajuste por cliente al continuar:** al aplicar la fase siguiente, se pueden
   tener en cuenta su adherencia y su RPE de las últimas semanas (NUTRI-054):
   si la adherencia es baja o el RPE alto, se propone repetir la fase o una
   descarga (solo propuesta, decide el entrenador).

## Alcance

### Dentro
- PORO puro `Blocks::Progression` (sin Rails) con specs exhaustivas.
- UI en el editor de programa: «Repetir ×N con progresión» y vista previa.
- Secuencias simples de bloques y su uso desde HZ-001.

### Fuera
- Periodización automática completa por objetivo y fecha de competición
  (relacionado con NUTRI-013 y NUTRI-042).
- Cambiar los bloques ya aplicados a clientes.

## Criterios de aceptación
- Una semana de fuerza con «+2,5 % de carga por semana, descarga en la 4.ª»
  genera 8 semanas en las que las cargas suben y bajan en la semana 4 y la 8.
- Nada se guarda hasta pulsar «Guardar»; todo nace en borrador.
- Specs del PORO para cada tipo de métrica y para los topes.

## Relación con el backlog
- Amplía NUTRI-046/051 (programas, «Repetir ×N») y NUTRI-056 (la IA puede
  proponer la regla).
- Lo usa HZ-001 (siguiente bloque de la secuencia).
