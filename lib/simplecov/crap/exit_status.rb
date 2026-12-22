# frozen_string_literal: true

module SimpleCov
  module Crap
    # Optional CI failure, applied after SimpleCov finishes its own exit tasks.
    #
    # SimpleCov calls Kernel.exit inside run_exit_tasks! when the test run
    # already failed or minimum coverage failed; that raises before our hook
    # runs, so a failing status is never replaced. The hook only acts when
    # SimpleCov finished cleanly.
    module ExitStatus
      FAILURE = 1

      class << self
        def record(report, config)
          @report = report
          @config = config
        end

        def reset!
          @report = nil
          @config = nil
        end

        def apply!(stderr: $stderr)
          return unless @report && @config&.fail_on_threshold && @report.failing?

          stderr.puts("simplecov-crap: CRAP thresholds exceeded")
          Kernel.exit(FAILURE)
        end
      end

      # Prepended to SimpleCov's singleton class. run_exit_tasks! takes no
      # arguments in SimpleCov 0.22 and an optional exit status in 1.x; the
      # bare super forwards whatever was given.
      module Hook
        def run_exit_tasks!(*)
          super
          SimpleCov::Crap::ExitStatus.apply!
        end
      end
    end
  end
end
