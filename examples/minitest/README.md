# Minitest example

The setup is in [`test/test_helper.rb`](test/test_helper.rb). It must run before your code loads.

```sh
bundle install
bundle exec rake test                 # prints the CRAP report, exits 0
CRAP_FAIL=1 bundle exec rake test     # exits 1: Shipping#customs_fee scores 56.0
```

Reports are written to `coverage/crap/` (`index.html`, `crap.json`).
See [`../README.md`](../README.md) for what the scores mean.
