# frozen_string_literal: true

require "rails_helper"

# NUTRI-054: done / skipped, and how it interacts with completions.
RSpec.describe SaveSessionFeedback do
  let(:user) { create(:user) }
  let(:session) { create(:session, training_plan: create(:training_plan, user: user)) }
  let!(:exercises) do
    Array.new(2) { |i| create(:session_exercise, session: session, position: i) }
  end

  def save(status, **values)
    described_class.new(user, session: session, status: status, **values).call
  end

  def feedback
    SessionFeedback.find_by(user_id: user.id, session_id: session.id)
  end

  def session_completion
    user.completions.find_by(kind: "session", entity_id: session.id)
  end

  def toggle(record, completed)
    ToggleCompletion.new(user, record: record, completed: completed).call
  end

  it "completes a done session and stores rpe and comment" do
    save("done", rpe: 7, comment: "  Bien  ")

    expect(session_completion).to be_present
    expect(feedback).to have_attributes(skipped: false, rpe: 7, comment: "Bien", plan_id: session.training_plan_id)
  end

  it "replaces rpe and comment (absent clears them) keeping one row" do
    save("done", rpe: 7, comment: "Bien")

    expect { save("done") }.not_to change(SessionFeedback, :count)
    expect(feedback).to have_attributes(rpe: nil, comment: nil)
  end

  it "keeps an auto-completed session automatic, so unchecking an exercise reopens it" do
    exercises.each { |row| toggle(row, true) }

    save("done", rpe: 6)
    toggle(exercises.first, false)

    expect(session_completion).to be_nil
  end

  it "skips: removes the session completion, keeps exercise marks and ignores the rpe" do
    exercises.each { |row| toggle(row, true) }

    save("skipped", rpe: 99, comment: "Enfermo")

    expect(session_completion).to be_nil
    expect(user.completions.where(kind: "exercise").count).to eq(2)
    expect(feedback).to have_attributes(skipped: true, rpe: nil, comment: "Enfermo")
  end

  it "resets skipped when the session is marked done by hand" do
    save("skipped")
    toggle(session, true)

    expect(feedback.skipped).to be(false)
  end

  it "resets skipped when the last exercise auto-completes it" do
    save("skipped")
    exercises.each { |row| toggle(row, true) }

    expect(feedback.skipped).to be(false)
  end

  it "clears the rpe and keeps the comment when the session is unmarked" do
    save("done", rpe: 8, comment: "Duro")
    toggle(session, false)

    expect(feedback).to have_attributes(rpe: nil, comment: "Duro")
  end

  it "clears the rpe when unmarking an exercise reopens an auto-completed session" do
    exercises.each { |row| toggle(row, true) }
    create(:session_feedback, user: user, session_id: session.id, rpe: 6, comment: "ok")

    toggle(exercises.first, false)

    expect(feedback).to have_attributes(rpe: nil, comment: "ok")
  end

  it "refuses invalid values without writing anything" do
    [ [ "maybe", {} ], [ nil, {} ], [ "done", { rpe: 11 } ], [ "done", { rpe: "7" } ], [ "done", { comment: "a" * 1001 } ],
      [ "done", { comment: { "a" => 1 } } ] ].each do |status, values|
      expect { save(status, **values) }.to raise_error(ActiveRecord::RecordInvalid)
    end
    expect(feedback).to be_nil
    expect(session_completion).to be_nil
  end

  it "goes back to pending with ClearSessionFeedback" do
    save("done", rpe: 7)

    ClearSessionFeedback.new(user, session: session).call

    expect(feedback).to be_nil
    expect(session_completion).to be_nil
  end
end
