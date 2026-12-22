# frozen_string_literal: true

module SimpleCov
  module Crap
    # Absolute path, SimpleCov line coverage (skipped lines already nil) and,
    # when SimpleCov collected method coverage, call counts by def start line
    # (nil for a method skipped by a nocov block).
    FileInput = Struct.new(:path, :lines, :method_hits, keyword_init: true)

    MethodScore = Struct.new(:name, :line, :end_line, :complexity, :coverage, :score, :crap_load, :crappy,
                             keyword_init: true)

    # source_lines feeds the HTML source view only; it is not serialized.
    FileScore = Struct.new(:path, :method_scores, :score, :crap_load, :violation, :source_lines, keyword_init: true)

    # reason is "parse error" or "source not found".
    Skipped = Struct.new(:path, :reason, keyword_init: true)

    Summary = Struct.new(:files, :method_count, :crappy_methods, :crap_percent, :crap_load, :total_crap, :average,
                         :max_score, :method_violations, :file_violations, :crap_percent_violation, keyword_init: true)

    Report = Struct.new(:files, :skipped, :summary, :config, :generated_at, keyword_init: true) do
      def failing?
        summary.method_violations.positive? || summary.file_violations.positive? || summary.crap_percent_violation
      end

      # [[FileScore, MethodScore], ...] for every crappy method, worst first.
      def crappy_methods
        files.flat_map { |file| file.method_scores.select(&:crappy).map { |method| [file, method] } }
             .sort_by { |(file, method)| [-method.score, file.path, method.line] }
      end

      def all_methods
        files.flat_map { |file| file.method_scores.map { |method| [file, method] } }
             .sort_by { |(file, method)| [-method.score, file.path, method.line] }
      end
    end
  end
end
