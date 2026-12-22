# frozen_string_literal: true

module SimpleCov
  module Crap
    # Writes the configured report formats.
    module Output
      module_function

      def emit(report, config, stdout: $stdout, output_dir: config.resolved_output_dir)
        written = []
        written << Reporters::Html.new(report).write(output_dir) if config.formats.include?(:html)
        written << Reporters::Json.new(report).write(output_dir) if config.formats.include?(:json)
        if config.formats.include?(:cli)
          stdout.print(Reporters::Cli.new(report, color: Reporters::Cli.color?(stdout), limit: config.cli_limit).render)
        end
        stdout.puts("CRAP report written to #{output_dir}") if written.any?
        written
      end
    end
  end
end
