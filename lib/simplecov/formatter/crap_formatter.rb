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
      # SimpleCov's MultiFormatter rescues formatter errors and only warns, so
      # an error is recorded first: with fail_on_threshold on, the run must
      # not pass just because the thresholds could not be checked.
      def format(result)
        config = SimpleCov::Crap.configuration
        config.validate!
        inputs = SimpleCov::Crap::InputBuilder.from_source_files(files: result.files)
        report = SimpleCov::Crap::Analyzer.new(config: config, root: SimpleCov.root).analyze(inputs: inputs)
        SimpleCov::Crap::Output.emit(report, config)
        SimpleCov::Crap::ExitStatus.record(report, config)
        report
      rescue StandardError => e
        SimpleCov::Crap::ExitStatus.record_error(e, config)
        raise
      end
    end
  end
end
