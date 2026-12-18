# frozen_string_literal: true

require "rails_helper"

RSpec.describe PlanPdf::Format do
  it "writes grams with the precision their size needs, never a spice as 0 g" do
    written = [ 0.04, 0.5, 2.54, 120.4, 999.6, 1250 ].map { |grams| described_class.grams(grams).tr("\u00A0", " ") }

    expect(written).to eq([ "0,04 g", "0,5 g", "2,5 g", "120 g", "1 kg", "1,25 kg" ])
  end
end
