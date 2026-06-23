---
name: copybara-github-sync
description: >-
  Set up and run Google Copybara (https://github.com/google/copybara) to copy
  files and folders between two GitHub repositories — including private repos
  and bi-directional sync. Use this when the user wants to mirror, vendor,
  migrate, or continuously sync code/files/folders from one GitHub repo to
  another, keep two repos in sync, sync a subfolder/subtree between repos, or
  set up automated repo-to-repo syncing (one-way or two-way) with copy.bara.sky
  configs and optional GitHub Actions automation.
---

# Copybara GitHub repo-to-repo sync

[Copybara](https://github.com/google/copybara) is Google's tool for transforming
and moving code between repositories. It is the right tool for copying files and
folders between two GitHub repos and keeping them in sync, because it tracks
already-synced revisions via a `GitOrigin-RevId` label in commit messages, so
re-runs are idempotent and safe to schedule.

This skill helps you: install/run copybara, configure private-repo
authentication, write `copy.bara.sky` configs for one-way **and** bi-directional
sync, and (optionally) automate it with GitHub Actions.

## How copybara works (mental model)

- A **workflow** has an `origin` (source repo) and a `destination` (target repo).
  Each run reads new commits from the origin and writes them to the destination.
- **`origin_files`** selects which paths copybara reads from the origin;
  **`destination_files`** declares which paths copybara is allowed to
  write/delete at the destination. Anything in `destination_files` but not
  produced by the origin gets deleted, so scope it carefully.
- Copybara stamps each destination commit with `GitOrigin-RevId: <origin sha>`.
  On the next run it reads that label to know where it left off → idempotent.
- **Bi-directional = two opposite workflows** (A→B and B→A). Copybara has no
  native two-way mode; you run both directions and the `GitOrigin-RevId` label +
  no-op detection prevent infinite ping-pong. Read `reference.md` before doing
  this — there are real caveats (conflicts, identical-content no-ops).

## Modes

- `SQUASH` (default): collapse all pending origin changes into one destination
  commit. Simplest; loses individual commit history.
- `ITERATIVE`: replay origin commits one-by-one, preserving history.
- `CHANGE_REQUEST` / `CHANGE_REQUEST_FROM_SOT`: open a PR at the destination
  instead of pushing directly (review-gated sync). See `reference.md`.

## Workflow for setting this up

Follow these steps. Ask the user for the values in step 1 if not provided.

### 1. Gather inputs
Collect: source repo URL + branch, destination repo URL + branch, which
files/folders to sync (whole repo, or specific subfolders), whether they want
one-way or bi-directional, and direct-push vs PR-based. Confirm both repos
exist and the token has access.

### 2. Choose and copy a template
Copy the matching template from `templates/` into the working repo as
`copy.bara.sky` and fill in the placeholders (URLs, branches, globs):
- `templates/copy.bara.sky.oneway` — one direction (source → destination).
- `templates/copy.bara.sky.bidirectional` — two workflows for two-way sync.

For syncing only a subfolder, narrow `origin_files`/`destination_files` globs and
use `core.move(...)` to relocate paths. See `reference.md` for transformations.

### 3. Set up credentials for private repos
Both git operations and the GitHub API use a **GitHub Personal Access Token**.
- Classic PAT: `repo` scope. Fine-grained PAT: `Contents` read+write (and
  `Pull requests` read+write if using PR mode), granted on **both** repos.
- Run `scripts/setup-credentials.sh` (reads `GITHUB_TOKEN`) to write
  `~/.git-credentials` and set a git author identity. Copybara reads this store
  for both `git push/fetch` and GitHub API calls. Never commit the token.

### 4. Validate the config
```
copybara validate copy.bara.sky <workflow_name>
```
(or via Docker, see below). Fix any Starlark errors before migrating.

### 5. Run it
Use `scripts/run-copybara.sh`, which auto-detects Docker / local jar / `copybara`
on PATH. First run against an empty or unrelated destination history needs
`--init-history`:
```
./scripts/run-copybara.sh copy.bara.sky push_to_destination --init-history
```
Subsequent runs:
```
./scripts/run-copybara.sh copy.bara.sky push_to_destination
```
For bi-directional, run both workflow names (each direction), typically with
`--ignore-noop` so identical-content re-syncs don't error out.

### 6. (Optional) Automate
Copy `templates/github-actions-sync.yml` to `.github/workflows/` in the repo
that should drive the sync. Add the PAT as a repo secret (e.g. `COPYBARA_TOKEN`)
and adjust the cron schedule. It runs copybara in Docker on a schedule and on
manual dispatch.

## Running copybara — install options

Copybara has no prebuilt binary release; pick one:

- **Docker (recommended, no build toolchain needed).** Clone copybara once and
  build the image: `git clone https://github.com/google/copybara && cd copybara
  && docker build --rm -t copybara .`. Then run from your config dir, mounting
  credentials. The entrypoint honors env vars `COPYBARA_SUBCOMMAND` (default
  `migrate`), `COPYBARA_CONFIG` (default `copy.bara.sky`), `COPYBARA_WORKFLOW`
  (default `default`), `COPYBARA_SOURCEREF`, `COPYBARA_OPTIONS`:
  ```
  docker run --rm \
    -v "$(pwd)":/usr/src/app \
    -v ~/.git-credentials:/root/.git-credentials:ro \
    -v ~/.gitconfig:/root/.gitconfig:ro \
    -e COPYBARA_WORKFLOW=push_to_destination \
    -e COPYBARA_OPTIONS='--ignore-noop' \
    copybara
  ```
- **Build from source with Bazel:**
  `bazel build //java/com/google/copybara:copybara_deploy.jar`, then
  `java -jar bazel-bin/java/com/google/copybara/copybara_deploy.jar migrate copy.bara.sky <workflow>`.
- **`copybara` on PATH** if already installed:
  `copybara migrate copy.bara.sky <workflow> [SOURCE_REF]`.

`scripts/run-copybara.sh` wraps all three.

## Key gotchas (verify these)

- `destination_files` deletes anything it covers that the origin doesn't supply.
  When syncing a subfolder, scope it to that subfolder only.
- First run usually needs `--init-history`. Without it copybara errors that it
  can't find a prior `GitOrigin-RevId`.
- Bi-directional sync needs care: see `reference.md` for the loop-prevention and
  conflict caveats before promising the user a clean two-way mirror.
- Use a dedicated bot identity / token; the token must reach **both** repos.

See `reference.md` for full config field reference, PR-based sync, bi-directional
caveats, transformations, and troubleshooting.
