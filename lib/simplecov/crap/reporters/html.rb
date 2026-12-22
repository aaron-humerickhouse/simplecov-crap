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
