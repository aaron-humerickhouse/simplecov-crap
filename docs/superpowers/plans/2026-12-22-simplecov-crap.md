# simplecov-crap Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** A Ruby gem that scores every method's CRAP (complexity × coverage risk) from SimpleCov data, reports it as CLI text, JSON and self-contained HTML, and can optionally fail CI on method, file or CRAP % thresholds, under both RSpec and Minitest.

**Architecture:** A SimpleCov formatter (`SimpleCov::Formatter::CrapFormatter`) runs inside SimpleCov's own exit handling, so it is test-framework agnostic. Prism parses source into method records with cyclomatic complexity; SimpleCov line data gives per-method coverage; an `Analyzer` builds an immutable `Report` that three reporters render. A prepended `SimpleCov.run_exit_tasks!` applies the optional CI failure after SimpleCov finishes. A `simplecov-crap` executable runs the same pipeline against stored `.resultset.json` files.

**Tech Stack:** Ruby >= 3.0, simplecov >= 0.22, prism >= 1.0, ERB (stdlib), OptionParser (stdlib), JSON (stdlib). Dev: RSpec 3, Minitest 5 (fixture only), RuboCop (TargetRubyVersion 3.0), rspec_junit_formatter. CI: CircleCI (cimg/ruby images; matrix 3.0, 3.1, 3.2, 3.3, 3.4, 4.0).

**Spec:** `docs/superpowers/specs/2026-12-22-simplecov-crap-design.md`

## Global Constraints

- `required_ruby_version = ">= 3.0"`; no syntax newer than 3.0 in `lib/` or `exe/` (no `it`, no hash shorthand `{x:}`, no anonymous `*`/`**`/`&` forwarding, no `Data`). RuboCop `TargetRubyVersion: 3.0` enforces it.
- Runtime dependencies are exactly `simplecov >= 0.22` and `prism >= 1.0`.
- Formula: `CRAP(m) = comp² × (1 − cov)³ + comp`, `cov` in 0.0–1.0.
- CRAP load per crappy method: `comp × (1 − cov) + comp / method_threshold`; non-crappy methods add 0.
- Method violation (= "crappy"): `score >= method_threshold`. File violation: `score > file_threshold`. CRAP % violation: `crap_percent > crap_percent_threshold`. `nil` threshold = check off.
- Defaults: `formats [:cli, :html, :json]`, `method_threshold 30`, `file_threshold nil`, `file_score :sum`, `crap_percent_threshold nil`, `fail_on_threshold false`, `output_dir nil` (→ `#{SimpleCov.coverage_path}/crap`), `cli_limit 20`.
- All reported numbers rounded to 2 decimals; paths relative to project root.
- Exit status untouched unless `fail_on_threshold`; an already-failing exit status is never replaced with success.
- HTML is one self-contained file: no network assets.
- CLI exit codes: `0` ok, `1` threshold exceeded (only with `--fail`), `2` missing/invalid resultset or bad flags.
- README explains the tool on its own terms; no comparison with crap4j or other tools.
- CI is CircleCI only, on Linux Docker executors (the open-source credit allowance covers Linux builds). The repo is public and MIT-licensed; build logs are public, so CI never prints secrets.
- Commit messages end with `Co-Authored-By: Claude Opus 5.5 <noreply@anthropic.com>`.

## Review Focus

1. **CLI in a project whose `.simplecov` calls `SimpleCov.start`** — requiring simplecov loads that file; the CLI must not run SimpleCov's exit tasks and overwrite `coverage/`. Test in Task 10.
2. **Source edited since the coverage run** (coverage array shorter than the file) — missing indices are irrelevant lines, never an exception. Test in Task 4.
3. **`# :nocov:` blocks** — skipped lines count as irrelevant, so a fully nocov'd method gets coverage 1.0. Test in Task 9 (formatter input building).
4. **Project with zero methods** (only constants / empty files) — CRAP % 0.0, average 0.0, max 0.0, all three reporters render. Test in Task 5 and Task 8.
5. **Source containing `</script>`, `<`, `&`** — HTML must escape it and still render. Test in Task 8.

---

### Task 1: Gem scaffold and configuration

**Files:**
- Create: `simplecov-crap.gemspec`, `Gemfile`, `Rakefile`, `.tool-versions` (`ruby 3.4.7`), `.rubocop.yml`, `.gitignore` (`/coverage/`, `/pkg/`, `Gemfile.lock`, `/tmp/`), `.rspec` (`--require spec_helper`)
- Create: `lib/simplecov-crap.rb` (requires `simplecov/crap`), `lib/simplecov/crap.rb`, `lib/simplecov/crap/version.rb`, `lib/simplecov/crap/configuration.rb`
- Test: `spec/spec_helper.rb`, `spec/simplecov/crap/configuration_spec.rb`

**Interfaces:**
- Produces:
  - `SimpleCov::Crap::VERSION = "0.1.0"`
  - `SimpleCov::Crap.configure { |c| ... }`, `SimpleCov::Crap.configuration -> Configuration`, `SimpleCov::Crap.reset_configuration!`
  - `Configuration` attr_accessors: `formats, method_threshold, file_threshold, file_score, crap_percent_threshold, fail_on_threshold, output_dir, cli_limit`; `#validate! -> self` raises `ArgumentError`; `#resolved_output_dir -> String`

- [ ] **Step 1:** `git init` in `/Users/aaron/dev/simplecov-crap` (the `docs/` folder already exists). Write gemspec (`spec.files = Dir["lib/**/*", "exe/*", "README.md", "LICENSE.txt"]`, `bindir "exe"`, `executables ["simplecov-crap"]`, MIT license), Gemfile (`gemspec`; dev: `rspec ~> 3.13`, `minitest ~> 5.0`, `rubocop`, `rake`), `.rubocop.yml` (`AllCops: TargetRubyVersion: 3.0, NewCops: enable`, exclude `spec/fixtures/**/*`), Rakefile default `[:spec, :rubocop]`. Run `bundle install`. Expected: success.

- [ ] **Step 2: Write failing tests** in `configuration_spec.rb`:
  - `defaults`: `formats == [:cli, :html, :json]`, `method_threshold == 30`, `file_threshold.nil?`, `file_score == :sum`, `crap_percent_threshold.nil?`, `fail_on_threshold == false`, `cli_limit == 20`.
  - `configure yields the global configuration` and `reset_configuration!` restores defaults.
  - `validate!` raises `ArgumentError` for: `formats = [:xml]`, `file_score = :median`, `method_threshold = -1`, `method_threshold = "30"`, `cli_limit = 0`; accepts `file_threshold = nil` and `crap_percent_threshold = 5.0`.
  - `resolved_output_dir` returns `output_dir` when set, else `File.join(SimpleCov.coverage_path, "crap")`.

- [ ] **Step 3:** Run `bundle exec rspec spec/simplecov/crap/configuration_spec.rb`. Expected: FAIL (uninitialized constant).

- [ ] **Step 4:** Implement `Configuration` and the module methods. Formats/file_score accept strings or symbols (normalize to symbols in the writers).

- [ ] **Step 5:** Run `bundle exec rspec && bundle exec rubocop`. Expected: all green, no offenses.

- [ ] **Step 6: Commit** `chore: scaffold simplecov-crap gem with configuration`.

---

### Task 2: ComplexityCounter

**Files:**
- Create: `lib/simplecov/crap/complexity_counter.rb`
- Test: `spec/simplecov/crap/complexity_counter_spec.rb`

**Interfaces:**
- Produces: `SimpleCov::Crap::ComplexityCounter.count(def_node: Prism::DefNode) -> Integer`

- [ ] **Step 1: Write failing tests.** Helper: `def complexity(src) = ...` parses `src` with `Prism.parse`, finds the first `DefNode`, returns `ComplexityCounter.count(node)`. Cases (expected value in brackets):
  - `def m; 1; end` [1]
  - the mixed method below [11]:
    ```ruby
    def m(a, b)
      if a && b
        1
      elsif a
        2
      end
      case b
      when 1 then 3
      when 2 then 4
      end
      x ||= 5
      [1].each { |i| i > 0 ? i : 0 }
      begin; risky; rescue ArgumentError; 1; rescue; 2; end
      while false; end
    end
    ```
  - `def m(x); case x; in Integer then 1; in String then 2; end; end` [3]
  - `def m(a, b); return 1 unless a or b; until a; end; for i in b; end; end` [5]
  - `def m; @x &&= 1; risky rescue nil; end` [3]
  - `def m(a); a&.b; end` [1] (safe navigation not counted)
  - nested: `def outer; def inner; a ? 1 : 2; end; b ? 1 : 2; end` → outer [2]; counting the inner `DefNode` directly [2]
  - `def m; define_method(:x) { a ? 1 : 2 }; -> { b ? 1 : 2 }; end` [3]

- [ ] **Step 2:** Run the spec. Expected: FAIL (uninitialized constant).

- [ ] **Step 3:** Implement as a `Prism::Visitor` subclass. +1 in `visit_if_node`, `visit_unless_node`, `visit_while_node`, `visit_until_node`, `visit_for_node`, `visit_when_node`, `visit_in_node`, `visit_rescue_node`, `visit_rescue_modifier_node`, `visit_and_node`, `visit_or_node`, and every `*_or_write_node` / `*_and_write_node` visitor (generate these from `Prism::Visitor.instance_methods.grep(/_(or|and)_write_node\z/)`). Each calls `super`. `visit_def_node` does not descend unless the node is the root. Start the count at 1 and visit `def_node.body` and `def_node.parameters` (parameter defaults can contain branches).

- [ ] **Step 4:** Run the spec. Expected: PASS.

- [ ] **Step 5: Commit** `feat: count cyclomatic complexity with Prism`.

---

### Task 3: MethodExtractor

**Files:**
- Create: `lib/simplecov/crap/method_record.rb`, `lib/simplecov/crap/method_extractor.rb`
- Test: `spec/simplecov/crap/method_extractor_spec.rb`

**Interfaces:**
- Consumes: `ComplexityCounter.count`
- Produces:
  - `MethodRecord = Struct.new(:name, :start_line, :end_line, :complexity, :endless, :excluded_ranges, keyword_init: true)` with `#single_line? -> Boolean` (`start_line == end_line`). `excluded_ranges` is an `Array<Range>` of nested def line ranges.
  - `MethodExtractor.extract(source: String, path: String) -> Array<MethodRecord>`, raising `SimpleCov::Crap::ParseError` (`< StandardError`) when `Prism.parse(...).errors.any?`.

- [ ] **Step 1: Write failing tests:**
  - Naming: `module A; class B; def x; end; def self.y; end; class << self; def z; end; end; end; end` → names `["A::B#x", "A::B.y", "A::B.z"]`. `class A::B; def x; end; end` → `"A::B#x"`. A top-level `def t; end` → `"Object#t"`. `def obj.w; end` inside `class C` → `"obj.w"`.
  - Lines: for a 3-line `def x\n  1\nend` starting at line 2 → `start_line 2`, `end_line 4`, `endless false`. `def e = 1` → `endless true`, `single_line? true`.
  - Nested: `def outer` on lines 1–5 containing `def inner` on lines 2–4 → two records; outer `excluded_ranges == [2..4]`, inner `excluded_ranges == []`.
  - Complexity is filled in (`def m(a); a ? 1 : 2; end` → `2`).
  - `extract(source: "def x(", path: "bad.rb")` raises `ParseError`; an ERB string such as `"<% if x %>hi<% end %>"` raises `ParseError`.

- [ ] **Step 2:** Run the spec. Expected: FAIL.

- [ ] **Step 3:** Implement with a `Prism::Visitor` that keeps a namespace stack (`ModuleNode`/`ClassNode` push `constant_path.slice`, joined with `::`; `SingletonClassNode` with `self` sets a singleton flag) and a def stack for nested exclusion. Records are returned in source order.

- [ ] **Step 4:** Run the spec. Expected: PASS.

- [ ] **Step 5: Commit** `feat: extract method records from Ruby source`.

---

### Task 4: CoverageCalculator

**Files:**
- Create: `lib/simplecov/crap/coverage_calculator.rb`
- Test: `spec/simplecov/crap/coverage_calculator_spec.rb`

**Interfaces:**
- Consumes: `MethodRecord`
- Produces: `CoverageCalculator.coverage(lines: Array<Integer, nil>, method: MethodRecord) -> Float` (0.0–1.0). `lines[0]` is line 1; `nil` (or an index past the end) means irrelevant.

- [ ] **Step 1: Write failing tests** using a method on lines 2–6 (`def` on 2, `end` on 6):
  - `lines = [1, 1, 1, 1, 0, nil, nil]` → `2.0 / 3` (body lines 3–5 relevant; def line 2 ignored)
  - `lines = [1, 1, 0, 0, 0, nil, nil]` → `0.0` (uncalled method gets no credit for its def line)
  - empty multi-line body, `def m\nend` on lines 1–2, `lines = [1, nil]` → `1.0`
  - single-line `def s = 1` on line 1: `lines = [1]` → `0.0`; `lines = [2]` → `1.0`; `lines = [nil]` → `1.0`
  - endless multi-line `def e =\n  compute` (lines 1–2, `endless: true`): `lines = [1, 0]` → `0.0`; `[1, 3]` → `1.0` (the end line is body)
  - nested exclusion: outer lines 1–7, `excluded_ranges [3..5]`, `lines = [1, 1, 1, 0, 0, 1, nil]` → `1.0` (only lines 2 and 6 count; the nested def's uncovered lines 4–5 are ignored)
  - stale coverage: method on lines 2–6, `lines = [1, 1, 1]` → `1.0` (lines 4–5 missing = irrelevant), no exception

- [ ] **Step 2:** Run the spec. Expected: FAIL.

- [ ] **Step 3:** Implement. Body range: single-line → just `start_line`, covered iff hit count `>= 2`; endless multi-line → `(start_line + 1)..end_line`; otherwise `(start_line + 1)..(end_line - 1)`. Remove lines inside `excluded_ranges`. Relevant = non-nil. No relevant lines → `1.0`.

- [ ] **Step 4:** Run the spec. Expected: PASS.

- [ ] **Step 5: Commit** `feat: compute per-method line coverage`.

---

### Task 5: Scoring, thresholds and Analyzer → Report

**Files:**
- Create: `lib/simplecov/crap/score.rb`, `lib/simplecov/crap/thresholds.rb`, `lib/simplecov/crap/report.rb`, `lib/simplecov/crap/analyzer.rb`
- Test: `spec/simplecov/crap/score_spec.rb`, `spec/simplecov/crap/thresholds_spec.rb`, `spec/simplecov/crap/analyzer_spec.rb`

**Interfaces:**
- Consumes: `MethodExtractor.extract`, `CoverageCalculator.coverage`, `Configuration`
- Produces:
  - `Score.crap(complexity, coverage) -> Float` (unrounded); `Score.crap_load(complexity, coverage, threshold) -> Float` (0.0 unless `crap(...) >= threshold`).
  - `Thresholds.method_violation?(score, threshold)`, `.file_violation?(score, threshold)`, `.crap_percent_violation?(percent, threshold)` → Boolean; `nil` threshold → `false`.
  - `FileInput = Struct.new(:path, :lines, keyword_init: true)` (absolute path, coverage array with skipped lines already `nil`).
  - `MethodScore = Struct.new(:name, :line, :end_line, :complexity, :coverage, :score, :crap_load, :crappy, keyword_init: true)`
  - `FileScore = Struct.new(:path, :methods, :score, :crap_load, :violation, :source_lines, keyword_init: true)` (`path` relative; `source_lines` is used by HTML only, not JSON)
  - `Skipped = Struct.new(:path, :reason, keyword_init: true)`; reasons are exactly `"parse error"` and `"source not found"`.
  - `Summary = Struct.new(:files, :methods, :crappy_methods, :crap_percent, :crap_load, :total_crap, :average, :max, :method_violations, :file_violations, :crap_percent_violation, keyword_init: true)`
  - `Report = Struct.new(:files, :skipped, :summary, :config, :generated_at, keyword_init: true)` with `#failing? -> Boolean` (any method violation, file violation, or CRAP % violation) and `#crappy_methods -> Array<[FileScore, MethodScore]>` sorted by score descending.
  - `Analyzer.new(config:, root:, warn_io: $stderr).analyze(inputs: Array<FileInput>, skipped: Array<Skipped> = []) -> Report`. Files are sorted by score descending; methods within a file by line.

- [ ] **Step 1: Write failing tests:**
  - `score_spec`: `crap(1, 1.0) == 1.0`; `crap(5, 0.0) == 30.0`; `crap(7, 0.25)` rounds to `27.67`; `crap(10, 0.5) == 22.5`; `crap_load(5, 0.0, 30)` rounds to `5.17`; `crap_load(10, 0.5, 30) == 0.0`; `crap_load(8, 0.0, 30)` rounds to `8.27`.
  - `thresholds_spec`: method `30.0, 30` → true, `29.99, 30` → false; file `100.0, 100` → false, `100.01, 100` → true; crap % `5.0, 5.0` → false, `5.01, 5.0` → true; each with `nil` threshold → false.
  - `analyzer_spec` (write fixture sources to a tmpdir):
    - one file with an uncovered complexity-5 method and a covered complexity-1 method → method scores `30.0` (crappy) and `1.0`; file score (`:sum`) `31.0`; summary `methods 2`, `crappy_methods 1`, `crap_percent 50.0`, `total_crap 31.0`, `average 15.5`, `max 30.0`, `crap_load 5.17`, `method_violations 1`.
    - same with `file_score :average` → file score `15.5`; `:max` → `30.0`.
    - `file_threshold 31` → file not a violation (`31.0 > 31` is false); `file_threshold 30` → violation, `file_violations 1`.
    - `crap_percent_threshold 50.0` → not a violation; `49.0` → `crap_percent_violation true`, `failing? true`.
    - a file that fails to parse → appears in `skipped` with reason `"parse error"`, a warning naming its relative path is written to `warn_io`, other files still scored.
    - zero inputs → summary all zeros, `crap_percent 0.0`, `failing? false`.
    - `path` values are relative to `root`.
    - every numeric field in `MethodScore`, `FileScore` and `Summary` is rounded to 2 decimals.

- [ ] **Step 2:** Run the three specs. Expected: FAIL.

- [ ] **Step 3:** Implement. Compute with unrounded values, round only when building the structs. `crappy` = `Thresholds.method_violation?(unrounded_score, method_threshold)`.

- [ ] **Step 4:** Run the specs. Expected: PASS.

- [ ] **Step 5: Commit** `feat: score methods and files into a report`.

---

### Task 6: JSON reporter

**Files:**
- Create: `lib/simplecov/crap/reporters/json.rb`
- Test: `spec/simplecov/crap/reporters/json_spec.rb`

**Interfaces:**
- Consumes: `Report`
- Produces: `Reporters::Json.new(report).to_h -> Hash`, `#write(dir) -> String` (writes `dir/crap.json`, creating `dir`, returns the path)

- [ ] **Step 1: Write failing tests** on a hand-built `Report`:
  - top-level keys exactly `schema_version` (`1`), `generated_at` (ISO 8601 UTC, e.g. `"2026-12-22T10:00:00Z"`), `thresholds`, `skipped`, `summary`, `files`.
  - `thresholds == {"method" => 30, "file" => nil, "file_score" => "sum", "crap_percent" => nil}`.
  - `summary` keys exactly: `files methods crappy_methods crap_percent crap_load total_crap average max method_violations file_violations crap_percent_violation`.
  - file entries have keys `path score crap_load violation methods` and **no** `source_lines`; method entries have keys `name line end_line complexity coverage score crap_load violation` (`violation` = `crappy`).
  - `skipped == [{"path" => "app/views/x.html.erb", "reason" => "parse error"}]`.
  - `write(tmpdir)` creates `tmpdir/crap.json` whose `JSON.parse` equals `to_h` with string keys.

- [ ] **Step 2:** Run the spec. Expected: FAIL.
- [ ] **Step 3:** Implement with `JSON.pretty_generate`.
- [ ] **Step 4:** Run the spec. Expected: PASS.
- [ ] **Step 5: Commit** `feat: add JSON report`.

---

### Task 7: CLI reporter

**Files:**
- Create: `lib/simplecov/crap/reporters/cli.rb`
- Test: `spec/simplecov/crap/reporters/cli_spec.rb`

**Interfaces:**
- Consumes: `Report`
- Produces: `Reporters::Cli.new(report, color: Boolean, limit: Integer).render -> String`; `Reporters::Cli.color?(io, env = ENV) -> Boolean` (`io.tty?` and `env["NO_COLOR"]` nil or empty)

- [ ] **Step 1: Write failing tests:**
  - The output starts with a summary block containing these labels and values for the Task 5 two-method report: `Methods: 2`, `Crappy methods: 1`, `CRAP %: 50.0`, `CRAP load: 5.17`, `Total CRAP: 31.0`, `Average CRAP: 15.5`.
  - The table header includes `Score`, `Complexity`, `Coverage`, `Method`, `Location`. Rows are sorted by score descending; location is `path:line`; coverage is shown as a percentage (`0.0%`).
  - With `limit: 1`, only one row is shown, followed by a line `… 1 more method(s) in coverage/crap/index.html or crap.json`.
  - `color: true` wraps crappy rows in `"\e[31m"` … `"\e[0m"`; `color: false` output contains no `"\e["`.
  - When `report.failing?`, a `Violations` section lists each crappy method, each file violation (`path score > threshold`) and a CRAP % violation line; when not failing, there is no `Violations` heading.
  - Skipped files are listed under `Skipped`, with their reasons.
  - `color?` returns false for a `StringIO`, false when `NO_COLOR=1` on a tty double, true for a tty double with no `NO_COLOR`.

- [ ] **Step 2:** Run the spec. Expected: FAIL.
- [ ] **Step 3:** Implement with fixed-width columns (`ljust`/`rjust`); method names are truncated to 60 characters with `…`.
- [ ] **Step 4:** Run the spec. Expected: PASS.
- [ ] **Step 5: Commit** `feat: add terminal report`.

---

### Task 8: HTML reporter

**Files:**
- Create: `lib/simplecov/crap/reporters/html.rb`, `lib/simplecov/crap/reporters/templates/index.html.erb`
- Test: `spec/simplecov/crap/reporters/html_spec.rb`

**Interfaces:**
- Consumes: `Report` (including `FileScore#source_lines`)
- Produces: `Reporters::Html.new(report).render -> String`, `#write(dir) -> String` (writes `dir/index.html`)
- Band helper `Reporters::Html.band(score, threshold) -> "low" | "medium" | "high"`: `low` when `<= 10`, `high` when `>= threshold`, otherwise `medium`.

- [ ] **Step 1: Write failing tests:**
  - `band(10, 30) == "low"`, `band(10.01, 30) == "medium"`, `band(30, 30) == "high"`.
  - The rendered HTML contains no `<link`, no `src="http`, no `href="http`, and no `@import` (self-contained).
  - It contains summary cards with the text `CRAP %`, `CRAP load`, `Total CRAP`, and the values from the Task 5 report.
  - The methods table has one `<tr data-score=` per method, with `data-score="30.0"` present; each table header has a `data-sort` attribute.
  - There is a per-file section with `id="file-0"` linked from the files table (`href="#file-0"`). The `def` line of each method carries its score and its band class (`class="line high"`).
  - Source line `x = "</script><b>&"` renders escaped as `&lt;/script&gt;&lt;b&gt;&amp;` and the document still ends with `</html>`.
  - A zero-method report renders without error and shows `0.0` for CRAP %.

- [ ] **Step 2:** Run the spec. Expected: FAIL.
- [ ] **Step 3:** Implement with ERB and `ERB::Util.h` for every interpolated value. Inline `<style>` and a small inline `<script>` for column sorting and a text filter. Per-file views are shown with the CSS `:target` selector.
- [ ] **Step 4:** Run the spec. Expected: PASS.
- [ ] **Step 5: Commit** `feat: add self-contained HTML report`.

---

### Task 9: SimpleCov formatter, exit status, and RSpec/Minitest integration

**Files:**
- Create: `lib/simplecov/crap/input_builder.rb`, `lib/simplecov/crap/output.rb`, `lib/simplecov/crap/exit_status.rb`, `lib/simplecov/crap/start.rb`, `lib/simplecov/formatter/crap_formatter.rb`
- Modify: `lib/simplecov/crap.rb` (require all of the above; `SimpleCov.singleton_class.prepend(SimpleCov::Crap::ExitStatus::Hook)`)
- Create fixtures: `spec/fixtures/rspec_project/{lib/calc.rb, spec/spec_helper.rb, spec/calc_spec.rb, .rspec}`, `spec/fixtures/minitest_project/{lib/calc.rb, test/test_helper.rb, test/calc_test.rb}`, `spec/fixtures/start_project/{lib/calc.rb, spec/spec_helper.rb, spec/calc_spec.rb, .rspec}`
- Test: `spec/simplecov/crap/input_builder_spec.rb`, `spec/simplecov/formatter/crap_formatter_spec.rb`, `spec/integration/rspec_project_spec.rb`, `spec/integration/minitest_project_spec.rb`, `spec/support/fixture_runner.rb`

**Interfaces:**
- Consumes: `Analyzer`, all three reporters, `Configuration`
- Produces:
  - `InputBuilder.from_source_files(files: Array<SimpleCov::SourceFile>) -> Array<FileInput>`. It uses `file.lines.map { |l| l.skipped? ? nil : l.coverage }`, so `:nocov:` lines become irrelevant.
  - `Output.emit(report, config, stdout: $stdout) -> void`. It writes the selected formats (`:html`/`:json` to `config.resolved_output_dir`, `:cli` to stdout) and prints `CRAP report written to <dir>` when a file format is on.
  - `ExitStatus.record(report, config)`, `ExitStatus.reset!`, `ExitStatus.apply! -> void` (calls `Kernel.exit(1)` only if a report is recorded, `config.fail_on_threshold`, and `report.failing?`; prints `simplecov-crap: CRAP thresholds exceeded` to stderr first). `ExitStatus::Hook#run_exit_tasks!` calls `super` and then `ExitStatus.apply!`.
  - `SimpleCov::Formatter::CrapFormatter#format(result) -> void`: validates config, builds the inputs, runs `Analyzer.new(config:, root: SimpleCov.root)`, calls `Output.emit` and then `ExitStatus.record`.
  - `SimpleCov::Crap.start(profile = nil, **options, &block) -> void` (in `lib/simplecov/crap/start.rb`): sets each option through the configuration's writer (unknown key → `ArgumentError` naming it), validates, then `SimpleCov.start(profile)` with a block that sets `formatter SimpleCov::Formatter::MultiFormatter.new([SimpleCov::Formatter::HTMLFormatter, SimpleCov::Formatter::CrapFormatter])` and then `instance_eval`s the user block.

How the exit-status rules hold: SimpleCov calls `Kernel.exit` inside `run_exit_tasks!` when tests already failed (the previous-error path) or when minimum coverage fails. That raises before `super` returns, so `apply!` is never reached and the failing status stands. `apply!` runs only when SimpleCov finished cleanly. Under Minitest, SimpleCov runs `at_exit_behavior` from `Minitest.after_run`. At that point a failed test run is not yet an exception, so violations exit 1 (still a failure), and no violations leaves Minitest's own exit code alone.

- [ ] **Step 1: Write failing unit tests:**
  - `input_builder_spec`: build a `SimpleCov::SourceFile.new(path, {"lines" => [...]})` over a tmp file whose method body sits between `# :nocov:` markers. The resulting `FileInput#lines` has `nil` for those lines, and `Analyzer` gives that method coverage `1.0`.
  - `crap_formatter_spec`: with `formats [:json]` and `output_dir` a tmpdir, `format(SimpleCov::Result.new({path => {"lines" => [...]}}))` writes `crap.json`. `ExitStatus.apply!` raises `SystemExit` with status 1 when `fail_on_threshold` is true and the report is failing. It does not raise when `fail_on_threshold` is false, or when nothing has been recorded. Call `ExitStatus.reset!` in an `after` block.

- [ ] **Step 2: Write fixtures.** `calc.rb`, identical in both projects:
  ```ruby
  class Calc
    def add(a, b) = a + b            # covered
    def classify(n)                  # complexity 5, never called → CRAP 30.0
      if n.nil? then :none
      elsif n < 0 then :neg
      elsif n == 0 then :zero
      elsif n > 100 then :big
      else :small
      end
    end
  end
  ```
  Each helper does `require "simplecov"; require "simplecov-crap"`, then `SimpleCov::Crap.configure` with `formats [:cli, :json]`, `output_dir ENV.fetch("CRAP_OUT")`, and `fail_on_threshold ENV["CRAP_FAIL"] == "1"`, then `SimpleCov.start { root __dir__/..; formatter MultiFormatter[SimpleCov::Formatter::SimpleFormatter, CrapFormatter] }`, then requires `calc`. Each test file tests `add`, plus one test that fails when `ENV["FIXTURE_FAIL"] == "1"`.

- [ ] **Step 3: Write failing integration specs.** `FixtureRunner.run(project, env)` copies the fixture to `Dir.mktmpdir` and runs `bundle exec rspec` (or `bundle exec ruby -Itest -Ilib test/calc_test.rb`) with `BUNDLE_GEMFILE` pointing at the gem's Gemfile and `CRAP_OUT` set to a tmpdir. It returns `[stdout, stderr, status, json]`. For **each** project, assert:
  - with no env: exit status `0`; the JSON method `"Calc#classify"` has `score 30.0`, `complexity 5`, `coverage 0.0`, `violation true`; `"Calc#add"` has `coverage 1.0`; stdout contains `Total CRAP`.
  - `CRAP_FAIL=1`: exit status `1`; stderr contains `CRAP thresholds exceeded`.
  - `FIXTURE_FAIL=1` alone: exit status is non-zero.
  - `FIXTURE_FAIL=1 CRAP_FAIL=1`: exit status is non-zero, and `crap.json` was still written.

  For `start_project`, whose helper is only `require "simplecov-crap"` followed by `SimpleCov::Crap.start(formats: [:cli, :json], output_dir: ENV.fetch("CRAP_OUT"), fail_on_threshold: ENV["CRAP_FAIL"] == "1") { add_filter "/spec/" }` and `require_relative "../lib/calc"`, assert:
  - exit status `0`; JSON has `"Calc#classify"` with score `30.0`; `coverage/index.html` (SimpleCov's own HTML) exists in the project copy.
  - `CRAP_FAIL=1` → exit status `1`.
  - Unit test in `crap_formatter_spec`: `SimpleCov::Crap.start(bogus: 1)` raises `ArgumentError` matching `/bogus/`, and SimpleCov is not started (`SimpleCov.running` stays falsy).

- [ ] **Step 4:** Run `bundle exec rspec spec/simplecov spec/integration`. Expected: FAIL.

- [ ] **Step 5:** Implement the four files and wire the requires and the prepend in `lib/simplecov/crap.rb`.

- [ ] **Step 6:** Run `bundle exec rspec`. Expected: PASS. If the Minitest `FIXTURE_FAIL=1` case exits 0, that is a bug in the hook, not in the fixture. Investigate with superpowers:systematic-debugging before changing either one.

- [ ] **Step 7: Commit** `feat: SimpleCov formatter with optional CI failure for RSpec and Minitest`.

---

### Task 10: `simplecov-crap` executable

**Files:**
- Create: `exe/simplecov-crap`, `lib/simplecov/crap/cli.rb`, `lib/simplecov/crap/resultset_loader.rb`
- Create fixture: `spec/fixtures/resultset/{lib/calc.rb (copy of Task 9's), coverage/.resultset.json}`. The JSON has two command names (`"RSpec"`, `"Minitest"`) whose paths are under `/ci/build/`. One of them covers `classify` lines 4–5, and both have old timestamps (`1000000000`).
- Test: `spec/simplecov/crap/cli_spec.rb`, `spec/simplecov/crap/resultset_loader_spec.rb`

**Interfaces:**
- Consumes: `Analyzer`, `Output`, `Configuration`, `InputBuilder`
- Produces:
  - `ResultsetLoader.load(paths: Array<String>, root: String, prefixes: Array<[String, String]>, warn_io:) -> [Array<FileInput>, Array<Skipped>]`. It merges with `SimpleCov::ResultMerger.merge_valid_results(SimpleCov::ResultMerger.parse_file(p), ignore_timeout: true)` per file, then `ResultMerger.merge_coverage`. It remaps keys by prefix and adds a warning plus `Skipped(reason: "source not found")` for each missing file. It builds `SimpleCov::Result.new(remapped)` with `SimpleCov.root(root)` set, so the project's filters apply, and passes the result through `InputBuilder`.
  - `CLI.new(argv, stdout: $stdout, stderr: $stderr).run -> Integer`. `exe/simplecov-crap` is `exit SimpleCov::Crap::CLI.new(ARGV).run`.
  - Flags: `--resultset PATH` (repeatable; default `<root>/coverage/.resultset.json`), `--root DIR` (default `Dir.pwd`), `--path-prefix OLD=NEW` (repeatable), `--format LIST`, `--method-threshold N`, `--file-threshold N`, `--file-score sum|average|max`, `--crap-percent-threshold P`, `--fail`, `--output DIR` (default `<root>/coverage/crap`), `--limit N`, `--version`, `--help`.

- [ ] **Step 1: Write failing tests:**
  - `resultset_loader_spec`: with prefix `["/ci/build", fixture_root]`, the merged lines for `calc.rb` combine both command names, so line 4 is covered by one of them and the merge timeout is ignored. Without the prefix, `calc.rb` is skipped with `"source not found"` and a warning on `warn_io`.
  - `cli_spec` (run in-process, output captured to `StringIO`):
    - `--root fixture --path-prefix /ci/build=fixture --format json --output tmp` → returns `0`; `tmp/crap.json` exists; `"Calc#classify"` coverage is greater than `0.0`.
    - The same with `--method-threshold 1 --fail` → returns `1`.
    - `--method-threshold 1` without `--fail` → returns `0`.
    - A missing `--resultset` path → returns `2`, and stderr names the path.
    - `--format xml` → `2`; `--file-score median` → `2`; an unknown flag → `2`.
    - **Review focus 1:** a tmp project whose `.simplecov` contains `SimpleCov.start`. Run `exe/simplecov-crap` as a subprocess (`ruby -Ilib exe/simplecov-crap --root tmp_project ...`) and check that `tmp_project/coverage/.resultset.json` is byte-for-byte unchanged afterwards and that no `coverage/index.html` was created.

- [ ] **Step 2:** Run the specs. Expected: FAIL.
- [ ] **Step 3:** Implement. Right after `require "simplecov"` in `cli.rb`, set `SimpleCov.external_at_exit = true` and `SimpleCov.running = false` if it was started, so SimpleCov's exit tasks never run in the CLI process. Rescue `OptionParser::ParseError`, `ArgumentError`, and missing or invalid resultsets to return `2`, with the message on stderr.
- [ ] **Step 4:** Run `bundle exec rspec`. Expected: PASS.
- [ ] **Step 5: Commit** `feat: add simplecov-crap command for stored resultsets`.

---

### Task 11: README, license, changelog, CircleCI

**Files:**
- Create: `README.md`, `LICENSE.txt` (MIT, "Aaron Humerickhouse"), `CHANGELOG.md` (`## 0.1.0` with a feature list), `.circleci/config.yml`

- [ ] **Step 1:** Write the README sections, in this order:
  1. What it does: one paragraph.
  2. Installation.
  3. Setup: "New to SimpleCov" with the one-line `SimpleCov::Crap.start`, then "Already using SimpleCov" with the `MultiFormatter` snippet. Each has an RSpec and a Minitest helper example.
  4. Configuration: a table of every option with its default.
  5. How the score is calculated: the formula; the complexity rules as a list of the counted constructs; method coverage from SimpleCov line data (def line excluded, nested defs excluded, `:nocov:` respected, and the hit-count ≥ 2 rule for single-line methods).
  6. Thresholds: the comparison table from the spec, and failing CI.
  7. CRAP %, CRAP load and Total CRAP.
  8. Reports: CLI sample output, the JSON schema example, and HTML.
  9. The `simplecov-crap` command: flags, exit codes, and a merged-CI example with `--path-prefix` (the example uses CircleCI).

  Put a CircleCI build-status badge at the top.

  There is no mention of crap4j or other tools. Paste the CLI sample from a real run of the RSpec fixture.
- [ ] **Step 2:** Write `.circleci/config.yml` (CircleCI config `version: 2.1`):
  - Job `test` with parameter `ruby` (string), using the Docker image `cimg/ruby:<< parameters.ruby >>`. Its steps: `checkout`; `restore_cache` keyed on `gems-v1-<< parameters.ruby >>-{{ checksum "simplecov-crap.gemspec" }}-{{ checksum "Gemfile" }}`; `bundle config set path vendor/bundle`; `bundle install`; `save_cache` for `vendor/bundle`; `bundle exec rspec --format progress --format RspecJunitFormatter --out test-results/rspec.xml`; `store_test_results` from `test-results`.
  - Job `lint`, on `cimg/ruby:4.0`, runs `bundle exec rubocop`. RuboCop runs on one Ruby only; `TargetRubyVersion 3.0` still enforces 3.0 syntax.
  - The `test` job dogfoods the gem: the gem's own `spec/spec_helper.rb` starts SimpleCov with `CrapFormatter` (`formats [:cli, :html, :json]`, `fail_on_threshold false`). A `store_artifacts` step publishes `coverage/crap` as `crap-report`.
  - Workflow `ci` runs `lint` plus `test` with `matrix: parameters: ruby: ["3.0", "3.1", "3.2", "3.3", "3.4", "4.0"]`. That is every Ruby minor release from 3.0 on that has a `cimg/ruby` image; all six tags were checked on Docker Hub on 2026-12-22. Add `4.1` once `cimg/ruby:4.1` is published. If any version fails, fix the code or tests (Ruby 4.0 moved more default gems to bundled gems); never drop a version from the matrix.
  - Add `rspec_junit_formatter` to the Gemfile's dev dependencies.
  - Nothing in the config prints secrets or environment dumps, because build logs are public for a public repo. No contexts or project secrets are used.
- [ ] **Step 2b:** Validate the config locally with `circleci config validate` if the CircleCI CLI is installed. If it isn't, note that in the commit message; the first pipeline run will validate it.
- [ ] **Step 3:** Run `bundle exec rake` and `gem build simplecov-crap.gemspec`. Expected: everything green, and `simplecov-crap-0.1.0.gem` is built with `exe/simplecov-crap` and the HTML template included (check with `gem spec simplecov-crap-0.1.0.gem files`). Delete the built `.gem` afterwards.
- [ ] **Step 4: Commit** `ci: CircleCI matrix; docs: README, license, changelog`.
