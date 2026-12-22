# frozen_string_literal: true

require "json"
require "fileutils"

module SimpleCov
  module Crap
    module Reporters
      # Machine-readable report: crap.json.
      class Json
        SCHEMA_VERSION = 1
        FILENAME = "crap.json"

        def initialize(report)
          @report = report
        end

        def to_h
          {
            "schema_version" => SCHEMA_VERSION,
            "generated_at" => @report.generated_at.utc.strftime("%Y-%m-%dT%H:%M:%SZ"),
            "thresholds" => thresholds,
            "skipped" => @report.skipped.map { |s| { "path" => s.path, "reason" => s.reason } },
            "summary" => summary,
            "files" => @report.files.map { |file| file_hash(file) }
          }
        end

        def render
          "#{::JSON.pretty_generate(to_h)}\n"
        end

        def write(dir)
          FileUtils.mkdir_p(dir)
          path = File.join(dir, FILENAME)
          File.write(path, render)
          path
        end

        private

        def thresholds
          config = @report.config
          {
            "method" => config.method_threshold,
            "file" => config.file_threshold,
            "file_score" => config.file_score.to_s,
            "crap_percent" => config.crap_percent_threshold
          }
        end

        def summary
          s = @report.summary
          {
            "files" => s.files, "methods" => s.method_count, "crappy_methods" => s.crappy_methods,
            "crap_percent" => s.crap_percent, "crap_load" => s.crap_load, "total_crap" => s.total_crap,
            "average" => s.average, "max" => s.max_score, "method_violations" => s.method_violations,
            "file_violations" => s.file_violations, "crap_percent_violation" => s.crap_percent_violation
          }
        end

        def file_hash(file)
          {
            "path" => file.path, "score" => file.score, "crap_load" => file.crap_load,
            "violation" => file.violation, "methods" => file.method_scores.map { |m| method_hash(m) }
          }
        end

        def method_hash(method)
          {
            "name" => method.name, "line" => method.line, "end_line" => method.end_line,
            "complexity" => method.complexity, "coverage" => method.coverage, "score" => method.score,
            "crap_load" => method.crap_load, "violation" => method.crappy
          }
        end
      end
    end
  end
end
