# How the releases are made

This repository holds only the build and signing workflows and the releases. The game's source is in [Pannoniae/pirates](https://github.com/Pannoniae/pirates) (upstream) and, for the extras, on the `extras` branch of [scottso/pirates](https://github.com/scottso/pirates), which is upstream's `main` plus the extras. Nothing here writes to either of them.

| Workflow | Makes | Where it goes |
|---|---|---|
| `sign-macos.yml` | the signed Mac disk image of an official release | that release on Pannoniae/pirates64, and a release `<version>` here |
| `extras.yml` | the extras build for macOS, Linux and Windows | a release `<version>-extras.0` (then `.1`, `.2`) here |

Both look for something to do on a schedule (`sign-macos.yml` every 15 minutes, `extras.yml` every hour; GitHub often runs them later) and can be started by hand. GitHub turns schedules off after 60 days without activity in the repository; `gh workflow enable <file>` turns them on again.

## Approval and secrets

Every job that signs runs in the environment `signing`: it waits for the maintainer's approval (14 days at most) and only the `main` branch may use it. Its secrets: `MACOS_CERT_P12_BASE64`, `MACOS_CERT_PASSWORD`, `NOTARY_KEY_P8_BASE64`, `NOTARY_KEY_ID`, `NOTARY_ISSUER_ID`, `APPLE_TEAM_ID`, and `PIRATES64_TOKEN` (writes to pirates64; used by `sign-macos.yml` only). The jobs that compile code have none of them and a read-only token.

`gh workflow run check-token.yml -R scottso/pirates-releases --ref main` checks that `PIRATES64_TOKEN` can still write to pirates64 and shows when it expires (it needs an approval and changes nothing). `sign-macos.yml` makes the same check before it signs.

## Official releases (`sign-macos.yml`)

1. **detect** takes the releases of pirates64 from 1.3.1 on (`SIGN_SINCE`; 1.3 and older are left alone) and finds the upstream `release.yml` run whose Windows and Linux files are byte-identical to the release's.
2. **build** runs only when that run has no usable Mac artifact: it builds the same commit, without secrets.
3. **sign** signs, notarizes and staples the app, puts it in a disk image (`macos/sign/dmg.sh`), and does the same to the image. `macos/sign/p64dmg.sh` puts it on pirates64 with a `.sha256` file, which is uploaded last and marks the release as done. It replaces upstream's unsigned Mac file only when that is exactly the file that was signed. `macos/sign/p64notes.sh` corrects the line of the notes that says the Mac build is not notarized.

If only one of the two places has the signed image, it is copied to the other one, not signed again. A release whose signing failed is not tried again on its own.

```bash
gh workflow run sign-macos.yml -R scottso/pirates-releases --ref main -f release=<version>     # sign, repair or retry one release
```

The workflow's inputs describe its dry run and its test mode, which really signs but publishes only a prerelease here. Run the test mode after changing the certificate, the notary key or the runner image.

## Extras release (`extras.yml`)

1. **detect** takes the commit at the head of the `extras` branch. On a schedule it is skipped when a release was already made from it, when its build failed or was rejected before, or when another run is active.
2. **build**, **build-linux** and **build-windows** compile it. Only the Mac build is required: a failed Linux or Windows build makes the run red, and the release goes out without that file.
3. **sign** signs the Mac app and its disk image, checks that GitHub shows the source commit as Verified, and publishes the release with `SHA256SUMS.txt`.

The release's tag is on this repository's `main`, because the source commit is not here; the notes link the exact source commit.

```bash
gh workflow run extras.yml -R scottso/pirates-releases --ref main -f dry_run=true     # builds everything, signs ad hoc, publishes nothing
gh workflow run extras.yml -R scottso/pirates-releases --ref main                     # a real release
```

- `extras.txt` lists the branches that `extras` contains, for the notes. Each must be an ancestor of `extras`.
- `macos/extras/player-notes.txt` holds the text of "New since" bullets that upstream's own text does not explain to players. The build job lists the missing ones; lines pushed before the approval are used.

## No Mac runner (`retry-mac.yml`)

GitHub sometimes has no Mac free and cancels the job after about 15 minutes. `retry-mac.yml` starts such jobs again, up to 8 attempts in all, and keeps the finished ones. It leaves every other failure alone. If a sign job got no runner, its next attempt needs a new approval.
