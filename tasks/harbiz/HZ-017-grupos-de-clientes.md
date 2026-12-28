# HZ-017: Grupos de clientes con plan compartido

- **Área:** backend (+ backoffice) + mobile
- **Tipo:** funcionalidad
- **Valor:** 🟠 medio · **Esfuerzo:** L

## Qué hace Harbiz

Tiene «comunidades»: grupos de clientes y profesionales con un muro de
publicaciones (vídeos, textos, comentarios y reacciones), una lista de
miembros y avisos, y la posibilidad de compartir entrenos con un **ranking por
resultados**. Los programas se pueden asignar también a un grupo.

## Problema para el entrenador

Un entrenador de pádel, de un box o de grupos reducidos de gimnasio programa
la misma sesión para 6–12 personas. Sin grupos, la asigna y la comenta cliente
a cliente.

## Propuesta para Nutriforma

1. **Grupos** por organización (`client_groups`, miembros = vínculos activos).
   Un cliente puede estar en varios.
2. **Plan del grupo:** un calendario del grupo en el que se aplican bloques
   como en el de un cliente. Lo aplicado se copia al calendario de cada miembro
   (con la vista previa por miembro de HZ-002: los alérgenos bloquean a ese
   miembro, no al grupo). Un miembro nuevo recibe lo que queda desde su fecha
   de entrada.
3. **Conversación del grupo:** un hilo en el que escribe el entrenador y
   contestan los miembros, con la misma moderación que NUTRI-060.
4. Más adelante, una tabla de resultados opcional para sesiones con una métrica
   comparable (tiempo, rondas, carga), con consentimiento de cada miembro para
   aparecer.

## Alcance

### Dentro
- Grupos, plan del grupo propagado a los miembros y conversación.
- Permisos: el owner y el coach crean grupos; el asistente lee.

### Fuera
- Ranking (segunda fase, con consentimiento explícito y privacidad revisada).
- Reservas de plazas en clases (HZ-018).

## Criterios de aceptación
- Aplicar una semana al grupo de 8 personas deja la semana en los 8
  calendarios, y deshacer en el grupo la quita de los 8.
- Un miembro que sale del grupo conserva lo que ya se le aplicó.

## Relación con el backlog
- Generaliza HZ-002. Usa NUTRI-048/053 (calendario) y NUTRI-060 (mensajes).
