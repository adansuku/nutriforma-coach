# frozen_string_literal: true

# Fields of the public sign-up and invitation forms (NUTRI-100).
module AuthFormHelper
  # autofocus and ARIA of a field: after a refused submit the first invalid
  # one (`order` is the order on screen) takes the focus and points at the
  # error box (admins/shared/_form_errors); on a clean form, the first one.
  def auth_field_state(form, attribute, order:, hint_id: nil)
    invalid = form.errors[attribute].any?
    focused = order.find { |name| form.errors[name].any? } || order.first

    {
      autofocus: attribute == focused,
      aria: { invalid: invalid || nil, describedby: [ hint_id, ("form-errors" if invalid) ].compact.join(" ").presence }
    }
  end
end
