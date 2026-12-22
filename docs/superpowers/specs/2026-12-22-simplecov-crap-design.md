# simplecov-crap — Design

Date: 2026-12-22
Status: Approved 2026-12-22

## Intent

A Ruby gem that computes a CRAP score (Change Risk Anti-Patterns) for every
method in a project, using SimpleCov's coverage data and the method's
cyclomatic complexity. It works the same whether the suite runs on RSpec or
Minitest, because it hooks into SimpleCov rather than into a test framework.

The user wants it for three things:

1. Optionally failing CI when a method reaches its threshold, a file goes
   over its threshold, or too many methods are crappy (CRAP %).
2. A pretty HTML report to browse.
3. A JSON report (for tooling) and a readable CLI report (for humans in a
   terminal or CI log).

## Formula

For a method `m` with cyclomatic complexity `comp(m)` and coverage
`cov(m)` as a fraction 0.0–1.0:

    CRAP(m) = comp(m)² × (1 − cov(m))³ + comp(m)

A fully covered method scores exactly its complexity. An uncovered method
scores `comp² + comp`.

## Goals

- Per-method CRAP score for every `def` / `def self.x` in files SimpleCov
  tracked.
- Per-file score (see "File score" below).
- Project-level figures: CRAP %, CRAP load and Total CRAP, in every
  report format (see "Project summary" below).
- Works unchanged under RSpec, Minitest, or anything else SimpleCov supports.
- Three output formats: `cli`, `html`, `json`. Any combination selectable.
- Optional CI failure on method threshold, file threshold and/or CRAP %
  threshold, off by default.
- A `simplecov-crap` executable that runs the same analysis against an
  existing `coverage/.resultset.json` (merged parallel/split CI runs).

## Non-goals

- Running tests. The gem never invokes RSpec or Minitest.
- Its own coverage collection. SimpleCov is the only source.
- Trend history / comparing against previous runs.
- Scoring code outside method bodies (class bodies, top-level scripts).
- Supporting Ruby parsers other than Prism.

## Anti-goals (would count as failure even if it "works")

- Changing the exit status of a test run when CI failure is **not** enabled.
- Masking a failing test suite: if tests already failed, the process must
  still exit non-zero.
- Replacing or breaking the user's existing SimpleCov formatters (it must sit
  alongside `SimpleCov::Formatter::HTMLFormatter` etc. via
  `SimpleCov::Formatter::MultiFormatter`).
- Heavy runtime dependencies. Runtime deps are `simplecov` and `prism` only.
- HTML report that needs a network connection (no CDN assets).

## Constraints

- Ruby >= 3.0 (`required_ruby_version = ">= 3.0"`). Prism is a gem
  dependency (`prism >= 1.0`, which supports Ruby >= 2.7), so 3.0–3.2 work
  without bundled Prism. No syntax newer than 3.0 in the gem's lib/ (no
  `it`, no anonymous block/rest forwarding, no `Data`).
  Development pinned to 3.4.7 via `.tool-versions`.
- `simplecov >= 0.22`. SimpleCov 1.x requires Ruby >= 3.3, so Ruby 3.0–3.2
  resolve to 0.22: the gem must work with both lines.
- Open source (MIT), public repo. CI is CircleCI on Linux Docker executors,
  testing every Ruby minor from 3.0 up (3.0, 3.1, 3.2, 3.3, 3.4, 4.0 today).
  CircleCI's open-source allowance (400,000 Linux credits/month) applies
  automatically to a public repo in a Free-plan organization.
- Respect SimpleCov's filters and groups: only files in the SimpleCov result
  are analysed.

## Approaches considered

**A. SimpleCov formatter + standalone CLI — chosen.**
The gem ships `SimpleCov::Formatter::CrapFormatter`. SimpleCov already runs
formatters at exit for every test framework, so no RSpec/Minitest-specific
code is needed. A `simplecov-crap` executable reads `.resultset.json` for
merged or post-hoc runs. Chosen because it covers both frameworks for free
and the CLI covers the merged-results case.

**B. Per-framework hooks** (RSpec `after(:suite)`, Minitest `after_run`).
Rejected: two integrations to maintain, and they can fire before SimpleCov
has finalised coverage.

**C. CLI only.** Rejected as the sole mechanism: forces an extra CI step and
gives nothing during local runs. It is included as part of A.

## Usage (user-facing shape)

```ruby
# spec/spec_helper.rb or test/test_helper.rb
require "simplecov"
require "simplecov-crap"

SimpleCov::Crap.configure do |c|
  c.formats          = %i[cli html json]   # default: [:cli, :html, :json]
  c.method_threshold = 30                  # default: 30 (crap4j convention)
  c.file_threshold   = nil                 # default: nil (no file check)
  c.crap_percent_threshold = nil           # default: nil; crap4j suggests 5.0
  c.fail_on_threshold = ENV["CI"] == "true" # default: false
  c.output_dir       = "coverage/crap"     # default: "#{SimpleCov.coverage_dir}/crap"
  c.cli_limit        = 20                  # rows shown in CLI table
end

SimpleCov.start do
  enable_coverage :branch # optional, see "Coverage source"
  formatter SimpleCov::Formatter::MultiFormatter.new([
    SimpleCov::Formatter::HTMLFormatter,
    SimpleCov::Formatter::CrapFormatter
  ])
end
```

One-line setup for projects with no SimpleCov configuration yet:

```ruby
require "simplecov-crap"
SimpleCov::Crap.start(method_threshold: 25, fail_on_threshold: ENV["CI"] == "true") do
  add_filter "/vendor/"   # optional block, evaluated as a SimpleCov.start block
end
```

`SimpleCov::Crap.start(profile = nil, **crap_options, &block)` applies
`crap_options` to the configuration (unknown keys raise `ArgumentError`),
then calls `SimpleCov.start(profile)` with
`MultiFormatter[SimpleCov::Formatter::HTMLFormatter, CrapFormatter]` and
the user's block. Projects that already have a `SimpleCov.start` block keep
it and add `CrapFormatter` as shown above.

CLI:

```
simplecov-crap [--resultset coverage/.resultset.json] [--root .]
               [--format cli,html,json] [--method-threshold 30]
               [--file-threshold N] [--file-score sum|average|max]
               [--crap-percent-threshold P] [--fail] [--output coverage/crap]
               [--limit 20]
```

Exit codes for the CLI: `0` ok, `1` threshold exceeded (only with `--fail`),
`2` usage or input error (missing or invalid resultset, bad flags).

## Components

1. **`SimpleCov::Crap::Configuration`**: holds the settings above;
   `SimpleCov::Crap.configure` yields it. CLI flags build their own
   configuration and do not mutate the global one.
2. **`MethodExtractor`**: parses a source file with Prism and returns
   method records: name (`Class#meth` / `Class.meth`, nesting resolved from
   enclosing `module`/`class` nodes), start line, end line, complexity.
3. **`ComplexityCounter`**: Prism visitor for cyclomatic complexity:
   base 1, +1 per `if`/`unless`/`elsif`/ternary, `while`/`until`, `for`,
   each `when`, each `in` (pattern match), each `rescue` clause, `&&`/`||`/
   `and`/`or`, `&&=`/`||=`. Nested `def`s are separate methods and do not
   add to their parent. Blocks (including `define_method`) count toward
   the enclosing method.
4. **`CoverageCalculator`**: given SimpleCov line coverage for a file and a
   method's line range, returns covered relevant lines / relevant lines
   (lines whose coverage value is not `nil`). Methods with zero relevant
   lines get coverage 1.0.
5. **`Analyzer`**: ties 2–4 together over a `SimpleCov::Result` (formatter
   path) or a resultset hash (CLI path), producing a `Report` of
   `FileScore`s each containing `MethodScore`s.
6. **`Thresholds`**: evaluates a `Report` against the configuration and
   returns violations (method, file, and project CRAP %), using the
   comparison rules in "Threshold comparisons".
7. **Reporters**: `Reporters::Cli`, `Reporters::Html`, `Reporters::Json`,
   each taking a `Report` plus violations.
8. **`SimpleCov::Formatter::CrapFormatter`**: SimpleCov formatter entry point.
9. **`exe/simplecov-crap`** + `SimpleCov::Crap::CLI` (OptionParser).

## File score

Decided: file score = the **sum** of its method scores by default, so a
file full of moderately risky methods can trip `file_threshold` even when
no single method trips `method_threshold`. Configurable via
`c.file_score = :sum | :average | :max` (`--file-score` on the CLI).
`file_threshold` always compares against the chosen aggregation. A file
with no methods scores 0.

## Threshold comparisons

Methods and files compare differently, on purpose:

| Check | Violation when | Why |
| --- | --- | --- |
| Method | `score >= method_threshold` | Matches crap4j ("30 or higher", `getCrap() >= crapThreshold`). |
| File | `score > file_threshold` | User decision: a file exactly at its threshold passes. |
| CRAP % | `crap_percent > crap_percent_threshold` | crap4j "allows up to 5%" crappy methods, so 5.0 itself passes. |

A method "is crappy" exactly when it is a method violation; CRAP % and CRAP
load use that same `>=` rule.

## Project summary (from crap4j)

Verified against crap4j's FAQ (crap4j.org/faq.html) and Alberto Savoia's
launch post (artima.com/weblogs/viewpost.jsp?thread=215899). All three
figures appear in the CLI summary, the JSON `summary`, and the HTML
summary cards.

- **CRAP %** = crappy methods / all analysed methods × 100. crap4j's
  headline project figure; it labels a project crappy above 5%.
- **CRAP load** = sum over crappy methods of
  `complexity × (1 − coverage) + complexity / method_threshold`
  (crap4j's `getCrapLoad`). Non-crappy methods add 0. Reported per method,
  per file (sum of its methods) and for the project. Read it as a floor
  estimate of the tests/refactors needed.
- **Total CRAP** = sum of all method scores in the project (as PHPUnit's
  crap4j report and the Jenkins crap4j plugin show it; crap4j's own docs
  don't name it). Reported, never gated.

All rounded to 2 decimals. crap4j has no file-level score; ours (sum by
default) is Total CRAP applied per file.

## README

The README explains what the tool does and how it works on its own terms:
the formula, how complexity is counted, how method coverage is derived
from SimpleCov line data (including the single-line heuristic), how
thresholds compare, what CRAP %, CRAP load and Total CRAP mean, setup for
RSpec and Minitest, the CLI, and the report formats. It does not compare
the gem to crap4j or other tools.

## Method coverage lines (my call)

A method's relevant lines are its range **minus**:
- the `def` line itself (Ruby marks it executed at load time, so an
  uncalled method would otherwise get partial credit);
- the `end` line (usually `nil` coverage anyway);
- line ranges of nested `def`s (scored separately).

For a single-line method (endless `def foo = x`, or `def foo; x; end`),
the def line *is* the body:
- With SimpleCov method coverage (`enable_coverage :method`, SimpleCov
  1.x / Ruby >= 3.3; `SimpleCov::Crap.start` turns it on when available),
  the method is covered iff it was called.
- Without it, `def foo; x; end` is hit once at load and again per call, so
  it counts as covered at a hit count ≥ 2.
- Without it, an endless one-liner can't be measured: Ruby never re-counts
  its line when the method runs (verified on Ruby 3.4). It counts as
  covered rather than reported as falsely untested.
The README documents these rules.

## Resultset input for the CLI (my call)

- The CLI loads `.resultset.json` through SimpleCov's own
  `SimpleCov::ResultMerger` so multiple command names (and multiple
  `--resultset` files) merge exactly as SimpleCov would. Like
  `SimpleCov.collate`, the merge timeout is ignored: the CLI runs after the
  fact, so old results are expected.
- Loading SimpleCov in the CLI process must never run SimpleCov's exit
  tasks (a project's `.simplecov` may call `SimpleCov.start`), so the CLI
  can't overwrite the coverage it is reading.
- `--root DIR` (default: cwd) makes paths relative. `--path-prefix
  OLD=NEW` (repeatable) remaps absolute paths recorded on another machine.
- A source file that can't be found: warning on stderr, skipped, does not
  change the exit code.

## Unparseable / non-Ruby files (my call)

Every tracked file is handed to Prism (so `.rake`, `.ru` etc. work). Files
Prism reports any syntax error for (e.g. `.erb`) are skipped with a
warning on stderr and listed under `"skipped"` in the JSON. This
never changes the exit status, in either the formatter or the CLI. CLI
exit code 2 is reserved for a missing/invalid resultset or bad flags.

## SimpleCov groups (my call)

Not part of v1 reports. "Respect SimpleCov" means only that the files in
the SimpleCov result are the ones analysed.

## Coverage source

Line coverage is used. Branch coverage is ignored even if enabled.
(Builder's call to revisit later; not in scope for v1.)

## Outputs

**CLI**: printed to stdout at the end of the run. Summary block (methods
analysed, crappy methods, CRAP %, CRAP load, Total CRAP, average CRAP), then a table of the top
`cli_limit` methods sorted by score descending: score, complexity,
coverage %, method name, `path:line`. Crappy rows are red when
stdout is a TTY and `NO_COLOR` is unset. Then a violations section if any.

**JSON**: `#{output_dir}/crap.json`.

```json
{
  "schema_version": 1,
  "generated_at": "2026-12-22T10:00:00Z",
  "thresholds": { "method": 30, "file": null, "file_score": "sum",
                  "crap_percent": null },
  "skipped": [ { "path": "app/views/x.html.erb", "reason": "parse error" } ],
  "summary": { "files": 12, "methods": 140, "crappy_methods": 2,
               "crap_percent": 1.43, "crap_load": 9.4, "total_crap": 588.0,
               "average": 4.2, "max": 56.0, "method_violations": 2,
               "file_violations": 0, "crap_percent_violation": false },
  "files": [
    { "path": "lib/foo.rb", "score": 56.0, "crap_load": 7.23,
      "violation": false,
      "methods": [
        { "name": "Foo#bar", "line": 10, "end_line": 40,
          "complexity": 7, "coverage": 0.0, "score": 56.0,
          "crap_load": 7.23, "violation": true }
      ] }
  ]
}
```

Paths are relative to the project root. Scores rounded to 2 decimals.

**HTML**: `#{output_dir}/index.html`, a single self-contained file (inline
CSS and JS, no network). Includes:
- Summary cards (methods, CRAP %, CRAP load, Total CRAP, worst,
  violations).
- A sortable, filterable table of all methods (score, complexity, coverage,
  name, file, CRAP load). Colour bands: green ≤ 10, amber below the
  method threshold, red at or above it.
- A per-file table with file score.
- Clicking a file shows its source with each method's line range shaded by
  its band, plus its score shown inline at the `def` line.
Rendered with ERB from a template in the gem.

## CI failure behaviour

Formatter path: if `fail_on_threshold` is true and violations exist, the
formatter prints the violations and makes the process exit with status 1.
If the process is already exiting non-zero (failed tests, SimpleCov
minimum coverage), that status is preserved. With `fail_on_threshold`
false, the exit status is never touched. Mechanism (`SimpleCov` exit hook
vs `exit` inside `at_exit`) is the builder's call, but it must satisfy
these rules and be covered by integration tests.

## Testing the gem

- Unit specs (RSpec) for `ComplexityCounter`, `MethodExtractor`,
  `CoverageCalculator`, `Thresholds` (including exactly-at-threshold
  cases for method, file and CRAP %), CRAP load, each reporter.
- Integration: two fixture mini-projects under `spec/fixtures/`, one RSpec
  and one Minitest, each run in a subprocess with SimpleCov +
  `CrapFormatter`. Assert JSON output contents and exit codes with failing
  on / off, and with a failing test suite.
- CLI tested against a checked-in `.resultset.json` fixture.

## Left to the builder

- Internal class layout beyond the components listed.
- Exact HTML styling, as long as it is self-contained and readable.
- Exit-status mechanism, within the rules above.
- Gem's own dev tooling (rake tasks, rubocop or standard).
