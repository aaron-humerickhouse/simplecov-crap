# frozen_string_literal: true

require "optparse"

module SimpleCov
  module Crap
    # `simplecov-crap`: CRAP reports from stored SimpleCov resultsets.
    class CLI
      OK = 0
      THRESHOLD_EXCEEDED = 1
      USAGE_ERROR = 2

      def initialize(argv, stdout: $stdout, stderr: $stderr)
        @argv = argv.dup
        @stdout = stdout
        @stderr = stderr
      end

      # exe/simplecov-crap sets SimpleCov.external_at_exit before calling this,
      # so a project's .simplecov that starts SimpleCov can't run exit tasks.
      def run
        options = parse
        return OK if options[:exit]

        execute(options)
      rescue OptionParser::ParseError, ArgumentError, ResultsetError => e
        @stderr.puts("simplecov-crap: #{e.message}")
        @stderr.puts("Run simplecov-crap --help for usage.") if e.is_a?(OptionParser::ParseError)
        USAGE_ERROR
      end

      private

      def execute(options)
        root = File.expand_path(options[:root])
        config = options[:config]
        config.output_dir = File.expand_path(options[:output] || File.join(root, "coverage", "crap"))
        config.validate!

        resultsets = options[:resultsets]
        resultsets = [File.join(root, "coverage", ".resultset.json")] if resultsets.empty?
        inputs, skipped = ResultsetLoader.load(paths: resultsets.map { |p| File.expand_path(p) }, root: root,
                                               prefixes: options[:prefixes], warn_io: @stderr)
        report = Analyzer.new(config: config, root: root, warn_io: @stderr).analyze(inputs: inputs, skipped: skipped)
        Output.emit(report, config, stdout: @stdout)

        return OK unless config.fail_on_threshold && report.failing?

        @stderr.puts("simplecov-crap: CRAP thresholds exceeded")
        THRESHOLD_EXCEEDED
      end

      def parse
        options = { root: Dir.pwd, resultsets: [], prefixes: [], output: nil, config: Configuration.new }
        parser(options).parse!(@argv)
        raise OptionParser::InvalidArgument, "unexpected argument(s): #{@argv.join(' ')}" if @argv.any?

        options
      end

      def parser(options)
        OptionParser.new do |o|
          o.banner = "Usage: simplecov-crap [options]"
          o.separator ""
          o.separator "Writes CRAP reports from stored SimpleCov .resultset.json files."
          o.separator ""
          input_options(o, options)
          threshold_options(o, options[:config])
          output_options(o, options)
        end
      end

      def input_options(opts, options)
        opts.on("--resultset PATH", "Resultset to read; repeatable (default: <root>/coverage/.resultset.json)") do |v|
          options[:resultsets] << v
        end
        opts.on("--root DIR", "Project root (default: current directory)") { |v| options[:root] = v }
        opts.on("--path-prefix OLD=NEW", "Rewrite paths recorded under OLD to NEW; repeatable") do |v|
          old, new = v.split("=", 2)
          raise OptionParser::InvalidArgument, "--path-prefix expects OLD=NEW, got #{v}" if new.nil? || old.empty?

          options[:prefixes] << [old, new]
        end
      end

      def threshold_options(opts, config)
        opts.on("--method-threshold N", Float, "Methods at or above N are crappy (default: 30)") do |v|
          config.method_threshold = v
        end
        opts.on("--file-threshold N", Float, "Files above N are violations (default: off)") do |v|
          config.file_threshold = v
        end
        opts.on("--file-score KIND", "File score: sum, average or max (default: sum)") { |v| config.file_score = v }
        opts.on("--crap-percent-threshold P", Float, "Fail when CRAP % is above P (default: off)") do |v|
          config.crap_percent_threshold = v
        end
        opts.on("--fail", "Exit 1 when any threshold is exceeded") { config.fail_on_threshold = true }
      end

      def output_options(opts, options)
        config = options[:config]
        opts.on("--format LIST", Array, "Comma-separated: cli,html,json (default: all)") { |v| config.formats = v }
        opts.on("--output DIR", "Where to write HTML/JSON (default: <root>/coverage/crap)") { |v| options[:output] = v }
        opts.on("--limit N", Integer, "Rows in the terminal table (default: 20)") { |v| config.cli_limit = v }
        opts.on("--version", "Print the version") do
          @stdout.puts("simplecov-crap #{VERSION}")
          options[:exit] = true
        end
        opts.on("-h", "--help", "Print this help") do
          @stdout.puts(opts)
          options[:exit] = true
        end
      end
    end
  end
end
