# Merge conflict: resolution write-up

## Scenario (planned conflict)

Two branches were created from the same commit (`1a98f9f`) and both edited the same line of README.md ("Status: In development"):

| Branch | Change |
|--------|--------|
| `docs/status-deployed` | `Status: Deployed behind nginx and managed by systemd.` |
| `docs/status-secured`  | `Status: Secured with SSH keys and a ufw firewall.` |

`docs/status-deployed` was merged first (PR #5). Merging `docs/status-secured` (PR #6) would then overwrite that line, so GitHub reported "This branch has conflicts that must be resolved".

## How the conflict was triggered

```bash
git checkout docs/status-secured
git fetch origin
git merge origin/main
```

Output:

```
Auto-merging README.md
CONFLICT (content): Merge conflict in README.md
Automatic merge failed; fix conflicts and then commit the result.
```

`git status` showed `both modified: README.md`, and the file contained conflict markers:

```
<<<<<<< HEAD
Status: Secured with SSH keys and a ufw firewall.
=======
Status: Deployed behind nginx and managed by systemd.
>>>>>>> origin/main
```

- The section between `<<<<<<< HEAD` and `=======` is the current branch (`docs/status-secured`).
- The section between `=======` and `>>>>>>> origin/main` is the incoming change from main.

## Resolution

Both statements were true, so they were combined into one line and the markers were removed:

```
Status: Deployed behind nginx and managed by systemd, secured with SSH keys and a ufw firewall.
```

I verified that no markers remained (`grep -c '<<<<<<<\|>>>>>>>' README.md` returned 0), then completed the merge:

```bash
git add README.md
git commit -m "merge: resolve README status conflict between deployed and secured branches"
git push
```

The resolving merge commit is `3ff1c56`. PR #6 then merged cleanly (`fb028e0`).

## Lessons learned

- Conflicts happen when two branches change the same lines; Git cannot decide which change is correct.
- Resolve by understanding both changes, not by blindly picking one side.
- Merge the target branch into the feature branch locally, so the pull request merges cleanly.
- Always remove every marker and re-check the file before committing.
