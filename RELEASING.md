# Releasing

Releases run off `main` through [release-please](https://github.com/googleapis/release-please) in
manifest mode. `.github/workflows/main.yml` calls three shared workflows from
[zgeoff/tools](https://github.com/zgeoff/tools): `release-please.yml` for the release PR and the
tag, `npm-publish.yml` for npm, and `release-assets.yml` for the binaries. Its own `homebrew` job
updates the Homebrew formula. npm publishes through trusted publishing (OIDC), so no npm token
exists anywhere in CI.

## Flow

1. A `feat:` or `fix:` PR merges to `main`.
2. `main.yml` runs the checks, builds and smoke-tests the binaries, and packs the npm tarball.
3. When all three pass, the `release` job runs release-please, which opens or updates the release
   PR: the version bump, `CHANGELOG.md` and the manifest. The job merges the PR once its checks
   pass.
4. The run of that merge tags `@zgeoff/slooks@X.Y.Z` and creates the GitHub release.
5. The same run ships what it built. The `publish` job sends the packed tarball to npm. The
   `release-assets` job attaches the binaries and `SHA256SUMS` to the release and attests them. The
   `homebrew` job then points the formula at those binaries.

Nothing builds again for a release: each release job ships the files that an earlier job of the same
run built and tested.

The `publish` and `release-assets` jobs ship only when the release tag points at the run's own
commit. When another push lands while the merge's run still waits in the queue, the newer run
replaces it. The newer run then tags the release at the older merge commit and ships nothing for it,
with a warning. No workflow in this repo ships that release afterwards.

## Binaries

`binaries.yml` compiles one static binary per platform (`bun run build:binaries`, cross-compiled
from one Linux runner) and smoke-tests each on its own platform with `scripts/smoke-binary.sh`:
`--version`, `help`, `events` with no daemon, and `send` with no token. The PR workflow runs it as a
check, and `main.yml` runs it to build the release files.

The build job stores the binaries and `SHA256SUMS` as the `binaries` artifact and outputs the
SHA-256 of `SHA256SUMS`. The `release-assets` job checks `SHA256SUMS` against that digest and each
binary against `SHA256SUMS`. It uploads each file the release lacks, with `SHA256SUMS` last, and
never replaces a file the release already holds.

The binary is `src/main.ts` compiled; `bin/slooks` imports the same module for a source run.

## One-time setup

### GitHub App

The release App opens and merges the release PR, so the PR's checks and the merge's push run start.
A merge with `GITHUB_TOKEN` would start no workflow.

1. Install the `zgeoff-release-bot` App (GitHub, Settings, Developer settings, GitHub Apps) on
   `zgeoff/slooks`. It needs Contents and Pull requests, read and write.
2. In the repo settings, add the Actions variable `RELEASE_APP_ID` (the App's client ID).
3. Add the secret `RELEASE_APP_PRIVATE_KEY` (the `.pem` contents) to the `release` environment.
   Keep the environment's deployment rule to `main` alone.
4. Repo Settings, Actions, General: check "Allow GitHub Actions to create and approve pull
   requests".

### Required checks

Enable "Allow auto-merge" in the repository settings. Protect `main` with these required checks:
`gitleaks`, `checks`, `binaries / build`, and all four `binaries / smoke (...)` checks from the PR
workflow. Require checks from the GitHub Actions App. Never give the release App a bypass: the
`release` job merges the release PR only after those checks pass on its head.

### Homebrew tap

The formula lives in `zgeoff/homebrew-tap` under `Formula/slooks.rb`. `scripts/build-formula.sh`
prints it from a version and the release's `SHA256SUMS`, and `scripts/update-homebrew-tap.sh`
commits it with a token from the release App:

1. Install the release App on `homebrew-tap` as well.
2. Add the Actions variable `HOMEBREW_TAP` = `homebrew-tap` (the repository name, not the slug).

An empty `HOMEBREW_TAP` skips the `homebrew` job. When the App lacks access to the tap, the job
fails after the binaries are on the release. The job checks the release's `SHA256SUMS` against the
digest the build output, and leaves a formula for a newer version alone. `brew install zgeoff/tap/slooks` then resolves to
that repository.

### npm trusted publisher

On npmjs.com, name repo `zgeoff/slooks`, workflow `main.yml` and environment `release` in the
trusted publisher, and allow `npm publish`. To set it, or to move it after the workflow file or the
environment changes, run this at the repo root with the `npm-first-publish` script from the owner's
`npm-publish` skill:

```sh
npm-first-publish trust . main.yml --env release --replace
```

npm adds a trusted publisher only to a package already on the registry. For a package new to npm,
run `npm login`, then `scripts/first-publish.sh`, which publishes the current version from your
machine and prints the trusted publisher settings to add.

## Troubleshooting

- The release PR is open and nothing merged: check its required checks. The `release` job waits 15
  minutes for them, then leaves the PR open; the next push run tries the merge again. When the token
  step failed, fix the App secret or installation, then rerun the failed jobs.
- The release is tagged and a later job failed: rerun the failed jobs of that run in the Actions
  tab, within 7 days, while its artifacts last. `publish` skips a version npm already holds, and
  `release-assets` uploads only the files the release lacks.
- `release-assets` fails on a file of the same name with other content: a failed upload can leave
  an empty placeholder asset on the release. Delete the placeholder from the release, then rerun the
  failed jobs.
- `publish` fails with `ENEEDAUTH`: npm's trusted publisher is set to another workflow or
  environment. Fix it as [npm trusted publisher](#npm-trusted-publisher) says, then rerun the failed
  jobs.
- To cut a specific version, put `Release-As: X.Y.Z` in the footer of a commit that lands on `main`.
  With squash merges, that is the squash commit body:
  `gh pr merge <n> --squash --body 'Release-As: X.Y.Z'`.
