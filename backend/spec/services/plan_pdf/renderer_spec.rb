# frozen_string_literal: true

require "rails_helper"

RSpec.describe PlanPdf::Renderer do
  include ActiveSupport::Testing::TimeHelpers

  let(:monday) { Date.new(2026, 12, 14) }
  let(:client) { create(:user, name: "Carla Núñez") }
  let(:training_plan) { create(:training_plan, user: client, starts_on: monday) }
  let(:nutrition_plan) { create(:nutrition_plan, user: client, starts_on: monday) }

  before do
    travel_to(Time.zone.local(2026, 12, 18, 12))
    create(:profile, user: client, sport: "padel", allergies: [ "gluten" ])
  end

  def render(to: monday + 6, include: "all")
    request = PlanPdf::Request.parse!(from: monday, to: to, include: include, max_days: 92)
    described_class.call(PlanPdf::Document.call(client: User.find(client.id), request: request))
  end

  def padel_session(**attributes)
    create(:session, training_plan: training_plan, sport: "padel", type: "technique", name: "Bandeja y víbora", origin: "coach", **attributes)
  end

  def meal(**attributes)
    recipe = create(:recipe, name: "Arroz con pollo")
    create(:recipe_food, recipe: recipe, food: create(:food, name: "Arroz"), quantity_g: 1200)
    create(:recipe_food, recipe: recipe, food: create(:food, name: "Pollo"), quantity_g: 150)
    create(:meal, nutrition_plan: nutrition_plan, recipe: recipe, **attributes)
  end

  it "prints the header, the training with its sport's metrics, the diet and the shopping list on A4" do
    session = padel_session(notes: "Calienta antes")
    create(:session_exercise, session: session, exercise: create(:exercise, name: "Pared"), sets: 4, reps: "12", rpe: 7, rest_seconds: 150,
                              metrics: { "weight_kg" => 12.5 })
    meal(notes: "Sin sal")

    pdf = render
    text = pdf_text(pdf)

    expect(pdf_pages(pdf).first.attributes[:MediaBox].map(&:round)).to eq([ 0, 0, 595, 842 ])
    expect(text).to include("Plan de entreno y dieta", "Carla Núñez", "14 – 20 de diciembre de 2026", "7 días", "Perder grasa")
    expect(text).to include("Lunes 14 de diciembre", "Bandeja y víbora Técnica · Pádel · 45 min", "Notas: Calienta antes",
                            "4 × 12", "RPE: 7", "Peso (kg): 12,5", "2 min 30 s")
    expect(text).to include("Arroz con pollo · 1 ración", "Arroz 1,2 kg, Pollo 150 g", "Nota: Sin sal", "400 kcal", "P 25 · HC 40 · G 12 g",
                            "Total del día", "Objetivo: 2.340 kcal · P 168 · HC 250 · G 65 g", "Lista de la compra")
    expect(text).to match(/Martes 15 de diciembre\s+Descanso\. Sin comidas planificadas\./)
  end

  it "names the day again on every page it runs on to, and only there" do
    long = padel_session(name: "Larga", day: 1)
    45.times { |n| create(:session_exercise, session: long, exercise: create(:exercise, name: "Golpe #{n}"), sets: 3, reps: "10", position: n) }
    meal(day: 1)
    padel_session(name: "Corta", day: 3)

    pages = pdf_page_texts(render)
    continued = "Lunes 14 de diciembre (continuación)"

    expect(pages.first).not_to include("continuación")
    expect(pages.select { |text| text.include?("Golpe") }.drop(1)).to all(include(continued)).and(be_present)
    expect(pages.find { |text| text.include?("Arroz con pollo") }).to include(continued)
    expect(pages.join(" ")).not_to include("Miércoles 16 de diciembre (continuación)")
    expect(pages.last).to include("Lista de la compra")
    expect(pages.last).not_to include("continuación")
  end

  it "numbers every page and dates the file" do
    padel_session
    meal

    pages = pdf_page_texts(render)

    expect(pages.size).to be >= 2
    pages.each.with_index(1) do |text, number|
      expect(text).to include("Generado el 18 de diciembre de 2026 · Carla Núñez", "Página #{number} de #{pages.size}")
    end
  end

  it "prints an engine run as its guide" do
    create(:session, training_plan: training_plan, type: "run", duration_minutes: 60)

    text = pdf_text(render(include: "training"))

    expect(text).to include("Plan de entreno", "Rodaje 60 min", "Intensidad: Suave (Z2", "Calentamiento 10 min", "Vuelta a la calma")
    expect(text).not_to include("Lista de la compra", "kcal")
  end

  it "says only the allergen of a meal left out" do
    bread = create(:food, name: "Pan", allergens: [ "gluten" ])
    toast = create(:recipe, name: "Tostada")
    create(:recipe_food, recipe: toast, food: bread)
    create(:meal, nutrition_plan: nutrition_plan, recipe: toast, type: "breakfast")
    meal

    text = pdf_text(render)

    expect(text).to include("No incluida: contiene gluten", "Sin contar las comidas no incluidas.")
    expect(text).not_to match(/Tostada|Pan\b/)
  end

  it "writes user text as it is: no markup, no unknown glyph, no crash" do
    client.update!(name: "Carla <b>N</b> 💪 李")
    session = padel_session(name: "Sesión </b> & <link href='http://x'>mala</link> 🔥", notes: "Uno <font size='90'>grande</font> &amp; dos\tfin")
    create(:session_exercise, session: session, notes: "<color rgb='ff0000'>rojo</color> e\u0301xito")
    meal(notes: "a < b > c")

    text = pdf_text(render)

    expect(text).to include("Carla <b>N</b>", "Sesión </b> & <link href='http://x'>mala</link>", "<font size='90'>grande</font> &amp; dos fin",
                            "<color rgb='ff0000'>rojo</color> éxito", "a < b > c")
    expect(text).not_to match(/[💪李🔥]/)
  end

  it "flows long notes and long tables over several pages, keeping each day's title with its content" do
    (1..7).each do |day|
      session = padel_session(day: day, notes: "Línea de notas. " * 100, name: "Sesión #{day}")
      create_list(:session_exercise, 18, session: session, notes: "Detalle largo. " * 20)
      meal(day: day, notes: "Otra nota. " * 80)
    end

    pages = pdf_fragments(render)

    expect(pages.size).to be > 10
    last_lines = pages.map { |fragments| fragments[-3] } # before the footer's two
    expect(last_lines).not_to include(match(/\A(Lunes|Martes|Miércoles|Jueves|Viernes|Sábado|Domingo) \d+ de/), match(/\ASesión \d/))
  end

  it "starts each week on its own page and says when one is empty" do
    padel_session
    create(:session, training_plan: create(:training_plan, user: client, starts_on: monday + 14, week: 3), type: "technique")

    pages = pdf_page_texts(render(to: monday + 20))

    expect(pages.size).to eq(2)
    expect(pages[0]).to include("Semana 1", "Semana 2", "Nada planificado esta semana.")
    expect(pages[1]).to include("Semana 3 · 28 de diciembre de 2026 – 3 de enero de 2027")
  end

  it "says when the data of the day's kcal is missing" do
    create(:meal, nutrition_plan: nutrition_plan, recipe: create(:recipe, kcal: nil, name: "Misterio"))

    expect(pdf_text(render)).to include("Sin datos de kcal", "Total incompleto", "Recetas sin ingredientes detallados: Misterio")
  end
end
