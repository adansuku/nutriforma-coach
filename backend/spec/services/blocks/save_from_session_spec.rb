# frozen_string_literal: true

require "rails_helper"

# NUTRI-046: saving a client's plan session as a training session block.
RSpec.describe Blocks::SaveFromSession do
  let(:organization) { create(:organization) }
  let(:coach) { create(:membership, organization: organization, role: "coach").user }
  let(:client) { create(:profile, sport: "trail").user }
  let(:session) { create(:session, training_plan: create(:training_plan, user: client), type: "run_quality") }
  let(:squat) { create(:exercise) }
  let(:lunge) { create(:exercise) }

  before do
    create(:session_exercise, session: session, exercise: lunge, position: 2, sets: 3, reps: "12", rpe: 7, rest_seconds: 60)
    create(:session_exercise, session: session, exercise: squat, position: 1, sets: 5, reps: "5", rpe: nil, rest_seconds: 180)
  end

  def save(attributes = {})
    described_class.call(organization: organization, user: coach, session: session,
                         attributes: { name: "Series en cuesta" }.merge(attributes))
  end

  it "builds a training session block from the session and its exercises, in order" do
    block = save(description: "De la semana 3", tags: %w[calidad])

    expect(block).to have_attributes(kind: "training_session", name: "Series en cuesta", description: "De la semana 3",
                                     tags: %w[calidad], sport: "trail", session_type: "run_quality", source: "plan",
                                     source_session_id: session.id, status: "draft", created_by: coach,
                                     organization: organization)
    expect(block.block_exercises.map { |row| [ row.exercise_id, row.position, row.sets, row.reps, row.rest_seconds, row.metrics ] })
      .to eq([ [ squat.id, 0, 5, "5", 180, {} ], [ lunge.id, 1, 3, "12", 60, { "rpe" => 7 } ] ])
  end

  it "uses the given sport over the client's, dropping the session_type outside its vocabulary" do
    block = save(sport: "cycling")

    expect(block).to have_attributes(sport: "cycling", session_type: nil)
    expect(block.block_exercises.last.metrics).to eq("rpe" => 7)
  end

  it "drops rpe when the sport doesn't measure it" do
    Sport.find_by!(key: "boxing").update!(metrics: %w[rounds work_seconds rest_seconds])

    expect(save(sport: "boxing").block_exercises.map(&:metrics)).to all(eq({}))
  end

  it "leaves the sport empty when the client has no profile and none is given" do
    Profile.where(user_id: client.id).delete_all

    block = described_class.call(organization: organization, user: coach, session: Session.find(session.id),
                                 attributes: { name: "Sin perfil" })
    expect(block).to have_attributes(sport: nil, session_type: "run_quality")
  end

  it "ignores attributes outside the whitelist" do
    expect(save(kind: "training_week", source: "ai")).to have_attributes(kind: "training_session", source: "plan")
  end

  it "fails as a regular save when a session exercise is out of the organization's library" do
    lunge.update!(status: "draft")

    expect { save }.to raise_error(ActiveRecord::RecordInvalid)
    expect(Block.count).to eq(0)
  end
end
