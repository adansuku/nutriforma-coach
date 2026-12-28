# frozen_string_literal: true

require "rails_helper"

# NUTRI-058: once a coach approves an AI image, the athlete's app (which
# already renders `image_url`) gets it from the catalog endpoints, for items
# of the coach's private library planned for the athlete.
RSpec.describe "AI item images in the athlete API", type: :request do
  include ActiveJob::TestHelper

  let(:organization) { create(:organization) }
  let(:owner) { create(:membership, :owner, organization: organization).user }
  let(:athlete) { create(:user) }
  let(:headers) { auth_header_for(athlete) }
  let(:exercise_style) { create(:image_style, :active, :exercise, organization: organization) }
  let(:recipe_style) { create(:image_style, :active, organization: organization) }
  let(:exercise) { create(:exercise, :private_item, organization: organization) }
  let(:recipe) { create(:recipe, :private_item, organization: organization) }

  before do
    exercise_style
    recipe_style
    create(:session_exercise, exercise: exercise,
                              session: create(:session, training_plan: create(:training_plan, user: athlete)))
    create(:meal, recipe: recipe, nutrition_plan: create(:nutrition_plan, user: athlete))
  end

  it "shows no image until approved, then the approved one, for exercises and recipes" do
    perform_enqueued_jobs(only: ImageItemJob) do
      expect(Images::StartItem.call(item: exercise, actor: owner)).to be_success
      expect(Images::StartItem.call(item: recipe, actor: owner)).to be_success
    end
    get "/v1/exercises/#{exercise.id}", headers: headers
    expect(response.parsed_body["image_url"]).to be_nil
    get "/v1/recipes/#{recipe.id}", headers: headers
    expect(response.parsed_body["image_url"]).to be_nil

    ImageGeneration.pending_review.find_each do |generation|
      expect(Images::Approve.call(generation: generation, actor: owner)).to be_success
    end

    get "/v1/exercises/#{exercise.id}", headers: headers
    expect(response).to have_http_status(:ok)
    expect(response.parsed_body["image_url"]).to eq(exercise.reload.image_url)
    expect(response.parsed_body["image_url"]).to include("/rails/active_storage/blobs/redirect/")
    get "/v1/recipes/#{recipe.id}", headers: headers
    expect(response.parsed_body["image_url"]).to eq(recipe.reload.image_url)
    expect(recipe.image_origin).to eq("ai")
  end

  it "serves the approved image file from its URL" do
    perform_enqueued_jobs(only: ImageItemJob) { Images::StartItem.call(item: recipe, actor: owner) }
    Images::Approve.call(generation: ImageGeneration.pending_review.first, actor: owner)

    get URI.parse(recipe.reload.image_url).request_uri
    expect(response).to have_http_status(:redirect)
    get response.location
    expect(response).to have_http_status(:ok)
    expect(response.media_type).to eq("image/png")
  end
end
