# Syft with a few edits

This is [Syft](https://github.com/anchore/syft) by Anchore with a few small edits that
let a Go program that uses it as a library link to a smaller size. It is not made or supported by Anchore.

- Do not report a problem with these edits to the original Syft project.
- The branch is `patched`. It holds one commit per Syft release, and our edits.
- A version here is Syft's version plus ours: `v1.58.0-patched.1` is Syft v1.58.0 with our edits.
- `patched/UPSTREAM_VERSION` says which Syft release this is.

## What we changed, and why

Syft looks some methods up by name while it runs. One such call makes the Go linker keep every unused
function of every library in the program, which can add tens of megabytes. Six files
do the same work without that. Each edit has a `Changed from upstream` comment. No scan result changes.

| File | Edit |
|---|---|
| `syft/pkg/collection.go` | Copies a package with a plain assignment |
| `syft/linux/identify_release.go`, `syft/format/syftjson/to_syft_model.go` | Compare with the standard library |
| `syft/pkg/cataloger/internal/binutils/classifier.go`, `classifier_package.go` | Fill version placeholders with a small function of our own |
| `syft/format/encoders.go` | The user-template output format is switched off |

To see all our edits to one release: `git fetch https://github.com/anchore/syft.git tag v1.58.0 --no-tags`,
then `git diff v1.58.0 patched -- syft`. Delete that tag again afterwards with `git tag -d v1.58.0`.

## How it updates

1. Every night the `update` action looks for a new Syft release.
2. It puts our edits on top, builds the result and runs the tests.
3. If they pass, it waits, and GitHub sends the owner a request for approval.
4. **Open the request, read what changed, and choose Review deployments > publish > Approve and deploy.
   That is the one manual step.**
5. The action moves `patched` and makes the tag, for example `v1.60.0-patched.1`.

- Nothing is published before the approval. To refuse an update, choose Reject.
- An update waits up to 30 days. The next nightly run offers it again.
- While one waits, a newer release waits behind it. To take the newer one, reject the first.
- If step 2 fails, nobody is asked, nothing changes, and an issue is opened here.
- The approver is set in **Settings > Environments > publish > Required reviewers**.

This updates only this repository. A program that uses it stays on the tag its `go.mod` names.

## How to update Syft by hand

Use this for an urgent security fix, or when the action is down. The quickest way is the action's page,
**Actions > update > Run workflow**, with the same approval. On your own machine you need Go, Docker and push access:

```sh
git switch patched && git pull
patched/update.sh              # the newest Syft release
patched/update.sh v1.60.0      # or one you name
```

It leaves one commit on a new branch, and prints the push command. Push it, and open a pull request:

```sh
git push -u origin update/v1.60.0
gh pr create --base patched --title "Syft v1.60.0" --body "Syft v1.60.0, with our edits on top."
```

## When it stops

**"CONFLICT": Syft changed the same lines as our edits.**

1. Run `patched/update.sh` on your machine. It stops at the same place and names the files.
2. Open each file. Keep Syft's new code, and make our edit again so that it does the same job.
3. Finish it, with the version you are moving to:

   ```sh
   git switch -c update/v1.60.0
   echo v1.60.0 > patched/UPSTREAM_VERSION
   git add -A
   patched/update.sh --verify
   git commit -m "Syft v1.60.0"
   git push -u origin update/v1.60.0
   ```

   Then open a pull request into `patched`, as above.

To give up instead: `git reset --hard`.

**"These functions look a method up by name".** Syft added a new call of the kind we removed. Find what
calls the named function, change it as our other edits do, then finish as above.

**A test fails.** Read whether our edit or Syft's change broke it. Do not skip a test to get through.

## When you change our edits without a new Syft release

Open a pull request into `patched`. After the merge the next number is tagged, for example
`v1.58.0-patched.2`. Never move or reuse a tag: Go remembers what each one held.

## Licence

Syft is Copyright (c) Anchore, Inc., under the Apache License 2.0. `LICENSE`, `COPYRIGHT` and
`CONTRIBUTORS.md` are Syft's own and stay as they are.
