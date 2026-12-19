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
