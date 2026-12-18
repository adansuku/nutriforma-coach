# frozen_string_literal: true

require "rails_helper"

# NUTRI-103: the texts that backoffice_panel_i18n_spec.rb does not cover. Most
# of them are looked up with a key built at run time, or only show in an error.
RSpec.describe "Password recovery and web account i18n" do
  # { "path.of.the.key" => its variables }
  def leaves(tree, prefix = nil)
    tree.each_with_object({}) do |(key, value), found|
      path = [ prefix, key ].compact.join(".")
      value.is_a?(Hash) ? found.merge!(leaves(value, path)) : found[path] = value.to_s.scan(/%\{\w+\}/).sort
    end
  end

  %w[password_reset activemodel backoffice.auth backoffice.panel.account backoffice.panel.settings].each do |root|
    it "has the same #{root} keys, with the same variables, in es and en" do
      es = leaves(I18n.t(root, locale: :es))

      expect(es).not_to be_empty
      expect(es).to eq(leaves(I18n.t(root, locale: :en)))
    end
  end

  it "words every error that the account and organization forms can show" do
    errors = {
      "backoffice.panel.account.errors" => {
        name: %w[blank invalid], email: %w[blank invalid taken], current_password: %w[blank invalid],
        password: %w[blank invalid too_short too_long], password_confirmation: %w[confirmation]
      },
      "backoffice.panel.settings.organization_name_errors" => { name: %w[blank invalid too_long] }
    }
    keys = errors.flat_map { |scope, fields| fields.flat_map { |field, types| types.map { |type| "#{scope}.#{field}.#{type}" } } }

    %i[es en].each { |locale| expect(keys.reject { |key| I18n.exists?(key, locale) }).to be_empty }
  end
end
