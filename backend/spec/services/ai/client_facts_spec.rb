# frozen_string_literal: true

require "rails_helper"

RSpec.describe Ai::ClientFacts do
  let(:organization) { create(:organization) }
  let(:coach) { create(:membership, organization: organization, role: "coach").user }
  let(:athlete) { create(:user) }
  let!(:link) { create(:coach_client, :active, organization: organization, coach: coach, client: athlete) }

  before do
    profile = create(:profile, user: athlete, sport: "road", level: "beginner", equipment: "home", days_per_week: 5,
                               allergies: %w[huevo], diet_prefs: %w[vegetarian])
    create(:injury, profile: profile, area: " Rodilla ")
    create(:injury, profile: profile, area: "dedo del pie")
    create(:nutrition_plan, user: athlete, starts_on: 2.weeks.ago.to_date, week: 1, target_kcal: 2100)
    create(:nutrition_plan, user: athlete, starts_on: 1.week.ago.to_date, week: 2, target_kcal: 2300)
  end

  def find(actor: coach, client_id: link.id, org: organization)
    described_class.find(organization: org, actor: actor, client_id: client_id)
  end

  it "reads the client's known injury zones, allergies, diet, current kcal and profile" do
    facts = find

    expect(facts).to have_attributes(injury_areas: %w[rodilla], allergies: %w[huevo], diet_prefs: %w[vegetarian])
    expect(facts.values).to eq("kcal" => 2300, "sport" => "road", "level" => "beginner", "equipment" => "home",
                               "days_per_week" => 5)
  end

  it "never carries the client's name or email" do
    facts = find
    dump = facts.instance_variables.map { |var| facts.instance_variable_get(var) }.to_s

    expect(dump).not_to include(athlete.email)
    expect(dump).not_to include(athlete.name) if athlete.name.present?
  end

  it "merges into a brief: unions for lists, the profile only for blanks" do
    brief = Ai::Brief.new(kind: "training_program", sport: "trail", injury_areas: %w[hombro], diet: %w[vegan],
                          excluded_allergens: %w[gluten], days_per_week: "")
    merged = find.merge_into(brief)

    expect(merged).to have_attributes(sport: "trail", level: "beginner", equipment: "home", days_per_week: 5, weeks: 4,
                                      injury_areas: %w[hombro rodilla], diet: %w[vegan vegetarian],
                                      excluded_allergens: %w[gluten huevo])
    expect(find.merge_into(Ai::Brief.new(kind: "nutrition_day", kcal: 1800)).kcal).to eq(1800)
    expect(find.merge_into(Ai::Brief.new(kind: "nutrition_day")).kcal).to eq(2300)
  end

  it "is nil for a client out of the actor's reach" do
    other_coach = create(:membership, organization: organization, role: "coach").user
    assistant = create(:membership, organization: organization, role: "assistant").user
    other_org_link = create(:coach_client, :active, coach: coach)

    expect(find(actor: other_coach)).to be_nil
    expect(find(actor: assistant)).to be_nil
    expect(find(client_id: other_org_link.id)).to be_nil
    expect(find(client_id: SecureRandom.uuid)).to be_nil
    expect(find(client_id: "not-a-uuid")).to be_nil
  end

  it "is nil for an archived link and found by the owner, an assigned assistant and support staff" do
    owner = create(:membership, :owner, organization: organization).user
    assistant = create(:membership, organization: organization, role: "assistant").user
    create(:coach_client_assistant, coach_client: link, assistant: assistant)
    support = SupportActor.new(admin: create(:admin), organization: organization)

    expect([ owner, assistant, support ].map { |actor| find(actor: actor) }).to all(be_a(described_class))

    link.update!(status: "archived", archived_at: Time.current)
    expect(find(actor: owner)).to be_nil
  end

  it "skips a plan's kcal outside the brief's range" do
    athlete.nutrition_plans.update_all(target_kcal: 50)
    expect(find.values).not_to have_key("kcal")
  end
end
