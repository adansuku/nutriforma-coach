# frozen_string_literal: true

require "rails_helper"

# How the block editor's form becomes Blocks::SaveBlock's arguments
# (NUTRI-051): only the keys sent, tags from one text, blank inputs
# dropped, the duration stored in seconds, numeric metrics as numbers and
# malformed lists passed through for the service to reject.
RSpec.describe Backoffice::Panel::BlockEditorForm do
  let(:form_class) do
    Class.new(ActionController::Base) do
      include Backoffice::Panel::BlockEditorForm

      public :block_attributes, :block_items, :exercise_rows, :slot_rows, :metrics_of
    end
  end

  def form(block)
    form_class.new.tap { |controller| controller.params = ActionController::Parameters.new(block: block) }
  end

  describe "#block_attributes" do
    it "keeps only the keys sent, so a missing status or sport keeps the stored value" do
      expect(form({ name: "Fuerza" }).block_attributes).to eq(name: "Fuerza")
    end

    it "splits the tags text, strips them and drops the blank ones" do
      expect(form({ tags: " base, , rodaje ,," }).block_attributes).to eq(tags: %w[base rodaje])
      expect(form({ tags: "" }).block_attributes).to eq(tags: [])
    end

    it "turns a blank sport, session type or description into nil (clears it)" do
      attributes = form({ sport: "", session_type: "", description: "" }).block_attributes
      expect(attributes).to eq(sport: nil, session_type: nil, description: nil)
    end

    it "ignores unknown keys and non-scalar values" do
      attributes = form({ name: "X", created_by_id: "1", organization_id: "2", version: "3", status: { a: 1 } })
                   .block_attributes
      expect(attributes).to eq(name: "X")
    end

    it "is empty when the block isn't an object" do
      controller = form_class.new
      controller.params = ActionController::Parameters.new(block: "x")
      expect(controller.block_attributes).to eq({})
      expect(controller.exercise_rows).to eq([])
    end
  end

  describe "#exercise_rows" do
    let(:exercise_id) { SecureRandom.uuid }

    it "drops blank inputs, strips text and stores the duration in seconds" do
      rows = form({ exercises: [
        { exercise_id: exercise_id, sets: "", reps: " 8-10 ", intensity: "  ", notes: "Lento", duration: "1,5",
          duration_unit: "minutes" }
      ] }).exercise_rows

      expect(rows).to eq([ { "exercise_id" => exercise_id, "reps" => "8-10", "notes" => "Lento",
                             "duration_seconds" => 90, "metrics" => {} } ])
    end

    it "reads the duration in seconds when the row says so, and in minutes for an unknown unit" do
      seconds, unknown = form({ exercises: [
        { exercise_id: exercise_id, duration: "45", duration_unit: "seconds" },
        { exercise_id: exercise_id, duration: "2", duration_unit: "hours" }
      ] }).exercise_rows

      expect(seconds["duration_seconds"]).to eq(45)
      expect(unknown["duration_seconds"]).to eq(120)
    end

    it "never accepts fields outside the row (position, block_id, duration_seconds directly)" do
      row = form({ exercises: [ { exercise_id: exercise_id, position: "9", block_id: "x", duration_seconds: "5" } ] })
            .exercise_rows.first

      expect(row.keys).to contain_exactly("exercise_id", "metrics")
    end

    it "passes malformed lists as sent for the service to reject" do
      expect(form({ exercises: "squat" }).exercise_rows).to eq([ "squat" ])
      expect(form({ exercises: %w[a b] }).exercise_rows).to eq(%w[a b])
      expect(form({}).exercise_rows).to eq([])
    end
  end

  describe "#metrics_of" do
    subject(:metrics) { form({}).metrics_of(input) }

    context "with numbers, decimals and text" do
      let(:input) { { "rpe" => " 7 ", "weight_kg" => "62,5", "rir" => "1.5", "power_watts" => "alto", "pace" => "5", "heart_rate_zone" => "2" } }

      it "makes numeric metrics numbers (comma decimals too) and keeps text metrics as typed" do
        expect(metrics).to eq("rpe" => 7, "weight_kg" => 62.5, "rir" => 1.5, "power_watts" => "alto",
                              "pace" => "5", "heart_rate_zone" => "2")
      end
    end

    context "with blank values" do
      let(:input) { { "rpe" => "", "pace" => "   " } }

      it { is_expected.to eq({}) }
    end

    context "with something that isn't a hash" do
      let(:input) { "rpe" }

      it { is_expected.to eq({}) }
    end
  end

  describe "#block_items" do
    it "sends exercises for a session and slots for any composite" do
      child = SecureRandom.uuid
      controller = form({ slots: [ { child_block_id: child, day_offset: "2", position: "5" } ] })

      expect(controller.block_items("training_week")).to eq(slots: [ { "child_block_id" => child, "day_offset" => "2" } ])
      expect(controller.block_items("training_program").keys).to eq([ :slots ])
      expect(controller.block_items("training_session")).to eq(exercises: [])
    end
  end
end
