# frozen_string_literal: true

module SimpleCov
  module Formatter
    # SimpleCov formatter that scores methods and writes CRAP reports.
    #
    #   SimpleCov.formatter = SimpleCov::Formatter::MultiFormatter.new([
    #     SimpleCov::Formatter::HTMLFormatter,
    #     SimpleCov::Formatter::CrapFormatter
    #   ])
    class CrapFormatter
      def format(result)
        config = SimpleCov::Crap.configuration.validate!
        inputs = SimpleCov::Crap::InputBuilder.from_source_files(files: result.files)
        report = SimpleCov::Crap::Analyzer.new(config: config, root: SimpleCov.root).analyze(inputs: inputs)
        SimpleCov::Crap::Output.emit(report, config)
        SimpleCov::Crap::ExitStatus.record(report, config)
        report
      end
    end
  end
end
