# Branch protection — how Joel turns it on

This is how Joel makes sure nobody can add code to `main` without his
permission. It is a GitHub repository setting, not a file — this guide just
records the exact steps so it is done the same way on every repo.

## What it does

Once turned on for `main`:

- Nobody can push directly to `main` — every change must go through a pull
  request.
- Every pull request needs at least 1 approval from Joel (@mrj101-dotcom),
  who is the code owner for all files (see `CODEOWNERS`).
- A pull request cannot be merged until the code owner has reviewed it.
- If the pull request changes after Joel approves it, the approval is
  dismissed and he must review it again.
- Nobody can bypass these rules — not even repository admins.
- Nobody can force-push to `main` or delete `main`.

## Steps (Joel, on github.com, signed in as mrj101-dotcom)

1. Open the repository, click **Settings** (top menu).
2. In the left sidebar, click **Branches** (under "Code and automation").
3. Under "Branch protection rules", click **Add branch protection rule**
   (or **Add rule**).
4. In **Branch name pattern**, type `main`.
5. Tick **Require a pull request before merging**.
   - Tick **Require approvals** and set it to **1**.
   - Tick **Dismiss stale pull request approvals when new commits are pushed**.
   - Tick **Require review from Code Owners**.
   - Tick **Require approval of the most recent reviewable push** (if shown).
6. Tick **Require status checks to pass before merging** only if the repo has
   status checks set up; leave it off otherwise.
7. Tick **Do not allow bypassing the above settings**.
8. Tick **Block force pushes** and **Restrict deletions** (usually ticked by
   default once the rule is on — check they are on).
9. Click **Create** (or **Save changes**).

## Check it worked

1. Try to push a small change directly to `main` from another account — it
   must be rejected.
2. Open a test pull request — GitHub must request a review from
   @mrj101-dotcom, and the Merge button must stay blocked until he approves.
3. Repeat for every Xgo repo. Each repo has its own rule; turning it on in
   one repo does not turn it on in the others.

## Files that go with this

- `CODEOWNERS` — `* @mrj101-dotcom` (Joel owns and must review every file).
- `CONTRIBUTING.md` — "Permission" section, with the same rules in plain
  language for contributors.
