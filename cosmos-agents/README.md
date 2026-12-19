# Cosmos agents: PR Reviewer and Vulnerability Remediator

System prompts for two [Augment Cosmos](https://docs.augmentcode.com/cosmos/getting-started) experts that review dependency pull requests and propose, test and publish fixes behind two human approvals. They are the prompts from the pilot run on this repository. Real runs: the review and fix of Dependabot [PR #32](https://github.com/harness-community/harness-sample-apps/pull/32) (draft fix [PR #37](https://github.com/harness-community/harness-sample-apps/pull/37)) and the pytest bump in [PR #21](https://github.com/harness-community/harness-sample-apps/pull/21).

| Path | Expert | What it does |
|---|---|---|
| [`pr-reviewer/system-prompt.md`](pr-reviewer/system-prompt.md) | PR Reviewer | Reads one PR at a pinned commit, keeps one sticky PR comment with findings, and hands at most one advisory-backed dependency finding to the remediator in proposal-only mode. |
| [`vulnerability-remediator/system-prompt.md`](vulnerability-remediator/system-prompt.md) | Vulnerability Remediator | Proposes the smallest safe version, then (only after you approve an exact version) patches and tests locally, and (only after a second approval) pushes a fresh branch and opens one draft PR. |

Each file contains only the prompt text, so you can paste it as the expert's `systemPrompt`.

## Before you use them

Replace these placeholders in both prompts:

- `<OWNER>/<REPO>` and `<REPO>`: the one repository the experts may act on. The prompts reject every other repository.
- `<YOUR_GITHUB_LOGIN>`: the only GitHub user whose `/review` comment may start a review.

The remediator prompt has a sentence that is specific to this repository: it says the intentional-fixture guard is relaxed for `<OWNER>/<REPO>` only, because `easybuggy-vulnerable-application` contains deliberately vulnerable dependencies. If your repository has no intentional fixtures, delete that sentence so the remediator stops on them instead.

## Wiring them up

1. Create the remediator first, then the reviewer, as Cosmos expert bundles. The remediator uses the `GITHUB` capability. The reviewer uses `GITHUB` and `CUSTOM_WEBHOOK`, and lists the remediator's expert ID in `workerExpertIds`. See [Configure a Custom Expert](https://docs.augmentcode.com/cosmos/experts-configure-custom) and [Delegating Work](https://docs.augmentcode.com/cosmos/workers-subagents).
2. Validate and apply each bundle with `auggie cloud expert validate -f <bundle>.yaml` and `auggie cloud expert apply -f <bundle>.yaml`.
3. For the `/review` trigger, create a GitHub-type webhook on the Cosmos Webhooks page ([docs](https://docs.augmentcode.com/cosmos/config-webhooks)), add it under your repository's Settings, Webhooks (Issue comments only), and give the reviewer a `webhook` trigger with this filter and the header filter `{"==":[{"var":"x-github-event"},"issue_comment"]}`:

```json
{"and":[{"==":[{"var":"repository.full_name"},"<OWNER>/<REPO>"]},{"==":[{"var":"action"},"created"]},{"==":[{"var":"issue.state"},"open"]},{"!!":[{"var":"issue.pull_request"}]},{"==":[{"var":"sender.type"},"User"]},{"==":[{"lower":[{"var":"sender.login"}]},"<YOUR_GITHUB_LOGIN_LOWERCASE>"]},{"==":[{"lower":[{"trim":[{"var":"comment.body"}]}]},"/review"]}]}
```

Without the trigger you can still launch the reviewer manually and paste a PR URL.

## What is enforced where

The prompts are policy that the agents follow, not a sandbox.

- Enforced by the platform: the webhook filter above (repository, event, sender, exact `/review` text) and each expert's capability list. `GITHUB` is the GitHub API as the connected user, so it is coarse.
- Enforced only by the prompts: the reviewer's single write (one sticky comment), no approving or merging, proposal-only handoff, and the two approvals before patching and publishing.
- Enforced only if you configure it: turn on branch protection (required reviews, no direct pushes) on your default branch so that nothing merges without a person.

No adversarial tests were run against the prompt rules. In the pilot, the agents followed them, including declining an instruction to push to a Dependabot PR directly.
