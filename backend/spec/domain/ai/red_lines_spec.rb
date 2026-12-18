# frozen_string_literal: true

require "rails_helper"

# Clinical red lines of docs/06-microbiota applied to AI output (NUTRI-055).
RSpec.describe Ai::RedLines do
  [
    "Dieta baja en FODMAP", "Ideal si tienes SIBO", "Alivia el SII", "Good for IBS",
    "Diagnóstico de intolerancias", "Esta receta cura la inflamación", "Ayuda a curar el intestino",
    "Efecto curativo", "Para tratar la enfermedad celíaca", "Cures bloating",
    "Según tu test de microbiota", "Análisis de la microbiota", "Based on your microbiome test"
  ].each do |text|
    it "flags #{text.inspect}" do
      expect(described_class.violates?(text)).to be(true)
    end
  end

  [
    "Tostada con queso curado", "Jamón curado con tomate", "Sentadilla búlgara",
    "Bol de avena con kéfir (fermentado)", "Seguridad: consulta a tu médico si hay dolor"
  ].each do |text|
    it "accepts #{text.inspect}" do
      expect(described_class.violates?(text)).to be(false)
    end
  end

  it "is accent- and case-insensitive and ignores nils" do
    expect(described_class.violates?(nil, "DIAGNÓSTICO")).to be(true)
    expect(described_class.violations(nil, "")).to eq([])
  end
end
