# frozen_string_literal: true

# NUTRI-114: small db/catalog folders written to a temporary directory, for
# the loader specs. `write_content("padel.yml" => { ... })` returns the
# folder; calling it again adds to (or replaces files of) the same one.
module CatalogContentHelpers
  def content_dir
    @content_dir ||= Dir.mktmpdir("catalog")
  end

  def write_content(files)
    files.each do |name, content|
      content = content.deep_stringify_keys.to_yaml unless content.is_a?(String)
      File.write(File.join(content_dir, name), content)
    end
    content_dir
  end

  def remove_content
    FileUtils.remove_entry(@content_dir) if @content_dir
  end
end

RSpec.configure do |config|
  config.include CatalogContentHelpers, file_path: %r{spec/services/catalog}
  config.after(file_path: %r{spec/services/catalog}) { remove_content }
end
