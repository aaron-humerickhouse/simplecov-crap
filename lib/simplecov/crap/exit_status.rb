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

        def record_error(error, config)
          @error = error
          @config = config
        end

        def reset!
          @report = nil
          @config = nil
          @error = nil
        end

        def apply!(stderr: $stderr)
          return unless @config&.fail_on_threshold && final_process?

          message = failure_message
          return unless message

          stderr.puts("simplecov-crap: #{message}")
          Kernel.exit(FAILURE)
        end

        private

        # SimpleCov 0.22 formats in every parallel_tests worker but checks
        # its own thresholds only in the last; a worker's partial result
        # must not fail the build.
        def final_process?
          !SimpleCov.respond_to?(:final_result_process?) || SimpleCov.final_result_process?
        end

        def failure_message
          return "could not build the CRAP report (#{@error.class}: #{@error.message})" if @error

          "CRAP thresholds exceeded" if @report&.failing?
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
