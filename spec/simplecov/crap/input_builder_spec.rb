# frozen_string_literal: true

require "stringio"

RSpec.describe SimpleCov::Crap::InputBuilder do
  it "turns SimpleCov source files into inputs with skipped (nocov) lines made irrelevant" do
    Dir.mktmpdir do |dir|
      path = File.join(dir, "skip.rb")
      # SimpleCov 1.x deprecates the :nocov: token in favour of block comments.
      open_tag, close_tag = if Gem::Version.new(SimpleCov::VERSION) >= Gem::Version.new("1.0")
                              ["# simplecov:disable", "# simplecov:enable"]
                            else
                              ["# :nocov:", "# :nocov:"]
                            end
      File.write(path, <<~RUBY)
        class Skip
          def hidden
            #{open_tag}
            raise "never"
            #{close_tag}
          end
        end
      RUBY
      file = SimpleCov::SourceFile.new(path, { "lines" => [1, 1, nil, 0, nil, nil, nil] })

      inputs = described_class.from_source_files(files: [file])
      expect(inputs.map(&:path)).to eq([path])
      expect(inputs.first.lines[3]).to be_nil

      report = SimpleCov::Crap::Analyzer.new(config: SimpleCov::Crap::Configuration.new, root: dir,
                                             warn_io: StringIO.new).analyze(inputs: inputs)
      expect(report.files.first.method_scores.first.coverage).to eq(1.0)
    end
  end

  it "keeps hit counts for normal lines" do
    Dir.mktmpdir do |dir|
      path = File.join(dir, "plain.rb")
      File.write(path, "def a\n  1\nend\n")
      file = SimpleCov::SourceFile.new(path, { "lines" => [1, 0, nil] })
      expect(described_class.from_source_files(files: [file]).first.lines).to eq([1, 0, nil])
    end
  end

  it "collects method hit counts by start line when SimpleCov has method coverage" do
    skip "SimpleCov #{SimpleCov::VERSION} has no method coverage" unless SimpleCov::Crap.method_coverage_supported?

    Dir.mktmpdir do |dir|
      path = File.join(dir, "m.rb")
      File.write(path, "class M\n  def a = 1\n  def b = 2\nend\n")
      data = { "lines" => [1, 1, 1, nil], "methods" => { ["M", :a, 2, 2, 2, 13] => 4, ["M", :b, 3, 2, 3, 13] => 0 } }
      input = described_class.from_source_files(files: [SimpleCov::SourceFile.new(path, data)]).first
      expect(input.method_hits).to eq(2 => 4, 3 => 0)
    end
  end

  it "has no method hit counts without method coverage data" do
    Dir.mktmpdir do |dir|
      path = File.join(dir, "m.rb")
      File.write(path, "def a = 1\n")
      input = described_class.from_source_files(files: [SimpleCov::SourceFile.new(path, { "lines" => [1] })]).first
      expect(input.method_hits).to eq({})
    end
  end
end
