# frozen_string_literal: true

require "rails_helper"

# NUTRI-061: the athlete's view of the coach's review.
RSpec.describe "V1::Checkins with a coach", type: :request do
  let(:link) { coached_link(engine_plans: true) }
  let(:headers) { auth_header_for(link.client) }
  let(:hidden) { { "comment" => nil, "delta_kcal" => nil, "delta_volume" => nil, "notes" => nil, "decided_at" => nil } }

  def submit(week: 1)
    create(:injury, profile: link.client.profile, area: "rodilla") if link.client.profile.injuries.empty?
    post "/v1/checkins", params: { checkin: { week: week, adherence: 5, energy: 3, hunger: 3, sleep: 3 } },
                         headers: headers, as: :json
    response.parsed_body
  end

  def listed_review
    get "/v1/checkins", headers: headers
    response.parsed_body.first["review"]
  end

  def decide(action, **options)
    Checkins::DecideReview.new(review: CheckinReview.sole, action: action, decided_by: link.coach,
                               today: Date.current, **options).call
  end

  it "never shows the proposal while pending" do
    body = submit

    expect(response).to have_http_status(:created)
    expect(body["adjustment"]).to be_nil
    expect(body["review"]).to eq(hidden.merge("status" => "proposed"))
    expect(listed_review).to eq(hidden.merge("status" => "proposed"))
  end

  it "hides the proposal of a superseded review" do
    submit
    submit(week: 2)

    get "/v1/checkins", headers: headers
    expect(response.parsed_body.last["review"]).to eq(hidden.merge("status" => "superseded"))
  end

  it "shows the applied values and the engine note" do
    submit
    review = CheckinReview.sole
    decide("apply", comment: "Vamos")

    expect(listed_review).to include("status" => "applied", "comment" => "Vamos", "delta_kcal" => review.delta_kcal,
                                     "delta_volume" => review.delta_volume, "notes" => review.notes)
  end

  it "shows the coach's values without a note when modified" do
    submit
    decide("modify", kcal_pct: 4, volume_pct: -10)

    expect(listed_review).to include("status" => "modified", "delta_kcal" => 4, "delta_volume" => -0.1, "notes" => nil)
    expect(listed_review["decided_at"]).to be_present
  end

  it "shows only the comment when discarded" do
    submit
    decide("discard", comment: "Seguimos igual")

    expect(listed_review).to include("status" => "discarded", "comment" => "Seguimos igual", "delta_kcal" => nil,
                                     "delta_volume" => nil, "notes" => nil)
  end

  it "returns a null review after unlinking" do
    submit
    delete "/v1/coach", headers: headers

    expect(listed_review).to be_nil
    expect(CheckinReview.sole.status).to eq("discarded")
  end

  it "keeps the solo athlete's response" do
    user = create(:user)
    create(:profile, user: user)
    post "/v1/checkins", params: { checkin: { week: 1, adherence: 5, energy: 3, hunger: 3, sleep: 3 } },
                         headers: auth_header_for(user), as: :json

    expect(response.parsed_body.keys).to contain_exactly("checkin", "adjustment", "review")
    expect(response.parsed_body["review"]).to be_nil
    expect(RegenerateWeeklyPlansJob).to have_been_enqueued.with(user.id, checkin_id: user.checkins.sole.id)
  end
end
