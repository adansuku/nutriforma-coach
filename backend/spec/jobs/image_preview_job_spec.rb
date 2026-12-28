# frozen_string_literal: true

require "rails_helper"

RSpec.describe ImagePreviewJob do
  it "runs the generation" do
    generation = create(:image_generation)

    described_class.perform_now(generation.id)

    expect(generation.reload.status).to eq("succeeded")
  end

  it "does nothing when the generation is gone" do
    expect { described_class.perform_now(SecureRandom.uuid) }.not_to raise_error
  end

  # End to end (NUTRI-057): owner starts a preview, the job runs with the
  # fake provider and the image ends up attached and served.
  it "attaches the fake provider's image from StartPreview to the end", :aggregate_failures do
    organization = create(:organization)
    owner = create(:membership, :owner, organization: organization).user
    style = create(:image_style, organization: organization)
    recipe = create(:recipe)

    result = nil
    perform_enqueued_jobs(only: described_class) do
      result = Images::StartPreview.call(style: style, sample_type: "Recipe", sample_id: recipe.id, actor: owner)
    end

    generation = result.generation.reload
    expect(generation).to have_attributes(status: "succeeded", provider: "fake", model: "fake-v1")
    expect(generation.image).to be_attached
    expect(Marcel::MimeType.for(StringIO.new(generation.image.download))).to eq("image/png")
  end
end
