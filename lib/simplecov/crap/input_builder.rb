# frozen_string_literal: true

module SimpleCov
  module Crap
    # Converts SimpleCov::SourceFile objects into Analyzer inputs.
    module InputBuilder
      module_function

      # Lines inside :nocov: blocks become nil, so they don't count either way.
      def from_source_files(files:)
        files.map do |file|
          lines = file.lines.map { |line| line.skipped? ? nil : line.coverage }
          FileInput.new(path: file.filename, lines: lines, method_hits: method_hits(file))
        end
      end

      # SimpleCov 1.x exposes method coverage (enable_coverage :method) as
      # SourceFile#methods; 0.22 has none (there, #methods is Object#methods).
      def method_hits(file)
        return {} unless file.respond_to?(:covered_methods) && file.coverage_data.key?("methods")

        file.methods.each_with_object({}) do |method, hits|
          next unless method.start_line

          calls = method.skipped? ? nil : method.coverage
          hits[method.start_line] = [hits[method.start_line], calls].compact.max
        end
      end
    end
  end
end
