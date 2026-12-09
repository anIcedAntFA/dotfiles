# Shell output you can trust

## Results you build on: never hide the exit code

Any command whose success a later step relies on (type-check, lint, test,
install, build, fetch, migrate) runs unpiped, or as
`set -o pipefail; <cmd> | tail -50`: through a bare pipe the exit code is the
filter's, so a failure reads as a pass. A background task's "exit code 0" is
that same filter's. Read both the exit code and the output before building on
the result.

## rtk: only when you ask for it

`rtk` (token-filtering proxy) is installed but no hook rewrites commands
any more. Call it explicitly, and only for large search output:
`rtk rg PATTERN PATH`. Never for test, tsc, lint or build output, and never
for a file you need verbatim: use the Read tool.

rtk output that ends in `+N more` or `[+N hidden: rtk recall <id>]` is
truncated. Narrow the pattern or run `rtk recall <id>`; never treat the
visible part as the full result.
