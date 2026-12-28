# frozen_string_literal: true

# Lets specs compound "raises X and does not change Y" expectations.
RSpec::Matchers.define_negated_matcher :not_change, :change
