// Spanish dictionary — the only locale in MVP 1. Keys are namespaced by screen
// (`hoy.*`) and shared bits (`common.*`, `meal.*`, `session.*`, `date.*`).
// See docs/04-stack/i18n.md: no abbreviations, long dates in words.
export const es = {
  'hoy.greeting': 'Hola',
  'hoy.greetingNamed': 'Hola, {name}',
  'hoy.date': '{weekday} {day} de {month}',

  'hoy.workoutTitle': 'Entreno de hoy',
  'hoy.startWorkout': 'Empezar entreno',
  'hoy.workoutDetailSoon': 'La lista de ejercicios llega con el detalle del entreno.',
  'hoy.workoutMeta': '{minutes} min · {count} ejercicios',
  'hoy.workoutMetaOne': '{minutes} min · 1 ejercicio',
  'hoy.workoutDuration': '{minutes} min',
  'hoy.restTitle': 'Hoy toca descanso',
  'hoy.restBody': 'Aprovecha para recuperar; mañana seguimos.',

  'hoy.caloriesTitle': 'Calorías',
  'hoy.caloriesValue': '{value} / {target}',
  'hoy.caloriesPlanned': 'Planificado',
  'hoy.kcal': 'kcal',

  'hoy.dayTitle': 'Tu día',
  'hoy.mealsTitle': 'Comidas de hoy',

  'hoy.checkinTitle': 'Tu check-in de la semana',
  'hoy.checkinBody': 'Cuéntanos cómo ha ido para ajustar el plan.',
  'hoy.checkinCta': 'Hacer check-in',

  'hoy.emptyTitle': 'Aún no tienes plan',
  'hoy.emptyBody': 'Genera tu primer plan de entrenamiento y nutrición a partir de tu perfil.',
  'hoy.emptyCta': 'Generar mi plan',
  'hoy.generateError': 'No pudimos generar el plan. Inténtalo de nuevo.',

  'meal.breakfast': 'Desayuno',
  'meal.lunch': 'Comida',
  'meal.dinner': 'Cena',
  'meal.snack': 'Tentempié',
  'meal.other': 'Comida del día',

  'session.strength': 'Fuerza',
  'session.run': 'Carrera',
  'session.run_quality': 'Carrera de calidad',
  'session.mobility': 'Movilidad',
  'session.other': 'Entreno',

  'date.weekday.monday': 'lunes',
  'date.weekday.tuesday': 'martes',
  'date.weekday.wednesday': 'miércoles',
  'date.weekday.thursday': 'jueves',
  'date.weekday.friday': 'viernes',
  'date.weekday.saturday': 'sábado',
  'date.weekday.sunday': 'domingo',

  'date.month.january': 'enero',
  'date.month.february': 'febrero',
  'date.month.march': 'marzo',
  'date.month.april': 'abril',
  'date.month.may': 'mayo',
  'date.month.june': 'junio',
  'date.month.july': 'julio',
  'date.month.august': 'agosto',
  'date.month.september': 'septiembre',
  'date.month.october': 'octubre',
  'date.month.november': 'noviembre',
  'date.month.december': 'diciembre',
} as const satisfies Record<string, string>;
