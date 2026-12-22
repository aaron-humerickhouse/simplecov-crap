# frozen_string_literal: true

module SimpleCov
  module Crap
    # Per-method line coverage from SimpleCov's line array.
    #
    # lines[0] is line 1. nil (or a missing index) means the line is not
    # relevant. The def line is executed when the file loads, so it is not
    # counted; the end line is not body. A single-line method's only line is
    # hit once at load time, so it counts as covered only at 2+ hits.
    module CoverageCalculator
      LOAD_HITS = 1

      module_function

      def coverage(lines:, method:)
        return single_line_coverage(lines, method) if method.single_line?

        counts = body_lines(method).map { |line| lines[line - 1] }.compact
        return 1.0 if counts.empty?

        counts.count(&:positive?).to_f / counts.size
      end

      def body_lines(method)
        last = method.endless ? method.end_line : method.end_line - 1
        ((method.start_line + 1)..last).reject do |line|
          method.excluded_ranges.any? { |range| range.cover?(line) }
        end
      end

      def single_line_coverage(lines, method)
        hits = lines[method.start_line - 1]
        return 1.0 if hits.nil?

        hits > LOAD_HITS ? 1.0 : 0.0
      end
    end
  end
end
