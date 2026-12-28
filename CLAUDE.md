# Kettle & Clockwork

## Tests (docs/TESTING.md has the details)

- After **every** change run `tools/test.sh dev`. It must stay under 2 minutes.
- Run input and slow tests only when required: `tools/test.sh changed` runs the
  ones that belong to the code you changed. Read what it says it left out, and
  add a file by hand if your change needs it.
- **Never run the full suite** (`tools/test.sh all`, or `tools/test.sh slow`
  without a file) unless the user asks for it. Not for closing a chunk, not
  before a merge. Where a plan says "suite green", `dev` and `changed` green is
  enough. Report which tests ran and which did not.
- New tests that press input go in `test/input/`, new tests of 1 s or more in
  `test/slow/`.
