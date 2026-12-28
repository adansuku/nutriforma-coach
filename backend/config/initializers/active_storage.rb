# frozen_string_literal: true

# Active Storage (NUTRI-057): no screen uploads straight to storage. The image
# style form posts its reference images to the server, which checks their
# type, size and count before attaching them. The engine still draws its
# direct upload route, which would let anyone (signed in or not) create
# blobs and PUT arbitrary files into the storage volume, so it answers 404.
# The blob/proxy routes that show stored images stay as they are.
Rails.application.config.to_prepare do
  ActiveStorage::DirectUploadsController.before_action { head :not_found }
end
