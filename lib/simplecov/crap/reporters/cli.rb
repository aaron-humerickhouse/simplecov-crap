# frozen_string_literal: true

module SimpleCov
  module Crap
    module Reporters
      # Human-readable report for a terminal or CI log.
      class Cli
        RED = "\e[31m"
        RESET = "\e[0m"
        NAME_WIDTH = 60

        def self.color?(io, env = ENV)
          io.respond_to?(:tty?) && io.tty? && env["NO_COLOR"].to_s.empty?
        end

        def initialize(report, color: false, limit: 20)
          @report = report
          @color = color
          @limit = limit
        end

        def render
          sections = [summary_block, table]
          sections << violations_block if @report.failing?
          sections << skipped_block if @report.skipped.any?
          "#{sections.join("\n")}\n"
        end

        private

        def summary_block
          s = @report.summary
          [
            "CRAP report",
            "  Methods: #{s.method_count}   Crappy methods: #{s.crappy_methods}   CRAP %: #{s.crap_percent}",
            "  CRAP load: #{s.crap_load}   Total CRAP: #{s.total_crap}   " \
            "Average CRAP: #{s.average}   Max CRAP: #{s.max_score}",
            ""
          ].join("\n")
        end

        def table
          rows = @report.all_methods
          return "  No methods found.\n" if rows.empty?

          lines = [format_row("Score", "Complexity", "Coverage", "Method", "Location")]
          rows.first(@limit).each do |file, method|
            line = format_row(method.score, method.complexity, "#{(method.coverage * 100).round(1)}%",
                              truncate(method.name), "#{file.path}:#{method.line}")
            lines << (method.crappy && @color ? "#{RED}#{line}#{RESET}" : line)
          end
          hidden = rows.size - @limit
          more = "  … #{hidden} more method(s) not shown (raise cli_limit or see the HTML/JSON report)"
          lines << more if hidden.positive?
          "#{lines.join("\n")}\n"
        end

        def format_row(score, complexity, coverage, name, location)
          "  #{score.to_s.rjust(8)}  #{complexity.to_s.rjust(10)}  #{coverage.to_s.rjust(8)}  " \
            "#{name.to_s.ljust(NAME_WIDTH)}  #{location}"
        end

        def truncate(name)
          name.length > NAME_WIDTH ? "#{name[0, NAME_WIDTH - 1]}…" : name
        end

        def violations_block
          config = @report.config
          lines = ["Violations"]
          @report.crappy_methods.each do |file, method|
            location = "#{file.path}:#{method.line}"
            lines << "  method #{method.name} (#{location}) #{method.score} >= #{config.method_threshold}"
          end
          @report.files.select(&:violation).each do |file|
            lines << "  file #{file.path} #{file.score} > #{config.file_threshold}"
          end
          if @report.summary.crap_percent_violation
            lines << "  CRAP % #{@report.summary.crap_percent} > #{config.crap_percent_threshold}"
          end
          "#{lines.join("\n")}\n"
        end

        def skipped_block
          lines = ["Skipped"] + @report.skipped.map { |s| "  #{s.path} (#{s.reason})" }
          "#{lines.join("\n")}\n"
        end
      end
    end
  end
end
