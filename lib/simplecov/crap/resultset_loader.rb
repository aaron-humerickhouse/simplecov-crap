# frozen_string_literal: true

require "json"

module SimpleCov
  module Crap
    class ResultsetError < StandardError; end

    # Loads stored .resultset.json files the way SimpleCov.collate does: every
    # command name in every file is merged and the merge timeout is ignored,
    # since this runs after the fact.
    module ResultsetLoader
      module_function

      # prefixes: [[old_prefix, new_prefix], ...] for results recorded elsewhere.
      # Returns [Array<FileInput>, Array<Skipped>].
      def load(paths:, root:, prefixes:, warn_io:)
        coverage = merge(paths)
        remapped, skipped = remap(coverage, prefixes, root, warn_io)
        [build_inputs(remapped, root), skipped]
      end

      def merge(paths)
        pairs = paths.map do |path|
          SimpleCov::ResultMerger.merge_valid_results(read(path), ignore_timeout: true)
        end
        _command_names, coverage = SimpleCov::ResultMerger.merge_coverage(*pairs)
        coverage || {}
      end

      def read(path)
        raise ResultsetError, "resultset not found: #{path}" unless File.file?(path)

        data = JSON.parse(File.read(path))
        raise ResultsetError, "invalid resultset (expected a JSON object): #{path}" unless data.is_a?(Hash)

        data
      rescue JSON::ParserError => e
        raise ResultsetError, "invalid resultset JSON in #{path}: #{e.message}"
      end

      def remap(coverage, prefixes, root, warn_io)
        skipped = []
        remapped = {}
        coverage.each do |path, data|
          local = apply_prefixes(path, prefixes)
          local = File.expand_path(local, root)
          if File.file?(local)
            remapped[local] = data
          else
            warn_io.puts("simplecov-crap: source not found, skipping #{path}")
            skipped << Skipped.new(path: path, reason: "source not found")
          end
        end
        [remapped, skipped]
      end

      def apply_prefixes(path, prefixes)
        prefixes.each do |old, new|
          old = old.chomp("/")
          return File.join(new, path.delete_prefix(old)) if path == old || path.start_with?("#{old}/")
        end
        path
      end

      # SimpleCov::Result applies the project's filters (relative to root) and
      # nocov-block handling, exactly as in a live run.
      def build_inputs(remapped, root)
        previous_root = SimpleCov.root
        SimpleCov.root(root)
        InputBuilder.from_source_files(files: SimpleCov::Result.new(remapped).files)
      ensure
        SimpleCov.root(previous_root)
      end
    end
  end
end
