# frozen_string_literal: true

require "rails_helper"

# NUTRI-048: validated options of an apply, and their round trip through
# the operation payload (reapply).
RSpec.describe Calendar::ApplyOptions do
  def error_code(code)
    raise_error(Calendar::Error) { |error| expect(error.code).to eq(code) }
  end

  it "defaults to replace, once, every day" do
    options = described_class.parse(starts_on: "2027-01-04")

    expect(options).to have_attributes(starts_on: Date.new(2027, 1, 4), until_on: nil, weekdays: nil, mode: "replace",
                                       meal_type: nil)
    expect(options.replace?).to be(true)
  end

  it "normalises weekdays (strings, duplicates, order) and blank values" do
    options = described_class.parse(starts_on: Date.new(2027, 1, 4), until_on: "", weekdays: [ "5", 1, 5 ], mode: "",
                                    meal_type: "")

    expect(options).to have_attributes(until_on: nil, weekdays: [ 1, 5 ], mode: "replace", meal_type: nil)
    expect(described_class.parse(starts_on: "2027-01-04", weekdays: []).weekdays).to be_nil
  end

  it "rejects bad values with their error code" do
    expect { described_class.parse(starts_on: "04/01/2027") }.to error_code("invalid_dates")
    expect { described_class.parse(starts_on: "2027-01-04", until_on: "soon") }.to error_code("invalid_dates")
    expect { described_class.parse(starts_on: "2027-01-04", weekdays: [ "1.5" ]) }.to error_code("invalid_weekdays")
    expect { described_class.parse(starts_on: "2027-01-04", weekdays: "x") }.to error_code("invalid_weekdays")
    expect { described_class.parse(starts_on: "2027-01-04", mode: "merge") }.to error_code("invalid_mode")
    expect { described_class.parse(starts_on: "2027-01-04", meal_type: "brunch") }.to error_code("invalid_meal_type")
  end

  it "round-trips through the payload" do
    options = described_class.parse(starts_on: "2027-01-04", until_on: "2027-02-28", weekdays: [ 2 ], mode: "append",
                                    meal_type: "dinner")

    expect(described_class.from_payload(options.to_payload.as_json)).to eq(options)
  end
end
