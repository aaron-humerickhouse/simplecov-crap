# Changelog

## 0.1.0 (2026-12-22)

- Per-method CRAP scores from SimpleCov line coverage and Prism-based
  cyclomatic complexity, for RSpec and Minitest.
- File scores (sum, average or max of method scores), CRAP %, CRAP load and
  Total CRAP.
- Method, file and CRAP % thresholds, with optional CI failure
  (`fail_on_threshold`).
- Terminal, self-contained HTML and JSON reports. The HTML report has
  tooltips on its summary cards and Methods / Files tabs.
- `SimpleCov::Crap.start` for one-line setup.
- `simplecov-crap` command for reports from stored or merged resultsets, with
  `--path-prefix` remapping.
- Uses SimpleCov method coverage (SimpleCov 1.x) to score one-line methods.
- Supports Ruby 3.0+ with SimpleCov 0.22 and 1.x.
- Runnable examples in `examples/rspec` and `examples/minitest` (in the
  repository, not the gem).
