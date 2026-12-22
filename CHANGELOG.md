# Changelog

## Unreleased

- HTML report: Methods and Files are now side-by-side tabs instead of stacked
  sections, so the files table is one click away on large projects.
- `examples/rspec` and `examples/minitest`: small runnable projects showing
  the setup, a flagged method and `fail_on_threshold`. CI runs both.

## 0.1.0

- Per-method CRAP scores from SimpleCov line coverage and Prism-based
  cyclomatic complexity, for RSpec and Minitest.
- File scores (sum, average or max of method scores), CRAP %, CRAP load and
  Total CRAP.
- Method, file and CRAP % thresholds, with optional CI failure
  (`fail_on_threshold`).
- Terminal, self-contained HTML and JSON reports; the HTML summary cards have
  tooltips explaining each figure.
- `SimpleCov::Crap.start` for one-line setup.
- `simplecov-crap` command for reports from stored or merged resultsets, with
  `--path-prefix` remapping.
- Uses SimpleCov method coverage (SimpleCov 1.x) to score one-line methods.
- Supports Ruby 3.0+ with SimpleCov 0.22 and 1.x.
