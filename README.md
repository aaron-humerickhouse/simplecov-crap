# simplecov-crap

[![CircleCI](https://dl.circleci.com/status-badge/img/gh/aaron-humerickhouse/simplecov-crap/tree/main.svg?style=shield)](https://dl.circleci.com/status-badge/redirect/gh/aaron-humerickhouse/simplecov-crap/tree/main)

simplecov-crap gives every method in your Ruby project a CRAP score (Change
Risk Anti-Patterns). The score is high when a method is both complex and
poorly tested, which is where changes are most likely to break things. The
gem reads the line coverage SimpleCov already collects from your RSpec or
Minitest run, measures each method's cyclomatic complexity with Ruby's
Prism parser, and writes a terminal summary, a self-contained HTML report
and a JSON report. It can optionally fail CI when a method, a file or the
project goes over a threshold.

## Installation

Add it to your Gemfile's test group:

```ruby
group :test do
  gem "simplecov-crap", require: false
end
```

Then run `bundle install`. It needs Ruby 3.0 or newer and SimpleCov 0.22 or
newer. SimpleCov 1.x needs Ruby 3.3 or newer, so on Ruby 3.0–3.2 Bundler
picks SimpleCov 0.22; the gem works with both.

## Setup

Coverage has to start before your application code loads, so the setup goes
at the very top of your test helper.

For complete, runnable projects, see [`examples/rspec`](https://github.com/aaron-humerickhouse/simplecov-crap/tree/main/examples/rspec) and
[`examples/minitest`](https://github.com/aaron-humerickhouse/simplecov-crap/tree/main/examples/minitest).

### New to SimpleCov

One call starts SimpleCov with its HTML report plus the CRAP reports:

```ruby
# spec/spec_helper.rb (RSpec)
require "simplecov-crap"
SimpleCov::Crap.start(method_threshold: 30, fail_on_threshold: true) do
  add_filter "/spec/"
end

# ...then require your code
```

```ruby
# test/test_helper.rb (Minitest)
require "simplecov-crap"
SimpleCov::Crap.start(method_threshold: 30, fail_on_threshold: true) do
  add_filter "/test/"
end

require "minitest/autorun"
# ...then require your code
```

The keyword options are the configuration options below. The block is an
ordinary `SimpleCov.start` block, so filters, groups and profiles work as
usual (`SimpleCov::Crap.start("rails") { ... }` passes a profile). On
SimpleCov 1.x, `start` also turns on SimpleCov's method coverage, which
makes one-line methods measurable (see
[How the score is calculated](#how-the-score-is-calculated)).

### Already using SimpleCov

Add `CrapFormatter` next to the formatters you already have:

```ruby
# spec/spec_helper.rb (RSpec)
require "simplecov"
require "simplecov-crap"

SimpleCov::Crap.configure do |c|
  c.method_threshold = 30
  c.fail_on_threshold = ENV["CI"] == "true"
end

SimpleCov.start do
  add_filter "/spec/"
  enable_coverage :method if SimpleCov::Configuration::SUPPORTED_COVERAGE_CRITERIA.include?(:method)
  formatter SimpleCov::Formatter::MultiFormatter.new([
    SimpleCov::Formatter::HTMLFormatter,
    SimpleCov::Formatter::CrapFormatter
  ])
end
```

```ruby
# test/test_helper.rb (Minitest)
require "simplecov"
require "simplecov-crap"

SimpleCov::Crap.configure { |c| c.method_threshold = 30 }

SimpleCov.start do
  add_filter "/test/"
  formatter SimpleCov::Formatter::MultiFormatter.new([
    SimpleCov::Formatter::HTMLFormatter,
    SimpleCov::Formatter::CrapFormatter
  ])
end

require "minitest/autorun"
```

If your SimpleCov setup lives in `.simplecov`, put the same lines there.
The `enable_coverage :method` line is optional; it only works on SimpleCov
1.x, hence the guard.

## Configuration

Set options with `SimpleCov::Crap.configure { |c| ... }` or as keyword
arguments to `SimpleCov::Crap.start`. An unknown option or an invalid value
raises `ArgumentError`.

| Option | Default | Meaning |
|---|---|---|
| `formats` | `[:cli, :html, :json]` | Which reports to produce. |
| `method_threshold` | `30` | A method scoring at or above this is "crappy". |
| `file_threshold` | `nil` (off) | A file scoring above this is a violation. |
| `file_score` | `:sum` | How a file's score is built from its methods: `:sum`, `:average` or `:max`. |
| `crap_percent_threshold` | `nil` (off) | The project is a violation when its CRAP % is above this. |
| `fail_on_threshold` | `false` | Exit with status 1 when any violation is found. |
| `output_dir` | `<SimpleCov.coverage_path>/crap` | Where `index.html` and `crap.json` are written. |
| `cli_limit` | `20` | How many methods the terminal table shows. |

## How the score is calculated

For each method:

```
CRAP = complexity² × (1 − coverage)³ + complexity
```

`coverage` is a fraction from 0 to 1. A fully tested method scores its own
complexity; an untested method with complexity 5 scores 30.

**Complexity** is McCabe cyclomatic complexity: 1 for the method, plus 1 for
each of these inside it:

- `if`, `unless`, `elsif`, and the ternary `?:` (including modifier forms)
- `while`, `until`, `for` (including modifier forms)
- each `when` in a `case`, and each `in` in a pattern-matching `case`
- each `rescue` clause, and the `rescue` modifier
- `&&`, `||`, `and`, `or`
- `||=` and `&&=` on variables, attributes, constants and indexes

Blocks and lambdas count toward the method they're in. Methods defined
inside a method are scored on their own, not toward the outer one.

**Coverage** comes from SimpleCov's line data:

- Only a method's body counts. The `def` line runs when the file loads, so it
  is left out, and so is the `end` line.
- Lines inside a nested method belong to that method.
- Lines that SimpleCov marks as skipped (`# :nocov:` blocks, or
  `# simplecov:disable` blocks on SimpleCov 1.x) don't count either way.
- A method with no relevant body lines counts as covered.

A one-line method has no separate body, so it is handled specially:

- With SimpleCov method coverage (SimpleCov 1.x, turned on by
  `SimpleCov::Crap.start` or `enable_coverage :method`), it is covered if it
  was called.
- Without it, `def name; ...; end` counts as covered when its line was hit
  at least twice: once when the file loaded and once more when it ran.
- Without it, an endless method (`def name = ...`) can't be measured,
  because Ruby doesn't count its line again when the method runs. It counts
  as covered.

**Files** are scored from their methods with `file_score`. The default,
`:sum`, makes a file with many risky methods stand out. Code outside any
method is not scored.

## Thresholds

| Check | Option | Violation when |
|---|---|---|
| Method | `method_threshold` (default 30) | method score `>=` threshold |
| File | `file_threshold` (off by default) | file score `>` threshold |
| Project | `crap_percent_threshold` (off by default) | CRAP % `>` threshold |

Every violation is listed in the reports. With `fail_on_threshold` on, the
test process exits with status 1 after the reports are written. A test
suite that fails on its own keeps its own non-zero exit status.

To fail CI only, leave local runs alone:

```ruby
SimpleCov::Crap.start(fail_on_threshold: ENV["CI"] == "true")
```

## CRAP %, CRAP load and Total CRAP

- **CRAP %** is the share of methods at or above `method_threshold`. A
  common rule of thumb is to keep it under 5%.
- **CRAP load** estimates the work needed to bring crappy methods under the
  threshold. For each method at or above the threshold it adds
  `complexity × (1 − coverage) + complexity ÷ method_threshold`: roughly the
  tests still to write, plus a share for splitting the method up. Methods
  under the threshold add nothing.
- **Total CRAP** is the sum of every method's score. It grows with the size
  of the codebase, so it's most useful for watching a trend between runs.

The summary also shows the average and maximum method score.

## Reports

### Terminal

```
CRAP report
  Methods: 2   Crappy methods: 1   CRAP %: 50.0
  CRAP load: 5.17   Total CRAP: 31.0   Average CRAP: 15.5   Max CRAP: 30.0

     Score  Complexity  Coverage  Method                                                        Location
      30.0           5      0.0%  Calc#classify                                                 lib/calc.rb:6
       1.0           1    100.0%  Calc#add                                                      lib/calc.rb:4

Violations
  method Calc#classify (lib/calc.rb:6) 30.0 >= 30
```

Methods are sorted by score, highest first, up to `cli_limit` rows. Crappy
rows are red when the output is a terminal; set `NO_COLOR` to turn color
off.

### HTML

`coverage/crap/index.html` is a single file with no external assets. It
has summary cards (hover over or tab to one to see what it means), Methods
and Files tabs that switch between a sortable, filterable table of methods
and one of files, and a source view for each file with every method's
score next to its
`def` line, shaded by risk.

### JSON

`coverage/crap/crap.json`, for dashboards and scripts:

```json
{
  "schema_version": 1,
  "generated_at": "2026-12-22T11:08:53Z",
  "thresholds": { "method": 30, "file": null, "file_score": "sum", "crap_percent": null },
  "skipped": [],
  "summary": {
    "files": 1, "methods": 2, "crappy_methods": 1, "crap_percent": 50.0,
    "crap_load": 5.17, "total_crap": 31.0, "average": 15.5, "max": 30.0,
    "method_violations": 1, "file_violations": 0, "crap_percent_violation": false
  },
  "files": [
    {
      "path": "lib/calc.rb", "score": 31.0, "crap_load": 5.17, "violation": false,
      "methods": [
        { "name": "Calc#add", "line": 4, "end_line": 4, "complexity": 1,
          "coverage": 1.0, "score": 1.0, "crap_load": 0.0, "violation": false },
        { "name": "Calc#classify", "line": 6, "end_line": 13, "complexity": 5,
          "coverage": 0.0, "score": 30.0, "crap_load": 5.17, "violation": true }
      ]
    }
  ]
}
```

Files that couldn't be scored are listed under `skipped` with a reason
(`parse error` or `source not found`). Method names look like `Class#name`
for instance methods and `Class.name` for class methods.

## The `simplecov-crap` command

`simplecov-crap` builds the reports from a stored `coverage/.resultset.json`
without running the tests again. That's useful when coverage comes from
several CI jobs, or from both RSpec and Minitest.

```
Usage: simplecov-crap [options]

        --resultset PATH             Resultset to read; repeatable (default: <root>/coverage/.resultset.json)
        --root DIR                   Project root (default: current directory)
        --path-prefix OLD=NEW        Rewrite paths recorded under OLD to NEW; repeatable
        --method-threshold N         Methods at or above N are crappy (default: 30)
        --file-threshold N           Files above N are violations (default: off)
        --file-score KIND            File score: sum, average or max (default: sum)
        --crap-percent-threshold P   Fail when CRAP % is above P (default: off)
        --fail                       Exit 1 when any threshold is exceeded
        --format LIST                Comma-separated: cli,html,json (default: all)
        --output DIR                 Where to write HTML/JSON (default: <root>/coverage/crap)
        --limit N                    Rows in the terminal table (default: 20)
        --version                    Print the version
    -h, --help                       Print this help
```

Every command name in every resultset is merged, and SimpleCov's merge
timeout is ignored, the same as `SimpleCov.collate`. Your `.simplecov`
filters still apply. The command never writes to the resultset or to
SimpleCov's own reports, even if `.simplecov` calls `SimpleCov.start`.

Exit codes: `0` success; `1` a threshold was exceeded and `--fail` was
given; `2` bad options, or a resultset that is missing or invalid.

### Example: merging parallel CircleCI jobs

Each test job saves its resultset to a workspace, and a final job merges
them. The paths recorded in a resultset are absolute, so `--path-prefix`
maps them onto the checkout of the final job if they differ:

```yaml
jobs:
  test:
    parallelism: 4
    docker: [{ image: cimg/ruby:3.4 }]
    steps:
      - checkout
      - run: bundle install
      - run: bundle exec rspec $(circleci tests glob "spec/**/*_spec.rb" | circleci tests split)
      - run: mkdir -p resultsets && cp coverage/.resultset.json resultsets/$CIRCLE_NODE_INDEX.json
      - persist_to_workspace: { root: ., paths: [resultsets] }

  crap:
    docker: [{ image: cimg/ruby:3.4 }]
    steps:
      - checkout
      - attach_workspace: { at: . }
      - run: bundle install
      - run: >
          bundle exec simplecov-crap --fail
          --resultset resultsets/0.json --resultset resultsets/1.json
          --resultset resultsets/2.json --resultset resultsets/3.json
          --path-prefix /home/circleci/project=$PWD
      - store_artifacts: { path: coverage/crap, destination: crap-report }

workflows:
  ci:
    jobs:
      - test
      - crap: { requires: [test] }
```

Sources the command can't find are skipped with a warning and listed in
the reports.

## License

MIT. See [LICENSE.txt](LICENSE.txt).
