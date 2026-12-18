# frozen_string_literal: true

require "rails_helper"

RSpec.describe Messages::Send do
  let(:link) { create(:coach_client, :active) }
  let(:conversation) { Conversation.for_link(link) }
  let(:coach) { link.coach }
  let(:client) { link.client }
  let(:plan) { create(:training_plan, user: client) }
  let(:session) { create(:session, training_plan: plan, day: 3, name: "Leg day") }

  it "stores the message, stamps the conversation and trims the body" do
    message = say(conversation, coach, "  Great week  ")

    expect(message).to have_attributes(body: "Great week", sender: coach, conversation: conversation)
    expect(conversation.reload.last_message_at).to be_within(1.second).of(message.created_at)
  end

  it "anchors to a session or meal of the client" do
    meal = create(:meal, nutrition_plan: create(:nutrition_plan, user: client))

    expect(say(conversation, coach, "x", session_id: session.id).session).to eq(session)
    expect(say(conversation, coach, "x", meal_id: meal.id).meal).to eq(meal)
  end

  it "rejects an anchor of another user" do
    foreign = create(:session, training_plan: create(:training_plan))
    foreign_meal = create(:meal)

    [ { session_id: foreign.id }, { meal_id: foreign_meal.id }, { session_id: "nope" } ].each do |anchor|
      expect { say(conversation, coach, "x", **anchor) }.to raise_error(ActiveRecord::RecordInvalid)
    end
    expect(Message.count).to eq(0)
  end

  it "rejects both anchors, a blank body, an http image and an archived link" do
    expect { say(conversation, coach, "x", session_id: session.id, meal_id: create(:meal).id) }
      .to raise_error(ActiveRecord::RecordInvalid)
    expect { say(conversation, coach, " ") }.to raise_error(ActiveRecord::RecordInvalid)
    expect { say(conversation, coach, "x", image_url: "http://a.com/b.png") }.to raise_error(ActiveRecord::RecordInvalid)

    link.update!(status: "archived")
    conversation.reload
    expect { say(conversation, coach, "x") }.to raise_error(ActiveRecord::RecordInvalid, /vinculado/)
  end

  describe "notifications" do
    it "tells the client with the coach and the anchor, in-app and by email" do
      expect { say(conversation, coach, "Look", session_id: session.id) }
        .to change { client.notices.where(kind: "message_new").count }.by(1)
        .and have_enqueued_mail(NoticeMailer, :notice)

      expect(client.notices.last.payload).to include("conversation_id" => conversation.id, "coach_id" => coach.id,
                                                      "session_id" => session.id, "coach_client_id" => link.id)
    end

    it "tells the coach, in-app" do
      say(conversation, client, "Hi coach")

      notice = coach.notices.find_by!(kind: "message_new")
      expect(notice.payload).to include("client_id" => client.id, "conversation_id" => conversation.id)
      expect(client.notices.where(kind: "message_new")).to be_empty
    end

    it "respects the recipient's preferences (in-app off, email off)" do
      create(:notification_preference, user: client, kind: "message_new", channel: "in_app", enabled: false)
      create(:notification_preference, user: client, kind: "message_new", channel: "email", enabled: false)

      expect { say(conversation, coach) }.not_to have_enqueued_mail(NoticeMailer, :notice)
      expect(client.notices.where(kind: "message_new")).to be_empty
    end

    it "keeps one unread notice per conversation until it is read" do
      3.times { say(conversation, coach) }
      expect(client.notices.where(kind: "message_new").count).to eq(1)

      Messages::MarkRead.new(conversation: conversation, user: client).call
      say(conversation, coach)

      expect(client.notices.where(kind: "message_new").count).to eq(2)
    end
  end
end
