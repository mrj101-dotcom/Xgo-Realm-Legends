# Contributing to Realm Legends

Thanks for wanting to help! This project is owned by Joel Garland / Xgo.
Contributions are welcome — here's how to help, and what the rules are.

## Ownership and licence — please read first

- © 2026 Joel Garland / Xgo — All rights reserved.
- This project is **not** under a permissive open-source licence (no MIT / Apache / GPL).
  Do not copy, redistribute or use it commercially without permission.
- **By contributing, you agree your contribution is licensed to Joel Garland / Xgo
  under this project's licence**, and Joel / Xgo owns the combined work.
  You keep credit for your contribution (see "Credit" below) but you do not
  gain ownership of the project.
- **No payment is promised** for contributions. Do not contribute expecting
  payment, a share of sales, or a job. There is no real money involved in
  contributing here.

## Permission — nobody adds code without Joel's permission

**No code goes into this project without Joel's permission. No exceptions.**

- **No direct pushes.** Nobody except Joel pushes directly to `main` (or any
  protected branch). All changes must come in as a **pull request** from a fork
  or a feature branch.
- **Joel's approval is required.** Every pull request needs **at least one
  approval from Joel (@mrj101-dotcom)** before it can be merged. See
  `CODEOWNERS` — Joel is the code owner for every file (`* @mrj101-dotcom`),
  so GitHub requests his review on every pull request.
- **Joel merges only.** Only Joel merges pull requests. Do not merge your own
  pull request, and do not ask someone else to merge it for you.
- **No force-push.** Never force-push to `main` or to a pull-request branch
  that is under review.
- **No deleting branches.** Do not delete `main` or anyone else's branch.
- **No bypassing.** Branch protection is turned on for `main` (see
  `BRANCH-PROTECTION.md`): it requires a pull request, requires 1 approval,
  requires review from the code owner, dismisses stale reviews, and does not
  allow bypassing — not even for admins. If you think you have found a way
  around it, report it instead of using it.
- **If you are not sure, ask first.** Open an issue and ask Joel before
  writing code. Work done without permission may be declined, even if it is
  good work.

## How to help

Good contributions include:

- Bug fixes (with a clear description of the bug and how to reproduce it)
- Small improvements to the interface, text, or accessibility
- Tests for existing features
- Documentation fixes and clearer instructions
- New features — but please open an issue first to discuss a big feature
  before writing a lot of code, so work doesn't go to waste

## How to contribute

1. **Fork** this repository on GitHub.
2. Create a branch for your change, e.g. `fix/health-bar-overlap`.
3. Make your change. Keep it focused — one change per pull request.
4. **Test it before submitting** (see "Testing" below).
5. Open a **pull request** against the `main` branch, describing:
   - what you changed and why
   - how you tested it
   - anything that still needs a decision
6. Be patient and kind in review. Changes may be edited, asked about, or
   declined. That is normal.

## Testing before you submit

- Run the project's own tests if it has any (`test.js`, `npm test`, or the
  test command in the README) and make sure they pass.
- For apps/games: open the main file in a browser at phone size (about
  375 px wide) and check nothing overlaps, nothing scrolls sideways, and
  every button works.
- For smart contracts: compile with the Solidity version in the README
  (solc 0.8.26 unless stated otherwise) with no errors or warnings.
- Do not submit untested code.

## Code style

- Keep the project's existing style: same layout, same naming, same tone.
- Keep files separate — one app / one contract per file, as the project does.
- Keep it honest: do not add fake claims (no fake "live" data, no fake
  real-money, no fake military / medical / banking status, no copied logos
  or branding). Demo limits must stay labelled as demo.
- Keep the copyright notice at the top of files you touch. Do not remove it.

## Do not submit

- **Other people's work.** Do not copy code, text, images, logos or assets
  from other projects, games, films or brands. Only original work, or work
  you have the right to contribute.
- Offensive, harassing or discriminatory content — see CODE_OF_CONDUCT.md.
- Spam, advertising, or links to unrelated products.
- Real personal data (names, emails, phone numbers, addresses, ID numbers,
  passwords, keys, wallet seeds). Never put secrets in a pull request.
- Changes that make a demo claim to be real (e.g. claiming a demo app is a
  live bank, a real medical device, or military-grade).

## Credit

Contributors are credited in the pull request history on GitHub. If the
project keeps a contributors list, your name (as on GitHub) will be added
there on request.

## Questions

Open a GitHub issue with your question. Please be clear and polite, and
remember this is a small project run by one person.
