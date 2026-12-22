# RSpec example

The setup is in [`spec/spec_helper.rb`](spec/spec_helper.rb). It must run before your code loads.

```sh
bundle install
bundle exec rspec                 # prints the CRAP report, exits 0
CRAP_FAIL=1 bundle exec rspec     # exits 1: Shipping#customs_fee scores 56.0
```

Reports are written to `coverage/crap/` (`index.html`, `crap.json`).
See [`../README.md`](../README.md) for what the scores mean.
