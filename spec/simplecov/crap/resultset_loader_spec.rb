# frozen_string_literal: true

require "stringio"

RSpec.describe SimpleCov::Crap::ResultsetLoader do
  let(:fixture_root) { File.join(FixtureRunner::FIXTURES, "resultset") }
  let(:resultset) { File.join(fixture_root, "coverage", ".resultset.json") }
  let(:warn_io) { StringIO.new }

  def load(prefixes: [["/ci/build", fixture_root]], paths: [resultset])
    described_class.load(paths: paths, root: fixture_root, prefixes: prefixes, warn_io: warn_io)
  end

  it "merges every command in the resultset, ignoring the merge timeout, after remapping paths" do
    inputs, skipped = load
    expect(skipped).to eq([])
    expect(inputs.map(&:path)).to eq([File.join(fixture_root, "lib", "calc.rb")])
    # Line 7 is covered only by the Minitest run; line 9 by neither.
    expect(inputs.first.lines[6]).to eq(1)
    expect(inputs.first.lines[8]).to eq(0)
  end

  it "merges several resultset files" do
    inputs, = load(paths: [resultset, resultset])
    expect(inputs.first.lines[6]).to eq(2)
  end

  it "skips and warns about sources that can't be found" do
    inputs, skipped = load(prefixes: [])
    expect(inputs).to eq([])
    expect(skipped.map(&:to_h)).to eq([{ path: "/ci/build/lib/calc.rb", reason: "source not found" }])
    expect(warn_io.string).to include("/ci/build/lib/calc.rb")
  end

  it "restores SimpleCov.root afterwards" do
    before = SimpleCov.root
    load
    expect(SimpleCov.root).to eq(before)
  end

  it "raises ResultsetError for a missing file" do
    expect { load(paths: ["/nope/.resultset.json"]) }
      .to raise_error(SimpleCov::Crap::ResultsetError, %r{/nope/\.resultset\.json})
  end

  it "raises ResultsetError for invalid JSON" do
    Dir.mktmpdir do |dir|
      bad = File.join(dir, ".resultset.json")
      File.write(bad, "{not json")
      expect { load(paths: [bad]) }.to raise_error(SimpleCov::Crap::ResultsetError, /invalid/)
    end
  end
end
