# frozen_string_literal: true

# NUTRI-027: catalog expansion data for the recipes seed (lib/tasks/catalog.rake).
# Hand-curated, provisional until the expert partner reviews it. Instructions
# are one step per line (the apps number them).
module Catalog
  module RecipeData
    # Meal slots (Meal::TYPES) of the recipes defined inline in catalog.rake.
    # A recipe with no slot tag fits any slot, so every seeded recipe gets one
    # for the generator to choose by slot.
    SLOTS = {
      "Yogur con frutos rojos y almendras" => %w[breakfast snack],
      "Kéfir con avena y plátano" => %w[breakfast],
      "Tostada de aguacate y huevo" => %w[breakfast],
      "Tortilla de espinacas" => %w[breakfast dinner],
      "Porridge de avena con miel y nueces" => %w[breakfast],
      "Bol de requesón con manzana y canela" => %w[breakfast snack],
      "Pollo con arroz y brócoli" => %w[lunch dinner],
      "Salmón al horno con boniato" => %w[lunch dinner],
      "Lentejas estofadas con verduras" => %w[lunch dinner],
      "Garbanzos con espinacas y comino" => %w[lunch dinner],
      "Pasta integral con atún y tomate" => %w[lunch dinner],
      "Merluza con patata y verduras" => %w[lunch dinner],
      "Tofu salteado con quinoa y verduras" => %w[lunch dinner],
      "Ternera con puré de patata" => %w[lunch dinner],
      "Gambas al ajillo con arroz" => %w[lunch dinner],
      "Pavo al horno con boniato y espinacas" => %w[lunch dinner],
      "Tempeh salteado con arroz integral" => %w[lunch dinner],
      "Alubias blancas con verduras" => %w[lunch dinner],
      "Kimchi con arroz y huevo" => %w[lunch dinner],
      "Bol de quinoa con aguacate y huevo" => %w[lunch dinner],
      "Puñado de almendras y arándanos" => %w[snack],
      "Yogur con miel y nueces" => %w[breakfast snack],
      "Manzana con almendras" => %w[snack],
      "Kombucha con fresas" => %w[snack],
      "Requesón con miel y nueces" => %w[snack],
      "Chucrut con queso fresco" => %w[snack],
      "Tostada de miso y aguacate" => %w[snack],
      "Batido de plátano y avena" => %w[breakfast snack]
    }.freeze

    # Recipes added by NUTRI-027. Macros are computed from the ingredients
    # (Nutrition::RecipeMacros), so they always add up.
    # name, tags (diet + meal slot + microbiota), [[food, grams], ...]
    NEW = [
      # Breakfast
      [ "Tostada de pavo con tomate", %w[breakfast lactose_free high_fiber],
        [ [ "Pan integral", 70 ], [ "Tomate", 80 ], [ "Pavo (pechuga)", 50 ], [ "Aceite de oliva virgen extra", 8 ] ] ],
      [ "Tortitas de avena y plátano", %w[breakfast vegetarian lactose_free high_fiber],
        [ [ "Avena (copos)", 60 ], [ "Huevo", 100 ], [ "Plátano", 100 ] ] ],
      [ "Yogur con chía y fresas", %w[breakfast snack vegetarian gluten_free prebiotic],
        [ [ "Yogur natural", 200 ], [ "Semillas de chía", 15 ], [ "Fresas", 100 ], [ "Miel", 10 ] ] ],
      [ "Huevos revueltos con champiñones", %w[breakfast vegetarian lactose_free],
        [ [ "Huevo", 150 ], [ "Champiñones", 100 ], [ "Pan de centeno", 40 ], [ "Aceite de oliva virgen extra", 8 ] ] ],
      [ "Avena fría con kéfir y arándanos", %w[breakfast vegetarian fermented prebiotic polyphenols],
        [ [ "Avena (copos)", 50 ], [ "Kéfir", 200 ], [ "Arándanos", 80 ], [ "Semillas de chía", 10 ] ] ],
      [ "Tostada de requesón y fresas", %w[breakfast snack vegetarian],
        [ [ "Pan de centeno", 60 ], [ "Requesón", 100 ], [ "Fresas", 80 ] ] ],
      # Breakfasts for vegan and gluten-free + lactose-free profiles, which no
      # other breakfast covers.
      [ "Revuelto de tofu con espinacas y aguacate", %w[breakfast vegetarian vegan gluten_free lactose_free],
        [ [ "Tofu", 180 ], [ "Espinacas", 60 ], [ "Tomate", 80 ], [ "Aguacate", 60 ], [ "Aceite de oliva virgen extra", 8 ] ] ],
      [ "Porridge de quinoa con plátano y arándanos", %w[breakfast vegetarian vegan gluten_free lactose_free high_fiber polyphenols],
        [ [ "Quinoa (cocida)", 200 ], [ "Plátano", 100 ], [ "Arándanos", 60 ], [ "Semillas de chía", 10 ] ] ],
      [ "Bol de boniato con plátano y cacao", %w[breakfast vegetarian vegan gluten_free lactose_free high_fiber polyphenols],
        [ [ "Boniato (cocido)", 200 ], [ "Plátano", 80 ], [ "Cacao puro en polvo", 8 ], [ "Semillas de chía", 15 ] ] ],
      [ "Tostada de aguacate y tomate", %w[breakfast vegetarian vegan lactose_free high_fiber],
        [ [ "Pan integral", 80 ], [ "Aguacate", 80 ], [ "Tomate", 80 ] ] ],

      # Lunch and dinner
      [ "Pollo a la plancha con cuscús y verduras", %w[lunch dinner lactose_free],
        [ [ "Pechuga de pollo", 180 ], [ "Cuscús (cocido)", 200 ], [ "Calabacín", 100 ], [ "Pimiento rojo", 60 ],
          [ "Aceite de oliva virgen extra", 8 ] ] ],
      [ "Bacalao con garbanzos y espinacas", %w[lunch dinner gluten_free lactose_free high_fiber],
        [ [ "Bacalao", 180 ], [ "Garbanzos (cocidos)", 150 ], [ "Espinacas", 100 ], [ "Aceite de oliva virgen extra", 10 ] ] ],
      [ "Wrap de pavo y aguacate", %w[lunch dinner lactose_free],
        [ [ "Tortilla de trigo (wrap)", 80 ], [ "Pavo (pechuga)", 120 ], [ "Aguacate", 60 ], [ "Lechuga", 40 ], [ "Tomate", 50 ] ] ],
      [ "Berenjenas rellenas de lentejas", %w[lunch dinner vegetarian vegan gluten_free lactose_free high_fiber plant_diversity],
        [ [ "Berenjena", 250 ], [ "Lentejas (cocidas)", 150 ], [ "Cebolla", 50 ], [ "Tomate", 80 ], [ "Aceite de oliva virgen extra", 10 ] ] ],
      [ "Sardinas con patata y ensalada", %w[lunch dinner gluten_free lactose_free],
        [ [ "Sardinas en lata", 120 ], [ "Patata (cocida)", 200 ], [ "Lechuga", 60 ], [ "Tomate", 80 ],
          [ "Aceite de oliva virgen extra", 10 ] ] ],
      [ "Arroz integral con pollo y judías verdes", %w[lunch dinner gluten_free lactose_free high_fiber],
        [ [ "Muslo de pollo (sin piel)", 180 ], [ "Arroz integral (cocido)", 200 ], [ "Judías verdes", 120 ],
          [ "Aceite de oliva virgen extra", 8 ] ] ],
      [ "Ensalada de quinoa y garbanzos", %w[lunch dinner vegetarian vegan gluten_free lactose_free high_fiber plant_diversity],
        [ [ "Quinoa (cocida)", 150 ], [ "Garbanzos (cocidos)", 120 ], [ "Pepino", 80 ], [ "Tomate", 80 ], [ "Pimiento rojo", 60 ],
          [ "Aceite de oliva virgen extra", 12 ] ] ],
      [ "Salmón con quinoa y brócoli", %w[lunch dinner gluten_free lactose_free polyphenols],
        [ [ "Salmón", 170 ], [ "Quinoa (cocida)", 150 ], [ "Brócoli", 120 ] ] ],
      [ "Tortilla de patata y calabacín", %w[lunch dinner vegetarian gluten_free lactose_free],
        [ [ "Huevo", 150 ], [ "Patata (cocida)", 150 ], [ "Calabacín", 80 ], [ "Cebolla", 40 ], [ "Aceite de oliva virgen extra", 12 ] ] ],
      [ "Pasta con tofu y verduras", %w[lunch dinner vegetarian vegan lactose_free plant_diversity],
        [ [ "Pasta (cocida)", 220 ], [ "Tofu", 120 ], [ "Calabacín", 100 ], [ "Tomate", 100 ], [ "Aceite de oliva virgen extra", 8 ] ] ],
      [ "Crema de calabacín y puerro con huevo", %w[dinner vegetarian gluten_free lactose_free],
        [ [ "Calabacín", 250 ], [ "Puerro", 100 ], [ "Patata (cocida)", 100 ], [ "Huevo cocido", 100 ],
          [ "Aceite de oliva virgen extra", 8 ] ] ],
      [ "Ternera salteada con arroz y champiñones", %w[lunch dinner gluten_free lactose_free],
        [ [ "Ternera magra", 170 ], [ "Arroz blanco (cocido)", 200 ], [ "Champiñones", 120 ], [ "Pimiento rojo", 60 ],
          [ "Aceite de oliva virgen extra", 8 ] ] ],
      [ "Pollo con boniato y judías verdes", %w[lunch dinner gluten_free lactose_free],
        [ [ "Pechuga de pollo", 180 ], [ "Boniato (cocido)", 200 ], [ "Judías verdes", 120 ], [ "Aceite de oliva virgen extra", 8 ] ] ],
      [ "Merluza al horno con verduras", %w[dinner gluten_free lactose_free],
        [ [ "Merluza", 200 ], [ "Patata (cocida)", 150 ], [ "Pimiento rojo", 80 ], [ "Cebolla", 40 ], [ "Aceite de oliva virgen extra", 8 ] ] ],
      [ "Alubias con arroz integral y tomate", %w[lunch dinner vegetarian vegan gluten_free lactose_free high_fiber plant_diversity],
        [ [ "Alubias blancas (cocidas)", 200 ], [ "Arroz integral (cocido)", 150 ], [ "Tomate", 80 ], [ "Cebolla", 40 ],
          [ "Aceite de oliva virgen extra", 8 ] ] ],

      # Snacks
      [ "Yogur con pera", %w[snack breakfast vegetarian gluten_free],
        [ [ "Yogur natural", 125 ], [ "Pera", 150 ] ] ],
      [ "Naranja con nueces", %w[snack vegetarian vegan gluten_free lactose_free polyphenols],
        [ [ "Naranja", 200 ], [ "Nueces", 15 ] ] ],
      [ "Zanahoria con queso fresco", %w[snack vegetarian gluten_free],
        [ [ "Zanahoria", 120 ], [ "Queso fresco", 80 ] ] ],
      [ "Tostada de atún y tomate", %w[snack lactose_free],
        [ [ "Pan de centeno", 40 ], [ "Atún al natural", 60 ], [ "Tomate", 40 ] ] ],
      [ "Kéfir con plátano", %w[snack vegetarian gluten_free fermented prebiotic],
        [ [ "Kéfir", 200 ], [ "Plátano", 80 ] ] ],
      [ "Pera con requesón", %w[snack vegetarian gluten_free],
        [ [ "Requesón", 100 ], [ "Pera", 120 ] ] ]
    ].freeze

    # Foods the new recipes need (name, kcal, protein, carbs, fat, fiber per 100 g)
    # plus their allergens, appended to catalog:foods.
    FOODS = [
      [ "Judías verdes", 31, 1.8, 7.0, 0.2, 2.7 ],
      [ "Champiñones", 22, 3.1, 3.3, 0.3, 1.0 ],
      [ "Berenjena", 25, 1.0, 5.9, 0.2, 3.0 ],
      [ "Lechuga", 15, 1.4, 2.9, 0.2, 1.3 ],
      [ "Pepino", 15, 0.7, 3.6, 0.1, 0.5 ],
      [ "Naranja", 47, 0.9, 11.8, 0.1, 2.4 ],
      [ "Pera", 57, 0.4, 15.2, 0.1, 3.1 ],
      [ "Sardinas en lata", 208, 24.6, 0.0, 11.5, 0.0 ],
      [ "Bacalao", 82, 17.8, 0.0, 0.7, 0.0 ],
      [ "Muslo de pollo (sin piel)", 172, 24.0, 0.0, 8.0, 0.0 ],
      [ "Cuscús (cocido)", 112, 3.8, 23.2, 0.2, 1.4 ],
      [ "Tortilla de trigo (wrap)", 310, 8.0, 52.0, 8.0, 3.0 ]
    ].freeze

    FOOD_ALLERGENS = {
      "Sardinas en lata" => %w[marisco],
      "Bacalao" => %w[marisco],
      "Cuscús (cocido)" => %w[gluten],
      "Tortilla de trigo (wrap)" => %w[gluten]
    }.freeze

    STEPS = {
      "Yogur con frutos rojos y almendras" => "Pon el yogur en un bol.\nAñade los arándanos lavados.\nTermina con las almendras troceadas.",
      "Kéfir con avena y plátano" => "Vierte el kéfir en un bol y mezcla la avena.\nDeja reposar 5 minutos para que se ablande.\nAñade el plátano en rodajas.",
      "Tostada de aguacate y huevo" => "Tuesta el pan.\nMachaca el aguacate con una pizca de sal y extiéndelo.\nCorona con el huevo cocido en láminas.",
      "Tortilla de espinacas" => "Saltea las espinacas con el aceite 2 minutos.\nBate los huevos y viértelos sobre las espinacas.\nCuaja a fuego medio por ambos lados.",
      "Porridge de avena con miel y nueces" => "Calienta la leche con la avena 5 minutos, removiendo.\nSirve en un bol.\nAñade la miel y las nueces troceadas.",
      "Bol de requesón con manzana y canela" => "Pon el requesón en un bol.\nCorta la manzana en dados y añádela.\nTermina con la miel.",
      "Pollo con arroz y brócoli" => "Cuece el brócoli al vapor 6 minutos.\nPlancha el pollo con el aceite y sal 5 minutos por lado.\nSirve con el arroz y el brócoli.",
      "Salmón al horno con boniato" => "Precalienta el horno a 190 °C.\nHornea el salmón 12-15 minutos.\nSirve con el boniato cocido y las espinacas salteadas.",
      "Lentejas estofadas con verduras" => "Sofríe la cebolla y la zanahoria con el aceite.\nAñade el tomate y las lentejas cocidas.\nCocina 10 minutos a fuego suave.",
      "Garbanzos con espinacas y comino" => "Sofríe la cebolla con el aceite.\nAñade los garbanzos y el comino.\nIncorpora las espinacas y cocina hasta que se reduzcan.",
      "Pasta integral con atún y tomate" => "Cuece la pasta al dente.\nSofríe el ajo y el tomate triturado 8 minutos.\nMezcla con el atún y la pasta.",
      "Merluza con patata y verduras" => "Cuece la patata en rodajas.\nCocina la merluza y el calabacín a la plancha.\nSirve todo junto con un hilo de aceite.",
      "Tofu salteado con quinoa y verduras" => "Corta el tofu en dados y dóralo en la sartén.\nAñade el pimiento y el calabacín en tiras.\nSirve sobre la quinoa.",
      "Ternera con puré de patata" => "Prepara el puré con la patata cocida y la zanahoria.\nPlancha la ternera al punto deseado.\nSirve la ternera sobre el puré.",
      "Gambas al ajillo con arroz" => "Dora el ajo laminado en el aceite sin que se queme.\nSalta las gambas 3 minutos.\nSirve con el arroz.",
      "Pavo al horno con boniato y espinacas" => "Hornea el pavo y el boniato a 190 °C durante 20 minutos.\nSalta las espinacas 2 minutos.\nSirve todo junto.",
      "Tempeh salteado con arroz integral" => "Corta el tempeh en dados y dóralo en la sartén.\nAñade el pimiento en tiras.\nSirve con el arroz integral.",
      "Alubias blancas con verduras" => "Sofríe el puerro y la zanahoria.\nAñade el tomate y las alubias.\nCocina 10 minutos a fuego suave.",
      "Kimchi con arroz y huevo" => "Calienta el arroz.\nAñade el kimchi y el huevo cocido en mitades.\nMezcla al servir.",
      "Bol de quinoa con aguacate y huevo" => "Pon la quinoa en un bol.\nAñade el aguacate en láminas y el huevo cocido.\nAliña con sal y limón.",
      "Puñado de almendras y arándanos" => "Mezcla las almendras y los arándanos en un cuenco.",
      "Yogur con miel y nueces" => "Pon el yogur en un bol.\nAñade la miel y las nueces troceadas.",
      "Manzana con almendras" => "Lava y corta la manzana en gajos.\nAcompaña con las almendras.",
      "Kombucha con fresas" => "Lava y corta las fresas.\nSírvelas con la kombucha bien fría.",
      "Requesón con miel y nueces" => "Pon el requesón en un bol.\nAñade la miel y las nueces troceadas.",
      "Chucrut con queso fresco" => "Escurre el chucrut.\nSírvelo con el queso fresco en dados.",
      "Tostada de miso y aguacate" => "Tuesta el pan de centeno.\nMezcla el miso con el aguacate y extiéndelo.",
      "Batido de plátano y avena" => "Pon todos los ingredientes en la batidora.\nTritura 1 minuto y sirve frío.",

      "Tostada de pavo con tomate" => "Tuesta el pan integral.\nRalla el tomate y extiéndelo con el aceite.\nAñade el pavo en lonchas.",
      "Tortitas de avena y plátano" => "Tritura la avena y mézclala con el huevo y el plátano machacado.\nCocina cucharadas de masa en una sartén antiadherente.\nDa la vuelta cuando salgan burbujas.",
      "Yogur con chía y fresas" => "Mezcla el yogur con la chía y deja reposar 5 minutos.\nAñade las fresas en trozos.\nTermina con la miel.",
      "Huevos revueltos con champiñones" => "Saltea los champiñones laminados con el aceite.\nAñade los huevos batidos y remueve hasta que cuajen.\nSirve con el pan de centeno tostado.",
      "Avena fría con kéfir y arándanos" => "Mezcla la avena, el kéfir y la chía en un bote.\nDeja reposar en la nevera toda la noche.\nAñade los arándanos antes de comer.",
      "Tostada de requesón y fresas" => "Tuesta el pan de centeno.\nExtiende el requesón.\nCubre con las fresas en láminas.",
      "Revuelto de tofu con espinacas y aguacate" => "Desmenuza el tofu y dóralo con el aceite 5 minutos.\nAñade las espinacas y el tomate en dados hasta que se ablanden.\nSirve con el aguacate en láminas.",
      "Porridge de quinoa con plátano y arándanos" => "Calienta la quinoa cocida con un poco de agua y la mitad del plátano machacado.\nAñade la chía y remueve 2 minutos hasta que espese.\nTermina con el resto del plátano y los arándanos.",
      "Bol de boniato con plátano y cacao" => "Machaca el boniato cocido con el cacao hasta obtener una crema.\nMezcla la chía y deja reposar 5 minutos.\nCubre con el plátano en rodajas.",
      "Tostada de aguacate y tomate" => "Tuesta el pan integral.\nMachaca el aguacate con una pizca de sal y extiéndelo.\nCubre con el tomate en rodajas.",

      "Pollo a la plancha con cuscús y verduras" => "Hidrata el cuscús con agua caliente 5 minutos.\nPlancha el pollo y saltea el calabacín y el pimiento con el aceite.\nSirve todo junto.",
      "Bacalao con garbanzos y espinacas" => "Cocina el bacalao a la plancha o al horno.\nCalienta los garbanzos con las espinacas hasta que se reduzcan.\nSirve con un hilo de aceite.",
      "Wrap de pavo y aguacate" => "Calienta el wrap unos segundos.\nReparte el aguacate machacado, el pavo, la lechuga y el tomate.\nEnrolla y corta por la mitad.",
      "Berenjenas rellenas de lentejas" => "Hornea las berenjenas abiertas por la mitad 25 minutos.\nSofríe la cebolla y el tomate y mezcla con las lentejas.\nRellena las berenjenas y gratina 5 minutos.",
      "Sardinas con patata y ensalada" => "Escurre las sardinas.\nPrepara la ensalada de lechuga y tomate con el aceite.\nSirve con la patata cocida.",
      "Arroz integral con pollo y judías verdes" => "Cuece las judías verdes 8 minutos.\nDora el muslo de pollo en la sartén hasta que esté hecho.\nSirve con el arroz integral.",
      "Ensalada de quinoa y garbanzos" => "Corta el pepino, el tomate y el pimiento en dados.\nMezcla con la quinoa y los garbanzos.\nAliña con el aceite y sal.",
      "Salmón con quinoa y brócoli" => "Cuece el brócoli al vapor 6 minutos.\nPlancha el salmón 4 minutos por lado.\nSirve con la quinoa.",
      "Tortilla de patata y calabacín" => "Sofríe la cebolla, la patata cocida y el calabacín en dados.\nMezcla con los huevos batidos.\nCuaja a fuego medio por ambos lados.",
      "Pasta con tofu y verduras" => "Cuece la pasta al dente.\nSalta el tofu y el calabacín en dados con el aceite.\nAñade el tomate y mezcla con la pasta.",
      "Crema de calabacín y puerro con huevo" => "Cuece el calabacín, el puerro y la patata en agua 15 minutos.\nTritura con el aceite hasta obtener una crema.\nSirve con el huevo cocido troceado.",
      "Ternera salteada con arroz y champiñones" => "Corta la ternera en tiras y dórala a fuego fuerte.\nAñade los champiñones y el pimiento.\nSirve con el arroz.",
      "Pollo con boniato y judías verdes" => "Cuece las judías verdes 8 minutos.\nPlancha el pollo y calienta el boniato cocido.\nSirve con un hilo de aceite.",
      "Merluza al horno con verduras" => "Corta la patata, el pimiento y la cebolla en rodajas finas y hornéalos 20 minutos a 190 °C.\nColoca la merluza encima y hornea 10 minutos más.",
      "Alubias con arroz integral y tomate" => "Sofríe la cebolla y el tomate.\nAñade las alubias y cocina 8 minutos.\nSirve sobre el arroz integral.",

      "Yogur con pera" => "Pon el yogur en un bol.\nAñade la pera en dados.",
      "Naranja con nueces" => "Pela la naranja y sepárala en gajos.\nAcompaña con las nueces.",
      "Zanahoria con queso fresco" => "Corta la zanahoria en bastones.\nSírvela con el queso fresco.",
      "Tostada de atún y tomate" => "Tuesta el pan de centeno.\nAñade el tomate en rodajas y el atún escurrido.",
      "Kéfir con plátano" => "Pon el kéfir en un vaso.\nAñade el plátano en rodajas o tritura todo.",
      "Pera con requesón" => "Corta la pera en gajos.\nSírvela con el requesón."
    }.freeze
  end
end
