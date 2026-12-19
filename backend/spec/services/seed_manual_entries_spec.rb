# frozen_string_literal: true

require "rails_helper"

RSpec.describe SeedManualEntries do
  around do |example|
    Dir.mktmpdir { |dir| @dir = dir; example.run }
  end

  def write(name, content)
    File.write(File.join(@dir, name), content)
  end

  def entry_file(title: "Motor", category: "training", position: "position: 2\n", body: "## Uno\n\nTexto")
    "---\ntitle: #{title}\ncategory: #{category}\n#{position}---\n\n#{body}\n"
  end

  it "creates one entry per file, keyed by file name" do
    write("rules-engine.md", entry_file)
    write("check-in.md", entry_file(title: "Check-in", position: ""))

    expect(described_class.call(directory: @dir).size).to eq(2)
    expect(ManualEntry.find_by(key: "rules-engine"))
      .to have_attributes(title: "Motor", category: "training", position: 2, body: "## Uno\n\nTexto")
    expect(ManualEntry.find_by(key: "check-in").position).to eq(0)
  end

  it "is idempotent and keeps what staff edited" do
    write("rules-engine.md", entry_file)
    described_class.call(directory: @dir)
    ManualEntry.find_by!(key: "rules-engine").update!(title: "Edited")

    expect(described_class.call(directory: @dir)).to be_empty
    expect(ManualEntry.pluck(:title)).to eq([ "Edited" ])
  end

  it "only adds the new files on a later run, never refreshing an existing entry" do
    write("rules-engine.md", entry_file)
    described_class.call(directory: @dir)
    original = ManualEntry.find_by!(key: "rules-engine")
    write("rules-engine.md", entry_file(title: "Changed in the repo", body: "New"))
    write("check-in.md", entry_file(title: "Check-in"))

    expect(described_class.call(directory: @dir).map(&:key)).to eq([ "check-in" ])
    expect(original.reload).to have_attributes(title: "Motor", body: "## Uno\n\nTexto")
    expect(ManualEntry.count).to eq(2)
  end

  it "leaves the entries written in the panel alone" do
    written = create(:manual_entry, key: nil, title: "Motor")
    write("rules-engine.md", entry_file)

    described_class.call(directory: @dir)

    expect(written.reload.key).to be_nil
    expect(ManualEntry.count).to eq(2)
  end

  it "rejects unparseable or unsafe front matter, naming the file" do
    [ "title: a: b", "title: !ruby/object:Object {}", "title: 2026-01-01" ].each do |header|
      write("bad.md", "---\n#{header}\ncategory: training\n---\n\nText\n")

      expect { described_class.call(directory: @dir) }.to raise_error(described_class::InvalidFile, /bad\.md/), header
    end
    expect(ManualEntry.count).to eq(0)
  end

  it "reads files saved with Windows line endings" do
    write("rules-engine.md", entry_file.gsub("\n", "\r\n"))

    described_class.call(directory: @dir)

    expect(ManualEntry.find_by!(key: "rules-engine")).to have_attributes(title: "Motor", category: "training", position: 2)
  end

  it "seeds a page for each built feature, with a title of its own" do
    described_class.call

    expect(ManualEntry.pluck(:key)).to include(
      "motor-nutricion", "motor-entreno", "check-in-ajuste", "sustituciones", "seguimiento", "catalogos",
      "biblioteca-bloques", "imagenes-estilos", "revision-ia", "usuarios-suscripciones", "cuentas-privacidad",
      "organizaciones-roles", "vinculo-entrenador-cliente", "calendario-cliente", "checkins-mensajes-avisos",
      "perfil-dietas-alergias", "lesiones-r11", "objetivos-fases", "pdf-plan", "modo-soporte", "manual-interno"
    )
    expect(ManualEntry.pluck(:title)).to eq(ManualEntry.pluck(:title).uniq)
    expect(ManualEntry.distinct.pluck(:category)).to match_array(ManualEntry::CATEGORIES)
  end

  it "brings back a deleted seeded entry" do
    write("rules-engine.md", entry_file)
    described_class.call(directory: @dir)
    ManualEntry.find_by!(key: "rules-engine").destroy!

    expect(described_class.call(directory: @dir).size).to eq(1)
  end

  it "names the broken file and creates nothing" do
    write("a.md", entry_file)
    write("b.md", entry_file(category: "nope"))

    expect { described_class.call(directory: @dir) }.to raise_error(described_class::InvalidFile, /b\.md/)
    expect(ManualEntry.count).to eq(0)
  end

  it "rejects a file without front matter" do
    write("a.md", "Just text")

    expect { described_class.call(directory: @dir) }.to raise_error(described_class::InvalidFile, /front matter/)
  end

  it "loads every real file in db/manual" do
    files = Dir.glob(described_class::DIRECTORY.join("*.md"))

    expect(described_class.call.map(&:key)).to match_array(files.map { |path| File.basename(path, ".md") })
  end

  it "runs from the manual:seed task" do
    Rails.application.load_tasks unless Rake::Task.task_defined?("manual:seed")
    allow(described_class).to receive(:call).and_return([])
    Rake::Task["manual:seed"].reenable

    expect { Rake::Task["manual:seed"].invoke }.to output(/0 entries created/).to_stdout
  end
end
