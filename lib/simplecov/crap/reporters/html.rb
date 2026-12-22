# frozen_string_literal: true

require "erb"
require "fileutils"

module SimpleCov
  module Crap
    module Reporters
      # Single self-contained HTML page: summary, sortable tables, source views.
      class Html
        FILENAME = "index.html"
        TEMPLATE = File.join(__dir__, "templates", "index.html.erb")
        LOW_MAX = 10

        FILE_SCORE_WORDS = {
          sum: "the sum of its method scores",
          average: "the average of its method scores",
          max: "its highest method score"
        }.freeze

        def self.band(score, threshold)
          return "low" if score <= LOW_MAX
          return "high" if threshold && score >= threshold

          "medium"
        end

        def initialize(report)
          @report = report
        end

        def render
          ERB.new(File.read(TEMPLATE, encoding: "UTF-8"), trim_mode: "-").result(binding)
        end

        def write(dir)
          FileUtils.mkdir_p(dir)
          path = File.join(dir, FILENAME)
          File.write(path, render)
          path
        end

        private

        attr_reader :report

        def h(value)
          ERB::Util.html_escape(value.to_s)
        end

        def band(score)
          self.class.band(score, report.config.method_threshold)
        end

        # Summary cards, each with the tooltip text that explains it.
        def summary_cards
          s = report.summary
          [
            card("methods", "Methods", s.method_count, false,
                 "Methods found in the covered files. Code outside a method isn't scored."),
            card("crappy", "Crappy methods", s.crappy_methods, s.crappy_methods.positive?,
                 "Methods scoring at or above the method threshold (#{num(threshold)}). " \
                 "Each one is a violation."),
            card("crap-percent", "CRAP %", s.crap_percent, s.crap_percent_violation, crap_percent_tip),
            card("crap-load", "CRAP load", s.crap_load, false,
                 "Rough effort to bring crappy methods under the threshold. Each crappy method adds " \
                 "complexity × (1 − coverage) + complexity ÷ #{num(threshold)}: tests still to write, plus " \
                 "a share for splitting it up. Methods under the threshold add nothing."),
            card("total-crap", "Total CRAP", s.total_crap, false,
                 "The sum of every method's score. It grows with the codebase, so compare it between runs " \
                 "rather than against a fixed number."),
            card("worst", "Worst method", s.max_score, false, worst_tip),
            card("file-violations", "File violations", s.file_violations, s.file_violations.positive?,
                 file_violations_tip)
          ]
        end

        def card(id, label, value, bad, tip)
          { id: "tip-#{id}", label: label, value: value, bad: bad, tip: tip }
        end

        def threshold
          report.config.method_threshold
        end

        def crap_percent_tip
          limit = report.config.crap_percent_threshold
          rule = limit ? "Fails when CRAP % is above #{num(limit)}." : "No CRAP % threshold is set."
          "The share of methods that are crappy: crappy methods ÷ methods × 100. #{rule}"
        end

        def worst_tip
          file, method = report.all_methods.first
          return "The highest method score. No methods were found." unless method

          "The highest method score: #{method.name} (#{file.path}:#{method.line})."
        end

        def file_violations_tip
          config = report.config
          words = FILE_SCORE_WORDS.fetch(config.file_score)
          return "No file threshold is set. A file's score is #{words}." unless config.file_threshold

          "Files scoring above the file threshold (#{num(config.file_threshold)}). " \
            "A file's score is #{words}."
        end

        # 30.0 reads as 30; other numbers as they are.
        def num(value)
          value.is_a?(Numeric) && value == value.to_i ? value.to_i.to_s : value.to_s
        end

        def percent(fraction)
          "#{(fraction * 100).round(1)}%"
        end

        def file_index
          @file_index ||= report.files.each_with_index.to_h { |file, i| [file.path, i] }
        end

        # line number => [:def, MethodScore] or [:body, MethodScore]; nested defs win.
        def line_marks(file)
          marks = {}
          file.method_scores.sort_by { |m| [m.line, -m.end_line] }.each do |method|
            (method.line..method.end_line).each { |n| marks[n] = [:body, method] }
            marks[method.line] = [:def, method]
          end
          marks
        end

        def line_class(mark)
          return "line" unless mark

          kind, method = mark
          kind == :def ? "line #{band(method.score)}" : "line body-#{band(method.score)}"
        end
      end
    end
  end
end
