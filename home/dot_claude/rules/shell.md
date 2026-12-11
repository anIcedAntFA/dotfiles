# Shell output you can trust

## Results you build on: never hide the exit code

Any command whose success a later step relies on (type-check, lint, test,
install, build, fetch, migrate) runs unpiped, or as
`set -o pipefail; <cmd> | tail -50`: through a bare pipe the exit code is the
filter's, so a failure reads as a pass. A background task's "exit code 0" is
that same filter's. Read both the exit code and the output before building on
the result.
