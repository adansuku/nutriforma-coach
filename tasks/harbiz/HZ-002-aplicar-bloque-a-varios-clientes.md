# HZ-002: Aplicar un bloque a varios clientes a la vez

- **Área:** backend (backoffice)
- **Tipo:** automatización
- **Valor:** 🔴 alto · **Esfuerzo:** M

## Qué hace Harbiz

Desde la librería, un entreno suelto se puede asignar a varios clientes,
elegidos por nombre o por etiqueta, pero **solo en una fecha**. Los programas
de varias semanas se asignan cliente a cliente, y lo habitual en la cuenta
revisada es **duplicar el programa para cada cliente** y renombrarlo con su
nombre.

## Problema para el entrenador

Cuando varios clientes siguen la misma pauta (grupo de la tarde, pretemporada
de un club de pádel, «full body principiante»), hay que repetir la misma
asignación una vez por cliente, o duplicar y renombrar contenido que luego no
se mantiene. Un cambio en la plantilla no llega a nadie.

## Propuesta para Nutriforma

Una acción **«Aplicar a varios clientes»** en la lista de bloques y en la
ficha de un bloque:

1. Elegir clientes por nombre, por etiqueta o segmento (HZ-003) o «todos los
   de este entrenador».
2. Misma configuración que el calendario (NUTRI-053): fecha de inicio común o
   «el lunes siguiente al fin de su plan actual» (usa HZ-001), rango, días de la
   semana y reemplazar/añadir.
3. **Vista previa por cliente** (`dry_run` de `Calendar::ApplyBlock` para cada
   uno): conflictos, avisos de dieta y **bloqueos por alérgeno**. Los clientes
   bloqueados se excluyen con su motivo y el resto se puede confirmar.
4. Al confirmar, un job crea **una operación de calendario por cliente**
   (cada una deshacible por separado) y una operación «lote» que las agrupa
   para deshacer todo el lote si hace falta.
5. Si el bloque es de dieta, opción «**Escalar a las kcal de cada cliente**»
   (usa `Blocks::ScaleBlock` sobre la copia que se aplica, sin tocar la
   plantilla; ver HZ-010).

Permisos: `assign_plans` sobre cada cliente (el owner, todos; el coach, los
suyos). Un cliente fuera de alcance no aparece.

## Alcance

### Dentro
- Selector múltiple de clientes, vista previa agrupada, confirmación en job.
- Tabla aditiva `calendar_batches` (o `batch_id` en `calendar_operations`).
- Deshacer el lote entero o un cliente.

### Fuera
- Grupos con plan compartido y feed (HZ-017).
- Mantener sincronizados los planes con la plantilla (sigue siendo una copia).

## Criterios de aceptación
- Un bloque de 4 semanas se aplica a 10 clientes en una sola confirmación.
- Un cliente con un alérgeno del bloque queda excluido y la vista previa lo
  explica; los otros 9 se aplican.
- «Deshacer lote» deja los 9 calendarios como estaban (lo completado se
  conserva, como siempre).
- Specs de servicio, job y request; e2e del flujo en el panel.

## Relación con el backlog
- Amplía NUTRI-048 y NUTRI-053 (aplicar en un cliente) y NUTRI-101 (alcance).
- Se combina con HZ-003 (etiquetas) y HZ-010 (escalar al aplicar).
