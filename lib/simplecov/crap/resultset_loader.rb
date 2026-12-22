# frozen_string_literal: true

require "json"
require "set"

module SimpleCov
  module Crap
    class ResultsetError < StandardError; end

    # Loads stored .resultset.json files the way SimpleCov.collate does: every
    # command name in every file is merged and the merge timeout is ignored,
    # since this runs after the fact.
    #
    # Recorded paths are mapped to local files before merging, so two CI jobs
    # whose checkouts lived at different paths combine into one file.
    module ResultsetLoader
      module_function

      # prefixes: [[old_prefix, new_prefix], ...] for results recorded elsewhere.
      # Returns [Array<FileInput>, Array<Skipped>].
      def load(paths:, root:, prefixes:, warn_io:)
        state = { root: root, prefixes: prefixes, warn_io: warn_io, skipped: {}, tracked: Set.new }
        pairs = paths.map do |path|
          SimpleCov::ResultMerger.merge_valid_results(localize(read(path), state), ignore_timeout: true)
        end
        _command_names, coverage = SimpleCov::ResultMerger.merge_coverage(*pairs)
        coverage = inject_unloaded(coverage || {}, state[:tracked])
        [build_inputs(coverage, root), state[:skipped].values]
      end

      def read(path)
        raise ResultsetError, "resultset not found: #{path}" unless File.file?(path)

        data = JSON.parse(File.read(path))
        raise ResultsetError, "invalid resultset (expected a JSON object): #{path}" unless data.is_a?(Hash)

        data
      rescue JSON::ParserError => e
        raise ResultsetError, "invalid resultset JSON in #{path}: #{e.message}"
      end

      # Rewrites each command's coverage keys to local paths. When two recorded
      # paths in one command land on the same local file, the second goes to
      # an extra command entry so the merge combines them instead of one
      # overwriting the other.
      def localize(results, state)
        results.each_with_object({}) do |(command, entry), out|
          buckets = localize_coverage(entry.fetch("coverage", {}), state)
          collect_tracked(entry, state)
          buckets.each_with_index do |coverage, index|
            out[index.zero? ? command : "#{command} (#{index + 1})"] = entry.merge("coverage" => coverage)
          end
        end
      end

      def localize_coverage(coverage, state)
        buckets = [{}]
        coverage.each do |recorded, data|
          local = local_path(recorded, state)
          unless local
            skip_missing(recorded, state)
            next
          end
          bucket = buckets.find { |candidate| !candidate.key?(local) } || (buckets << {}).last
          bucket[local] = data
        end
        buckets
      end

      # SimpleCov 1.x records every tracked path, loaded or not, so a merge can
      # add the never-loaded ones (with zero coverage). 0.22 has no such list.
      def collect_tracked(entry, state)
        Array(entry["tracked_files"]).each do |recorded|
          local = local_path(recorded, state)
          state[:tracked] << local if local
        end
      end

      def inject_unloaded(coverage, tracked)
        return coverage if tracked.empty? || !defined?(SimpleCov::ResultMerger::UnloadedFiles)

        SimpleCov::ResultMerger::UnloadedFiles.inject(coverage, tracked).first
      end

      def local_path(recorded, state)
        local = File.expand_path(apply_prefixes(recorded, state[:prefixes]), state[:root])
        local if File.file?(local)
      end

      def skip_missing(recorded, state)
        return if state[:skipped].key?(recorded)

        state[:warn_io].puts("simplecov-crap: source not found, skipping #{recorded}")
        state[:skipped][recorded] = Skipped.new(path: recorded, reason: "source not found")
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
      def build_inputs(coverage, root)
        previous_root = SimpleCov.root
        SimpleCov.root(root)
        InputBuilder.from_source_files(files: SimpleCov::Result.new(coverage).files)
      ensure
        SimpleCov.root(previous_root)
      end
    end
  end
end
