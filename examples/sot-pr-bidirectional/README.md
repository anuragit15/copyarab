# Bi-directional sync: source-of-truth + PR reverse (daily)

A ready-to-use Copybara setup for keeping two **private** GitHub repos in sync,
with one repo as the **source of truth (SoT)** and the other as a **mirror**.
Both directions land as **Pull Requests** (a human merges them), and the sync
runs **once a day** via GitHub Actions.

| Direction | Mode | Result |
|-----------|------|--------|
| `sot_to_mirror` (SoT → mirror) | `SQUASH` | one combined commit per PR on the mirror |
| `mirror_to_sot` (mirror → SoT) | `ITERATIVE` | each mirror commit replayed into the review PR on the SoT |

> Copybara replays commits as **new** commits (SHAs differ across repos) and
> appends a `GitOrigin-RevId` label to each message. Origin merge commits are
> linearized, not reproduced.

## Setup

1. **Pick a driver repo** — the repo where this config + workflow live and where
   the scheduled job runs. Usually the source-of-truth repo.

2. **Copy the files into the driver repo:**
   - `copy.bara.sky` → repo root
   - `copybara-sync.yml` → `.github/workflows/copybara-sync.yml`

3. **Fill in the 4 placeholders** in `copy.bara.sky`:
   `SOT_URL`, `MIRROR_URL`, `SOT_BRANCH`, `MIRROR_BRANCH`.
   To sync only specific folders, narrow the `SYNCED_FILES` glob.

4. **Create the token secret.** Generate a PAT with access to **both** repos
   (classic: `repo`; fine-grained: `Contents` read+write + `Pull requests`
   read+write on both). Add it to the driver repo as a secret named
   **`COPYBARA_TOKEN`** (Settings → Secrets and variables → Actions).

5. **First run — initialize history.** Run the workflow manually once with
   `init_history` checked (Actions → copybara-sync → Run workflow). This passes
   `--init-history`, which the iterative direction needs to anchor its first
   import. Leave it unchecked for all later runs.

6. **Steady state.** The cron (`0 6 * * *`, 06:00 UTC) runs both directions daily
   with `--ignore-noop`, opening/refreshing:
   - `copybara/from-sot` PR on the mirror
   - `copybara/from-mirror` PR on the SoT

   Merge those PRs to land the changes.

## Notes & caveats

- **PRs are automatic; merges are not.** The daily job keeps the PRs up to date;
  landing changes is a manual merge (the review gate you chose).
- **Same-file concurrent edits** on both repos can still produce a conflict on the
  reverse PR — copybara does not auto-merge. Resolve on the PR.
- **`--ignore-noop`** prevents the job from failing when a direction has nothing
  new (e.g. content already round-tripped).
- To run locally instead of in CI, use the skill's
  `scripts/setup-credentials.sh` + `scripts/run-copybara.sh`:
  ```
  GITHUB_TOKEN=ghp_xxx ./scripts/setup-credentials.sh
  ./scripts/run-copybara.sh copy.bara.sky sot_to_mirror --ignore-noop --init-history
  ./scripts/run-copybara.sh copy.bara.sky mirror_to_sot --ignore-noop --init-history
  ```
