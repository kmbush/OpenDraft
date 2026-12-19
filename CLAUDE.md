# OpenDraft

A self-hosted tool for a fantasy football league's in-person draft: an admin console, a station where
picks are made, and a board on the TV. React and Vite, TypeScript Lambdas, DynamoDB, S3 and CloudFront,
Terraform.

For any agent working here. It holds what reading the code won't tell you. The rules for code are in
`CONVENTIONS.md`: read it first. Why things are built this way is in `docs/DESIGN.md`.

## Checks

Run all of these before calling anything done. CI runs the same ones.

```sh
pnpm run check
pnpm -r typecheck
pnpm -r test
```

No check covers `infra/`. The tests that run against a real table are skipped unless you set
`DYNAMODB_LOCAL_ENDPOINT`: run them when you change `services/api/src/adapters/dynamo-persistence.ts`.
Look at any screen you change with `pnpm dev`, which needs no AWS.

## Invariants

- **No ranking ever reaches a client.** `services/pool/src/build.ts` drops rank and ADP, and players are
  sorted by position, then name. No "best available", in the interface or in the data.
- **Every change to a draft is a write conditioned on `version`,** and `version` only goes up, undo
  included. Without that, two people can draft the same player.
- **Draft rules live only in `services/engine`,** which is pure: time and randomness come in as arguments.
- **The server decides when a clock has run out.** Clients show the deadline and may ask to move on.
- **Every admin action is checked on the server.** Players don't sign in, so a draft's id is all anyone
  needs to view it or pick in it. Never list ids without an admin session.
- **A published pool never changes.** Browsers cache it by id, so new data needs a new id.
- **Nothing from a real deployment or league goes in this repo:** account IDs, domains, `.env`, tfvars,
  Terraform state, league or member names. It is public, and a revert doesn't undo it.
- **The maintainer deploys.** `terraform apply`, `publish:snapshot` and the upload to S3 are theirs.

## Things that mislead

- The local harness answers every route. A deployed one also needs the route in `infra/main.tf`, and any
  new AWS call needs a grant in `infra/modules/iam`. Both work locally and fail live without them.
- `packages/shared` and the engine are built into both the site and the Lambdas. They ship together, or
  the two disagree about rules and timing.
- The `role` a screen connects with is only a label. It grants nothing.
- Renaming or archiving a draft leaves `version` alone on purpose: raising it would reject the next pick.
- `infra/build` is outside the pnpm workspace and has its own npm lockfile.
- A missing pool file returns the app's HTML with status 200, so check the content type.

## Working here

- Every change starts from an issue and lands through a PR. The maintainer merges.
- Each branch keeps `docs/worklog/<issue>-<slug>.md`, with its next action first.
- A decision that crosses a boundary gets an `AD-n` entry in `docs/DESIGN.md` first.
- Write "the maintainer", never a name. No AI trailers or session links in commits or PRs.
