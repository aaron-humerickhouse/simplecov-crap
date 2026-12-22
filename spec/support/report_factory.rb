# frozen_string_literal: true

require "stringio"
require "tmpdir"
require "fileutils"

# Builds real Reports through the Analyzer for reporter specs.
module ReportFactory
  CALC_SOURCE = <<~RUBY
    class Calc
      def one
        1
      end
      def classify(n)
        if n.nil? then :none
        elsif n < 0 then :neg
        elsif n == 0 then :zero
        elsif n > 100 then :big
        else :small
        end
      end
    end
  RUBY
  CALC_LINES = [1, 1, 1, nil, 1, 0, 0, 0, 0, 0, nil, nil, nil].freeze

  module_function

  # files: { "relative/path.rb" => [source, lines] }
  def build(files: { "lib/calc.rb" => [CALC_SOURCE, CALC_LINES] }, skipped: [], config: nil)
    config ||= SimpleCov::Crap::Configuration.new
    Dir.mktmpdir do |root|
      inputs = files.map do |relative, (source, lines)|
        path = File.join(root, relative)
        FileUtils.mkdir_p(File.dirname(path))
        File.write(path, source)
        SimpleCov::Crap::FileInput.new(path: path, lines: lines)
      end
      SimpleCov::Crap::Analyzer.new(config: config, root: root, warn_io: StringIO.new)
                               .analyze(inputs: inputs, skipped: skipped)
    end
  end

  def calc_report(config: nil, skipped: [])
    build(config: config, skipped: skipped)
  end

  def empty_report(config: nil)
    build(files: { "lib/consts.rb" => ["X = 1\n", [1]] }, config: config)
  end
end
