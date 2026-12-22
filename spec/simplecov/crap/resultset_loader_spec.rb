# frozen_string_literal: true

require "stringio"
require "json"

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

  context "with a project in a temp dir" do
    let(:project) { Dir.mktmpdir }
    let(:calc) { File.join(project, "lib", "calc.rb") }

    before do
      FileUtils.mkdir_p(File.dirname(calc))
      FileUtils.cp(File.join(fixture_root, "lib", "calc.rb"), calc)
    end

    after { FileUtils.remove_entry(project) }

    def write_resultset(data)
      path = File.join(project, "resultset.json")
      File.write(path, JSON.generate(data))
      path
    end

    def lines(hits)
      { "lines" => [nil, nil, 1, 1, nil, 1] + hits + [nil, nil, nil] }
    end

    it "combines coverage of different recorded paths that map to the same file" do
      # Two CI jobs checked out to different paths; each covered a different branch.
      path = write_resultset(
        "A" => { "timestamp" => 1, "coverage" => { "/m1/lib/calc.rb" => lines([1, 1, 0, 0, 0]) } },
        "B" => { "timestamp" => 1, "coverage" => { "/m2/lib/calc.rb" => lines([1, 0, 1, 0, 0]) } },
        "C" => { "timestamp" => 1, "coverage" => { "/m1/lib/calc.rb" => lines([0, 0, 0, 1, 0]),
                                                   "/m2/lib/calc.rb" => lines([0, 0, 0, 0, 1]) } }
      )
      prefixes = [["/m1", project], ["/m2", project]]
      inputs, skipped = described_class.load(paths: [path], root: project, prefixes: prefixes, warn_io: warn_io)
      expect(skipped).to eq([])
      expect(inputs.map(&:path)).to eq([calc])
      expect(inputs.first.lines[6..10]).to eq([2, 1, 1, 1, 1])
    end

    it "lists a missing source once, however many commands recorded it" do
      path = write_resultset(
        "A" => { "timestamp" => 1, "coverage" => { "/gone.rb" => { "lines" => [1] } } },
        "B" => { "timestamp" => 1, "coverage" => { "/gone.rb" => { "lines" => [1] } } }
      )
      _inputs, skipped = described_class.load(paths: [path], root: project, prefixes: [], warn_io: warn_io)
      expect(skipped.map(&:path)).to eq(["/gone.rb"])
    end

    it "includes tracked files that no process loaded (SimpleCov 1.x)" do
      unless defined?(SimpleCov::ResultMerger::UnloadedFiles)
        skip "SimpleCov #{SimpleCov::VERSION} doesn't record tracked files"
      end

      unloaded = File.join(project, "lib", "unloaded.rb")
      File.write(unloaded, "class Unloaded\n  def risky(x)\n    x ? 1 : 2\n  end\nend\n")
      path = write_resultset(
        "RSpec" => { "timestamp" => 1, "coverage" => { "/ci/lib/calc.rb" => lines([1, 1, 0, 0, 0]) },
                     "tracked_files" => ["/ci/lib/calc.rb", "/ci/lib/unloaded.rb"] }
      )
      inputs, = described_class.load(paths: [path], root: project, prefixes: [["/ci", project]], warn_io: warn_io)
      expect(inputs.map(&:path)).to contain_exactly(calc, unloaded)
      expect(inputs.find { |i| i.path == unloaded }.lines[2]).to eq(0)
    end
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
