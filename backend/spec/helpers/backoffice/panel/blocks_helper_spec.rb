# frozen_string_literal: true

require "rails_helper"

# Display rules of the block editors (NUTRI-051): duration conversion
# between the edited unit and the stored seconds, which fields a sport
# shows, and how a program slot is labelled in weeks.
RSpec.describe Backoffice::Panel::BlocksHelper, type: :helper do
  describe ".sport_metrics" do
    it "is nil without a sport (every base column) and the sport's metrics with one" do
      expect(described_class.sport_metrics(nil)).to be_nil
      expect(described_class.sport_metrics("")).to be_nil
      expect(described_class.sport_metrics("boxing")).to eq(%w[rounds work_seconds rest_seconds rpe heart_rate_zone])
    end

    it "falls back to every metric for an unknown sport" do
      expect(described_class.sport_metrics("quidditch")).to eq(Sport::METRICS)
    end
  end

  describe ".duration_unit" do
    it "is minutes without a sport or when the sport times in minutes" do
      expect(described_class.duration_unit(nil)).to eq("minutes")
      expect(described_class.duration_unit(Sport.metrics_for("road"))).to eq("minutes")
    end

    it "is seconds when the sport times its work in seconds only" do
      expect(described_class.duration_unit(Sport.metrics_for("boxing"))).to eq("seconds")
    end

    it "prefers minutes when a sport lists both" do
      expect(described_class.duration_unit(%w[duration_minutes work_seconds])).to eq("minutes")
    end

    it "is minutes for a sport without any duration metric" do
      expect(described_class.duration_unit(Sport.metrics_for("strength"))).to eq("minutes")
    end
  end

  describe ".duration_value" do
    it "is nil for no stored duration" do
      expect(described_class.duration_value(nil, "minutes")).to be_nil
    end

    it "shows seconds as stored" do
      expect(described_class.duration_value(185, "seconds")).to eq(185)
    end

    it "shows whole minutes as an integer and fractions rounded to two decimals" do
      expect(described_class.duration_value(2400, "minutes")).to eq(40)
      expect(described_class.duration_value(2400, "minutes")).to be_an(Integer)
      expect(described_class.duration_value(90, "minutes")).to eq(1.5)
      expect(described_class.duration_value(100, "minutes")).to eq(1.67)
      expect(described_class.duration_value(0, "minutes")).to eq(0)
    end
  end

  describe ".duration_seconds" do
    it "is nil for a blank value" do
      expect(described_class.duration_seconds(nil, "minutes")).to be_nil
      expect(described_class.duration_seconds("", "minutes")).to be_nil
      expect(described_class.duration_seconds("  ", "seconds")).to be_nil
    end

    it "converts minutes (dot or comma decimals) to rounded seconds" do
      expect(described_class.duration_seconds("40", "minutes")).to eq(2400)
      expect(described_class.duration_seconds("1.5", "minutes")).to eq(90)
      expect(described_class.duration_seconds("1,5", "minutes")).to eq(90)
      expect(described_class.duration_seconds("0.01", "minutes")).to eq(1)
    end

    it "keeps seconds, rounded" do
      expect(described_class.duration_seconds("180", "seconds")).to eq(180)
      expect(described_class.duration_seconds("12.6", "seconds")).to eq(13)
    end

    it "keeps a value that isn't a number as typed, for the model to reject" do
      expect(described_class.duration_seconds("un rato", "minutes")).to eq("un rato")
    end

    it "keeps a value that parses to a non-finite float as typed instead of raising" do
      %w[Infinity -Infinity NaN 1e400].each do |value|
        expect(described_class.duration_seconds(value, "minutes")).to eq(value)
        expect(described_class.duration_seconds(value, "seconds")).to eq(value)
      end
    end

    it "round-trips with duration_value" do
      [ 60, 90, 2400, 3600 ].each do |seconds|
        shown = described_class.duration_value(seconds, "minutes")
        expect(described_class.duration_seconds(shown.to_s, "minutes")).to eq(seconds)
      end
    end
  end

  describe ".field_visible?" do
    it "shows every base column and hides the sport metrics without a sport" do
      described_class::BASE_FIELDS.each_key do |field|
        expect(described_class.field_visible?(field, nil, nil)).to be(true), field
      end
      expect(described_class.field_visible?("rpe", nil, nil)).to be(false)
    end

    it "shows the fields the sport lists, duration for minutes or seconds" do
      boxing = Sport.metrics_for("boxing")
      expect(described_class.field_visible?("rounds", boxing, nil)).to be(true)
      expect(described_class.field_visible?("duration", boxing, nil)).to be(true)
      expect(described_class.field_visible?("rpe", boxing, nil)).to be(true)
      expect(described_class.field_visible?("sets", boxing, nil)).to be(false)
      expect(described_class.field_visible?("weight_kg", boxing, nil)).to be(false)
      expect(described_class.field_visible?("duration", Sport.metrics_for("strength"), nil)).to be(false)
    end

    it "always shows a field that already has a value, so nothing is hidden after a sport change" do
      expect(described_class.field_visible?("sets", Sport.metrics_for("boxing"), 3)).to be(true)
      expect(described_class.field_visible?("pace", Sport.metrics_for("strength"), "5:00/km")).to be(true)
    end
  end

  describe "METRIC_FIELDS" do
    it "holds every sport metric that has no column of its own" do
      expect(described_class::METRIC_FIELDS)
        .to match_array(%w[weight_kg rir rpe elevation_gain_m pace heart_rate_zone power_watts])
    end
  end

  describe ".weeks_of" do
    it "rounds a length up to whole weeks, at least one" do
      expect(described_class.weeks_of(7)).to eq(1)
      expect(described_class.weeks_of(8)).to eq(2)
      expect(described_class.weeks_of(28)).to eq(4)
      expect(described_class.weeks_of(0)).to eq(1)
      expect(described_class.weeks_of(nil)).to eq(1)
    end
  end

  describe "#block_program_weeks_label" do
    it "labels a one-week slot with its week number" do
      expect(helper.block_program_weeks_label(0, 7)).to eq("Semana 1")
      expect(helper.block_program_weeks_label(14, 7)).to eq("Semana 3")
    end

    it "labels a longer slot with its week range, rounding the length up" do
      expect(helper.block_program_weeks_label(7, 28)).to eq("Semanas 2–5")
      expect(helper.block_program_weeks_label(0, 10)).to eq("Semanas 1–2")
    end

    it "treats a broken tree (no length) as one week" do
      expect(helper.block_program_weeks_label(21, nil)).to eq("Semana 4")
    end
  end

  describe "#block_metric_label" do
    it "names the duration by its unit and the rest by their sport metric" do
      expect(helper.block_metric_label("duration")).to eq(I18n.t("sports.metrics.duration_minutes"))
      expect(helper.block_metric_label("duration", unit: "seconds")).to eq(I18n.t("sports.metrics.work_seconds"))
      expect(helper.block_metric_label("rpe")).to eq(I18n.t("sports.metrics.rpe"))
    end
  end

  describe "#block_icon" do
    it "renders a known icon as a decorative svg and refuses an unknown one" do
      svg = Nokogiri::HTML.fragment(helper.block_icon(:trash)).at_css("svg")
      expect(svg["aria-hidden"]).to eq("true")
      expect(svg.css("path")).to be_present
      expect { helper.block_icon(:"<script>") }.to raise_error(KeyError)
    end
  end
end
