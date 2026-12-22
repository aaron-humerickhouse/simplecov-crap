# frozen_string_literal: true

require "pathname"

module SimpleCov
  module Crap
    # Turns source files plus coverage into a scored Report.
    class Analyzer
      def initialize(config:, root:, warn_io: $stderr)
        @config = config
        @root = Pathname.new(File.expand_path(root))
        @warn_io = warn_io
      end

      def analyze(inputs:, skipped: [])
        skipped = skipped.dup
        files = inputs.filter_map { |input| score_file(input, skipped) }
                      .sort_by { |file| [-file.score, file.path] }
        Report.new(files: files, skipped: skipped, summary: summarize(files), config: @config,
                   generated_at: Time.now.utc)
      end

      private

      def score_file(input, skipped)
        path = relative(input.path)
        source = File.read(input.path, encoding: "UTF-8").scrub
        records = MethodExtractor.extract(source: source, path: path)
        methods = records.map { |record| score_method(record, input) }
        file_score = aggregate(methods.map(&:score))
        FileScore.new(path: path, method_scores: methods, score: file_score.round(2),
                      crap_load: methods.sum(&:crap_load).round(2),
                      violation: Thresholds.file_violation?(file_score, @config.file_threshold),
                      source_lines: source.lines.map(&:chomp))
      rescue ParseError => e
        @warn_io.puts("simplecov-crap: skipping #{path} (parse error: #{e.message})")
        skipped << Skipped.new(path: path, reason: "parse error")
        nil
      end

      def score_method(record, input)
        coverage = CoverageCalculator.coverage(lines: input.lines, method: record, method_hits: input.method_hits)
        score = Score.crap(record.complexity, coverage)
        MethodScore.new(
          name: record.name, line: record.start_line, end_line: record.end_line, complexity: record.complexity,
          coverage: coverage.round(2), score: score.round(2),
          crap_load: Score.crap_load(record.complexity, coverage, @config.method_threshold).round(2),
          crappy: Thresholds.method_violation?(score, @config.method_threshold)
        )
      end

      def aggregate(scores)
        return 0.0 if scores.empty?

        case @config.file_score
        when :average then mean(scores)
        when :max then scores.max
        else scores.sum
        end
      end

      def summarize(files)
        methods = files.flat_map(&:method_scores)
        scores = methods.map(&:score)
        crappy = methods.count(&:crappy)
        percent = percent_of(crappy, methods.size)
        Summary.new(
          files: files.size, method_count: methods.size, crappy_methods: crappy, crap_percent: percent.round(2),
          crap_load: methods.sum(&:crap_load).round(2), total_crap: scores.sum.round(2),
          average: mean(scores).round(2), max_score: (scores.max || 0.0).round(2),
          method_violations: crappy, file_violations: files.count(&:violation),
          crap_percent_violation: Thresholds.crap_percent_violation?(percent, @config.crap_percent_threshold)
        )
      end

      def percent_of(part, whole)
        whole.zero? ? 0.0 : part * 100.0 / whole
      end

      def mean(values)
        values.empty? ? 0.0 : values.sum / values.size
      end

      def relative(path)
        Pathname.new(File.expand_path(path)).relative_path_from(@root).to_s
      rescue ArgumentError
        path
      end
    end
  end
end
