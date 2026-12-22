# Examples

Two small projects that use simplecov-crap. They share the same code,
[`lib/shipping.rb`](rspec/lib/shipping.rb), so you can compare the setup:

| Directory | Test framework | Setup file |
|---|---|---|
| [`rspec/`](rspec) | RSpec | [`spec/spec_helper.rb`](rspec/spec/spec_helper.rb) |
| [`minitest/`](minitest) | Minitest | [`test/test_helper.rb`](minitest/test/test_helper.rb) |

Both use the one-line `SimpleCov::Crap.start`. If your project already
configures SimpleCov, see "Already using SimpleCov" in the
[main README](../README.md#already-using-simplecov).

## Run one

```sh
cd examples/rspec        # or examples/minitest
bundle install
bundle exec rspec        # or: bundle exec rake test
```

The tests pass, then the CRAP report prints:

```
CRAP report
  Methods: 4   Crappy methods: 1   CRAP %: 25.0
  CRAP load: 7.23   Total CRAP: 68.37   Average CRAP: 17.09   Max CRAP: 56.0

     Score  Complexity  Coverage  Method                 Location
      56.0           7      0.0%  Shipping#customs_fee   lib/shipping.rb:31
     10.37           8     67.0%  Shipping#rate          lib/shipping.rb:17
       1.0           1    100.0%  Shipping#free?         lib/shipping.rb:11
       1.0           1    100.0%  Shipping#label         lib/shipping.rb:13

Violations
  method Shipping#customs_fee (lib/shipping.rb:31) 56.0 >= 30
```

Open `coverage/crap/index.html` for the HTML report. SimpleCov's own
coverage report is at `coverage/index.html`.

## What the scores show

The tests are deliberately uneven:

- **`free?` and `label`** are simple and fully tested, so each scores its
  complexity, 1.
- **`rate`** has 8 paths, and the tests run only the simplest one. Partial
  coverage keeps its score at 10.37, under the threshold.
- **`customs_fee`** has 7 paths and no test, so it scores
  `7² × (1 − 0)³ + 7 = 56`. That's at or above the threshold of 30, so it's
  "crappy".

Testing more of `customs_fee` brings its score down toward 7.

## Failing the build

By default a crappy method is only reported. Set `CRAP_FAIL=1` to turn on
`fail_on_threshold`:

```sh
CRAP_FAIL=1 bundle exec rspec        # or: CRAP_FAIL=1 bundle exec rake test
echo $?                              # 1
```

The tests still pass. The run exits 1 because `customs_fee` is at or above
the threshold, with `simplecov-crap: CRAP thresholds exceeded`.

The examples point at this checkout (`gem "simplecov-crap", path: "../.."`).
In your own project, use `gem "simplecov-crap", require: false` in the test
group.
