# frozen_string_literal: true

module SimpleCov
  module Crap
    # Per-method line coverage from SimpleCov's line array.
    #
    # lines[0] is line 1. nil (or a missing index) means the line is not
    # relevant. The def line is executed when the file loads, so it is not
    # counted; the end line is not body.
    #
    # A single-line method has no separate body line. With method coverage
    # (method_hits: start line => call count) it is covered iff it was called.
    # Without it, `def x; ...; end` is hit once at load and again on each call,
    # so it counts as covered at 2+ hits; an endless `def x = ...` line is
    # never re-counted by Ruby, so it can't be measured and counts as covered.
    module CoverageCalculator
      LOAD_HITS = 1

      module_function

      def coverage(lines:, method:, method_hits: nil)
        return single_line_coverage(lines, method, method_hits || {}) if method.single_line?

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

      def single_line_coverage(lines, method, method_hits)
        if method_hits.key?(method.start_line)
          calls = method_hits[method.start_line]
          return calls.nil? || calls.positive? ? 1.0 : 0.0
        end

        hits = lines[method.start_line - 1]
        return 1.0 if hits.nil? || method.endless

        hits > LOAD_HITS ? 1.0 : 0.0
      end
    end
  end
end
