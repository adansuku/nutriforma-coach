# frozen_string_literal: true

# NUTRI-027: catalog expansion data for the exercises seed (lib/tasks/catalog.rake).
# Hand-curated, provisional until the expert partner reviews it. Instructions
# are one step per line (the apps number them), keyed by the exercise name
# without its level suffix.
module Catalog
  module ExerciseData
    LEVEL_SUFFIX = /\s\((iniciación|intermedio|avanzado)\)\z/

    # Second variant of every (equipment, muscle group) strength slot: gives
    # the generator something to rotate and "Cambiar" a same-group alternative.
    STRENGTH_VARIANTS = {
      "home" => {
        "legs" => "Zancadas alternas",
        "chest" => "Flexiones diamante",
        "back" => "Remo con mochila",
        "shoulders" => "Elevaciones laterales con mochila",
        "arms" => "Extensión de tríceps con mochila",
        "core" => "Elevaciones de piernas tumbado"
      },
      "gym" => {
        "legs" => "Prensa de piernas",
        "chest" => "Press inclinado con mancuernas",
        "back" => "Jalón al pecho",
        "shoulders" => "Elevaciones laterales con mancuernas",
        "arms" => "Press francés con barra",
        "core" => "Crunch en polea"
      }
    }.freeze

    # Extra non-strength exercises: variety for cardio/mobility and an
    # alternative (same type and muscle group) for every exercise that had none.
    EXTRA = [
      { name: "Rodaje largo", type: "cardio", muscle_group: "full_body", equipment: nil, level: "intermediate", sport: "road" },
      { name: "Cuestas cortas", type: "cardio", muscle_group: "legs", equipment: nil, level: "advanced", sport: "trail" },
      { name: "Elíptica", type: "cardio", muscle_group: "legs", equipment: "gym", level: nil, sport: "general" },
      { name: "Remo en ergómetro (intervalos)", type: "cardio", muscle_group: "back", equipment: "gym", level: "intermediate", sport: "general" },
      { name: "Burpees", type: "cardio", muscle_group: "full_body", equipment: "home", level: "intermediate", sport: "general" },
      { name: "Movilidad de tobillo", type: "mobility", muscle_group: "legs", equipment: nil, level: nil, sport: "general" },
      { name: "Movilidad de columna dorsal", type: "mobility", muscle_group: "back", equipment: nil, level: nil, sport: "general" },
      { name: "Movilidad de columna dorsal en el suelo", type: "mobility", muscle_group: "back", equipment: "home", level: "beginner", sport: "general" },
      { name: "Movilidad lumbar y de core", type: "mobility", muscle_group: "core", equipment: nil, level: nil, sport: "general" },
      { name: "Respiración diafragmática y core", type: "mobility", muscle_group: "core", equipment: nil, level: "beginner", sport: "general" },
      { name: "Movilidad de cuello y hombros", type: "mobility", muscle_group: "shoulders", equipment: nil, level: "beginner", sport: "general" },
      { name: "Pádel: volea de derecha", type: "technique", muscle_group: "shoulders", equipment: nil, level: "beginner",
        sport: "padel", metrics: %w[sets reps rest_seconds] },
      { name: "Ciclismo: cadencia alta", type: "technique", muscle_group: "legs", equipment: nil, level: "beginner",
        sport: "cycling", metrics: %w[duration_minutes rpe] },
      { name: "CrossFit: dominadas estrictas", type: "technique", muscle_group: "back", equipment: "gym", level: "intermediate",
        sport: "crossfit", metrics: %w[reps rounds rest_seconds] },
      { name: "Boxeo: trabajo de pies", type: "technique", muscle_group: "legs", equipment: nil, level: "beginner",
        sport: "boxing", metrics: %w[rounds work_seconds rest_seconds] }
    ].freeze

    STEPS = {
      "Sentadilla a una pierna" => "Apóyate en una silla o pared si lo necesitas.\nBaja con control sobre una pierna, rodilla alineada con el pie.\nSube empujando con el talón. Alterna de pierna.",
      "Flexiones" => "Manos bajo los hombros, cuerpo en línea recta.\nBaja el pecho hasta casi tocar el suelo.\nEmpuja hasta estirar los brazos sin bloquear los codos.",
      "Remo invertido con toalla" => "Agarra una toalla anclada en una puerta firme y echa el cuerpo hacia atrás.\nTira llevando el pecho hacia las manos.\nBaja con control manteniendo el cuerpo recto.",
      "Press pike" => "Colócate en V invertida con las manos en el suelo.\nBaja la cabeza entre las manos doblando los codos.\nEmpuja para volver arriba.",
      "Fondos en silla" => "Apoya las manos en el borde de una silla estable.\nBaja doblando los codos hasta unos 90°.\nSube estirando los brazos.",
      "Plancha" => "Apoya antebrazos y puntas de los pies.\nMantén cuerpo recto, abdomen y glúteos apretados.\nAguanta el tiempo indicado respirando con normalidad.",
      "Sentadilla con barra" => "Barra sobre los trapecios, pies a la anchura de los hombros.\nBaja con la espalda neutra hasta que los muslos queden paralelos al suelo.\nSube empujando el suelo con todo el pie.",
      "Press banca" => "Tumbado, agarra la barra algo más ancho que los hombros.\nBaja al pecho con control.\nEmpuja hasta estirar los brazos.",
      "Remo con barra" => "Inclina el torso con la espalda recta y la barra colgando.\nTira de la barra hacia el abdomen.\nBaja con control.",
      "Press militar" => "De pie, barra a la altura de los hombros.\nEmpuja por encima de la cabeza sin arquear la espalda.\nBaja con control a los hombros.",
      "Curl de bíceps con mancuernas" => "De pie, mancuernas a los lados con las palmas al frente.\nFlexiona los codos sin balancear el cuerpo.\nBaja despacio.",
      "Rueda abdominal" => "De rodillas, agarra la rueda.\nRueda hacia delante manteniendo el abdomen firme.\nVuelve a la posición inicial sin hundir la zona lumbar.",
      "Zancadas alternas" => "De pie, da un paso largo hacia delante.\nBaja hasta que ambas rodillas formen unos 90°.\nEmpuja para volver y alterna de pierna.",
      "Flexiones diamante" => "Junta las manos formando un diamante bajo el pecho.\nBaja con los codos pegados al cuerpo.\nEmpuja hasta estirar los brazos.",
      "Remo con mochila" => "Inclina el torso con la espalda recta y una mochila cargada en las manos.\nTira de ella hacia el abdomen.\nBaja con control.",
      "Elevaciones laterales con mochila" => "De pie, sujeta la mochila con las dos manos por las asas.\nEleva los brazos a los lados hasta la altura de los hombros.\nBaja despacio.",
      "Extensión de tríceps con mochila" => "Sujeta la mochila con ambas manos detrás de la cabeza.\nEstira los brazos hacia arriba manteniendo los codos cerca de la cabeza.\nBaja con control.",
      "Elevaciones de piernas tumbado" => "Tumbado boca arriba, lumbar pegada al suelo.\nSube las piernas rectas hasta la vertical.\nBaja sin tocar el suelo.",
      "Prensa de piernas" => "Siéntate con la espalda apoyada y los pies a la anchura de los hombros.\nBaja las rodillas hacia el pecho con control.\nEmpuja sin bloquear las rodillas.",
      "Press inclinado con mancuernas" => "En un banco inclinado, mancuernas a la altura del pecho.\nEmpuja hacia arriba juntando ligeramente las mancuernas.\nBaja con control.",
      "Jalón al pecho" => "Agarra la barra ancha y siéntate con el torso ligeramente inclinado.\nTira de la barra hacia la parte alta del pecho.\nSube controlando el peso.",
      "Elevaciones laterales con mancuernas" => "De pie, mancuernas a los lados.\nEleva los brazos a los lados hasta la altura de los hombros.\nBaja despacio.",
      "Press francés con barra" => "Tumbado, barra sobre el pecho con los brazos estirados.\nFlexiona los codos llevando la barra hacia la frente.\nEstira los brazos sin mover los codos.",
      "Crunch en polea" => "De rodillas frente a la polea alta, agarra la cuerda junto a la cabeza.\nFlexiona el tronco llevando los codos hacia las rodillas.\nVuelve despacio.",

      "Carrera continua" => "Calienta 5 minutos andando o trotando suave.\nCorre a ritmo cómodo, en el que puedas hablar.\nTermina con 5 minutos de trote suave y estiramientos.",
      "Series en pista" => "Calienta 15 minutos de trote suave.\nRealiza las series a ritmo fuerte con recuperación en trote.\nEnfría 10 minutos y estira.",
      "Bicicleta estática" => "Ajusta el sillín a la altura de la cadera.\nPedalea a la cadencia y resistencia indicadas.\nFinaliza con 3 minutos a baja resistencia.",
      "Comba (jump rope)" => "Salta con los pies juntos y las muñecas haciendo el giro.\nAterriza suave sobre la punta de los pies.\nDescansa entre series según indique la sesión.",
      "Trail suave" => "Sal por terreno variado a ritmo cómodo.\nCamina las subidas fuertes y corre las llanas y bajadas.\nCuida el apoyo del pie en terreno irregular.",
      "Remo (máquina)" => "Empuja con las piernas, luego inclina el torso y tira con los brazos.\nVuelve a la posición inicial en orden inverso.\nMantén un ritmo constante.",
      "Movilidad de cadera" => "Haz círculos amplios de cadera de pie, 10 por lado.\nPasa a la postura del 90/90 sentado, alternando lados.\nMantén cada posición con respiración lenta.",
      "Movilidad de hombro" => "Haz círculos amplios con los brazos, hacia delante y hacia atrás.\nPasa una banda o palo por encima de la cabeza con los brazos rectos.\nMuévete sin dolor.",
      "Estiramientos post-entreno" => "Estira cada grupo trabajado 20-30 segundos.\nRespira lento y profundo.\nNo rebotes ni fuerces el rango.",
      "Yoga suave" => "Encadena posturas básicas (gato-vaca, perro boca abajo, niño).\nMantén cada una 5 respiraciones.\nCierra con 2 minutos de relajación.",
      "Saco: combinaciones 1-2-3" => "Colócate en guardia a distancia de golpeo.\nEncadena directo de izquierda, directo de derecha y gancho.\nRegresa siempre a guardia entre combinaciones.",
      "Sombra (shadow boxing)" => "Muévete en guardia por el espacio.\nLanza golpes al aire con buena técnica y desplazamientos.\nMantén la guardia alta.",
      "Comba de boxeador" => "Salta con ritmo ligero sobre la punta de los pies.\nAlterna pasos simples y cruzados.\nRespeta los rounds de trabajo y descanso.",
      "Pádel: bandeja y víbora" => "Colócate en la red con la pala arriba.\nGolpea de forma cortada sobre la cabeza con la bandeja y, en la víbora, con corte lateral.\nRepite las series buscando precisión.",
      "Pádel: desplazamientos laterales" => "Colócate en posición de espera con las rodillas flexionadas.\nDesplázate lateralmente con pasos cortos entre las paredes.\nVuelve al centro tras cada desplazamiento.",
      "Pádel: movilidad de muñeca y hombro" => "Haz círculos de muñeca en ambos sentidos.\nEstira el antebrazo con la palma hacia abajo y hacia arriba.\nCierra con círculos amplios de hombro.",
      "Hyrox: sled push" => "Inclínate hacia delante con los brazos extendidos sobre el trineo.\nEmpuja con pasos cortos y potentes.\nMantén la espalda neutra durante todo el recorrido.",
      "Hyrox: wall balls" => "Sostén el balón a la altura del pecho frente a la pared.\nBaja en sentadilla y sube lanzando el balón a la marca.\nRecíbelo y encadena la siguiente repetición.",
      "Hyrox: SkiErg" => "Agarra las asas por encima de la cabeza.\nTira hacia abajo flexionando caderas y rodillas.\nVuelve arriba con control manteniendo un ritmo constante.",
      "CrossFit: thrusters" => "Sostén la barra en posición frontal.\nBaja en sentadilla profunda.\nSube explosivamente y empuja la barra por encima de la cabeza en un solo movimiento.",
      "CrossFit: burpees" => "Baja al suelo con el pecho y las caderas a la vez.\nEmpuja para levantarte y salta con los brazos arriba.\nRepite con un ritmo sostenido.",
      "CrossFit: técnica de kipping" => "Cuélgate de la barra con agarre firme.\nBalancea el cuerpo adelante y atrás desde los hombros y la cadera.\nPractica el balanceo antes de sumar dominadas.",
      "Ciclismo: rodaje en zona 2" => "Pedalea a ritmo constante en zona 2 de frecuencia cardiaca.\nMantén una cadencia fluida de 85-95 rpm.\nHidrátate cada 15-20 minutos.",
      "Ciclismo: intervalos de umbral" => "Calienta 15 minutos progresivos.\nHaz los intervalos a potencia o esfuerzo de umbral con recuperación suave entre ellos.\nEnfría 10 minutos.",
      "Ciclismo: pedaleo a una pierna" => "Pedalea con una pierna mientras la otra descansa en un apoyo.\nMantén el pedaleo circular, sin golpes en el punto muerto.\nCambia de pierna según el tiempo indicado.",
      "Natación: drills de crol" => "Realiza los ejercicios técnicos indicados (patada, un brazo, atrapar).\nCéntrate en la posición del cuerpo y la entrada de la mano.\nDescansa entre series.",
      "Natación: series de 100 m" => "Calienta 200 m suaves.\nNada cada 100 m a ritmo fuerte con descanso corto.\nEnfría 100-200 m suaves.",
      "Natación: nado continuo suave" => "Nada a ritmo cómodo sin parar.\nRespira de forma regular y relajada.\nCuida la longitud de la brazada.",

      "Rodaje largo" => "Corre a ritmo suave y constante.\nHidrátate cada 20-30 minutos en rodajes largos.\nTermina caminando 5 minutos.",
      "Cuestas cortas" => "Busca una cuesta de unos 150-200 m.\nSúbela a ritmo fuerte y recupera bajando andando.\nRepite las series indicadas.",
      "Elíptica" => "Sube y mantén los pies planos en los pedales.\nMueve brazos y piernas de forma coordinada.\nAjusta la resistencia a la zona indicada.",
      "Remo en ergómetro (intervalos)" => "Alterna tramos de esfuerzo fuerte con tramos suaves.\nEmpuja con las piernas, luego tira con la espalda y los brazos.\nMantén la técnica aunque suba el ritmo.",
      "Burpees" => "Baja al suelo apoyando las manos.\nLleva los pies atrás, baja el pecho y vuelve.\nSalta con los brazos arriba.",
      "Movilidad de tobillo" => "De pie, lleva la rodilla hacia delante sin levantar el talón.\nHaz 10 repeticiones por pierna.\nAñade círculos de tobillo.",
      "Movilidad de columna dorsal" => "En cuadrupedia, pon una mano detrás de la cabeza.\nGira el torso abriendo el codo hacia el techo.\nHaz 10 repeticiones por lado.",
      "Movilidad de columna dorsal en el suelo" => "Tumbado de lado con las rodillas flexionadas.\nAbre el brazo de arriba hacia el otro lado siguiendo la mano con la mirada.\nRepite 10 veces por lado.",
      "Movilidad lumbar y de core" => "En cuadrupedia, alterna espalda curvada y espalda hundida despacio.\nHaz 10 repeticiones.\nTermina con la postura del niño 30 segundos.",
      "Respiración diafragmática y core" => "Tumbado boca arriba con las rodillas flexionadas.\nInhala por la nariz hinchando el abdomen.\nExhala despacio activando el abdomen. Repite 10 veces.",
      "Movilidad de cuello y hombros" => "Gira la cabeza a ambos lados despacio.\nInclina la oreja hacia el hombro sin levantarlo.\nHaz círculos de hombros hacia atrás.",
      "Pádel: volea de derecha" => "Colócate en la red con la pala por delante.\nGolpea la bola en el aire con un movimiento corto y firme.\nRecupera la posición tras cada golpe.",
      "Ciclismo: cadencia alta" => "Elige un desarrollo ligero.\nPedalea a más de 100 rpm sin rebotar en el sillín.\nMantén la cadera estable.",
      "CrossFit: dominadas estrictas" => "Agarra la barra algo más ancha que los hombros.\nSube hasta pasar la barbilla sin balanceo.\nBaja controlando hasta extender los brazos.",
      "Boxeo: trabajo de pies" => "Colócate en guardia con los pies a la anchura de los hombros.\nDesplázate adelante, atrás y lateralmente sin cruzar los pies.\nMantén siempre el equilibrio."
    }.freeze

    def self.steps_for(name)
      STEPS[name.sub(LEVEL_SUFFIX, "")]
    end
  end
end
