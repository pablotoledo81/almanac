# Issue tracker: GitHub

Issues and specs for this repo live as GitHub issues. The repo is public, so nothing personal goes in them (see `CLAUDE.md`).

Use `gh api` (REST) for everything. `gh issue` and `gh pr` can fail in cloud sessions, where GraphQL is blocked. Run commands inside the clone, so `gh` fills in `{owner}` and `{repo}`.

## Conventions

- **Create**: `gh api repos/{owner}/{repo}/issues -f title="..." -F body=@<file> -f "labels[]=..."`
- **Read**: `gh api repos/{owner}/{repo}/issues/<n>`, and `.../issues/<n>/comments`
- **List open**: `gh api --paginate "repos/{owner}/{repo}/issues?state=open&per_page=100" --jq '.[] | select(.pull_request == null)'`. Without the filter, pull requests are included.
- **Comment**: `gh api repos/{owner}/{repo}/issues/<n>/comments -F body=@<file>`
- **Add a label**: `gh api repos/{owner}/{repo}/issues/<n>/labels -f "labels[]=..."`
- **Remove a label**: `gh api -X DELETE repos/{owner}/{repo}/issues/<n>/labels/<name>`
- **Close**: `gh api -X PATCH repos/{owner}/{repo}/issues/<n> -f state=closed`

## Pull requests as a triage surface

**PRs as a request surface: no.** _(`/triage` reads this flag.)_

## When a skill says

- **"Publish to the issue tracker"**: create a GitHub issue.
- **"Fetch the relevant ticket"**: read the issue and its comments.

## Wayfinding operations

Used by `/wayfinder`. The **map** is one issue, with **child** issues as tickets. `<id>` below is an issue's database id, not its number: `gh api repos/{owner}/{repo}/issues/<n> --jq .id`.

- **Map**: an issue labelled `wayfinder:map`, holding Notes, Decisions so far and Fog.
- **Child ticket**: an issue labelled `wayfinder:<type>` (`research`, `prototype`, `grilling` or `task`), linked with `gh api repos/{owner}/{repo}/issues/<map>/sub_issues -F sub_issue_id=<id>`.
- **Blocking**: `gh api repos/{owner}/{repo}/issues/<child>/dependencies/blocked_by -F issue_id=<id>`, with the blocker's id. A ticket is unblocked when every blocker is closed.
- **Frontier**: list `.../issues/<map>/sub_issues`. Keep the open ones with no assignee and `issue_dependencies_summary.blocked_by` at 0. The first in map order wins.
- **Claim**: assign it to the owner before any other work: `gh api repos/{owner}/{repo}/issues/<n>/assignees -f "assignees[]=<login>"`.
- **Resolve**: comment with the answer, close the ticket, then add a one-line summary and link to the map's Decisions so far.
