# frozen_string_literal: true

module SimpleCov
  module Crap
    # One method definition found in a source file.
    #
    # excluded_ranges holds the line ranges of nested defs, which are scored
    # on their own and must not count toward this method's coverage.
    MethodRecord = Struct.new(:name, :start_line, :end_line, :complexity, :endless, :excluded_ranges,
                              keyword_init: true) do
      def single_line?
        start_line == end_line
      end
    end

    class ParseError < StandardError; end
  end
end
