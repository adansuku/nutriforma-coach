# frozen_string_literal: true

module Library
  # A user's favorite library items (NUTRI-045). Per user, not per
  # organization; both operations are idempotent.
  module Favorites
    module_function

    def add(user, item)
      LibraryFavorite.find_or_create_by!(user: user, item: item)
    rescue ActiveRecord::RecordNotUnique
      # A concurrent request created it first: the end state is the same.
      LibraryFavorite.find_by!(user: user, item: item)
    end

    def remove(user, item)
      LibraryFavorite.where(user: user, item: item).delete_all
    end

    # Ids (a Set) of the given items that the user marked as favorite, in
    # one query. None without a user (staff support mode, NUTRI-075).
    def ids_for(user, items)
      items = Array(items)
      return Set.new if user.nil? || items.empty?

      LibraryFavorite.where(user: user, item_type: items.first.class.name, item_id: items.map(&:id))
                     .pluck(:item_id).to_set
    end
  end
end
