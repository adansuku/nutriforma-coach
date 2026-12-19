# frozen_string_literal: true

require "rails_helper"

# NUTRI-114: reading a db/catalog folder; every error names file and entry.
RSpec.describe Catalog::ContentFiles do
  def entries(dir = content_dir)
    described_class.new(dir, list: "templates", id: "key", fields: %w[key name slots]).entries
  end

  def invalid(*fragments)
    raise_error(Catalog::InvalidContent) { |error| fragments.each { |fragment| expect(error.message).to include(fragment) } }
  end

  it "lists the entries of every file in name order, with the file's sport" do
    write_content("b.yml" => { sport: "padel", templates: [ { key: "two" }, { key: "three" } ] },
                  "a.yml" => { templates: [ { key: "one", name: "Uno" } ] })

    expect(entries.map { |entry| [ entry.file, entry.sport, entry.key ] })
      .to eq([ [ "a.yml", nil, "one" ], [ "b.yml", "padel", "two" ], [ "b.yml", "padel", "three" ] ])
    expect(entries.first["name"]).to eq("Uno")
  end

  it "is empty for an empty or a missing folder" do
    expect(entries).to eq([])
    expect(entries(File.join(content_dir, "nope"))).to eq([])
  end

  it "refuses broken YAML and Ruby objects" do
    write_content("bad.yml" => "templates: [")
    expect { entries }.to invalid("bad.yml")

    write_content("bad.yml" => "templates:\n  - key: !ruby/object:Object {}\n")
    expect { entries }.to invalid("bad.yml")
  end

  it "refuses a file without its list or with other top-level keys" do
    [ "", "- a", { sport: "padel" }, { templates: "x" }, { templates: [], exercises: [] } ].each do |content|
      write_content("bad.yml" => content)
      expect { entries }.to invalid("bad.yml", "templates")
    end
  end

  it "refuses an entry without its id, with unknown fields or an id used twice" do
    write_content("a.yml" => { templates: [ { name: "Sin clave" } ] })
    expect { entries }.to invalid("a.yml", "`key`")

    write_content("a.yml" => { templates: [ { key: "one", nombre: "x" } ] })
    expect { entries }.to invalid("a.yml", "one", "nombre")

    write_content("a.yml" => { templates: [ { key: "one" } ] }, "b.yml" => { templates: [ { key: "one" } ] })
    expect { entries }.to invalid("b.yml", "one", "a.yml")
  end
end
