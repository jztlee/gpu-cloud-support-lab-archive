# Handoff: where training stands and how to resume

_Last updated 2026-12-12. Written so a new Claude session (or project) can pick up without the old chat._

## Goal
Interview prep for **CoreWeave Technical Support Engineer III (Cloud)**. Technical interviews: **Mon Dec 14** and **Wed Dec 16, 2026**.
Earlier steps: CoderPad assessment (passed), recruiter screen Dec 2.

## How Lee likes to train
- **Guided first, then solo:** `./lab next --guided` (Claude walks through it, not scored), then `./lab redo` (solo, timed).
- Short, plain messages; at most ~3 commands at a time, each with "what to look at".
- Simple commands first (`get`, `describe`, `logs`, `describe node`); explain where any advanced flag comes from.
- Editor: **nano** (`KUBE_EDITOR=nano`). The 4-step routine: get pods → describe pod (Events) → logs --previous → describe node → fix → `./lab verify`.

## Rules
- **No paid infrastructure without Lee's explicit approval** (cost estimate first). Prefer the free local lab.
- **Ask before pushing to GitHub.** The repo is public: scan for secrets/account IDs/IPs before every push.
- Never store credentials, kubeconfigs or Terraform state in git (`.gitignore` covers `.lab-state/`, `*.tfstate`, `terraform.tfvars`).
- Never give incident answers unprompted; use progressive hints. Be honest that GPUs are **simulated**.

## Progress (from `.lab-state/progress.json`, local only)
| Scenario | Result |
|---|---|
| gpu-insufficient | guided + **solo 11 min** |
| cordoned-nodes | guided + **solo 14 min** |
| gpu-quota, gpu-not-advertised (graded 65/100), gpu-xid, node-notready | guided |

Everything else is not yet practised. Weak spots: writing the customer update and the incident report (lost 20 points on INC-0007).

## What's in the repo
- **Lab:** 29 Kubernetes incidents (`./lab list`), 15 Linux drills (`./lab linux list`).
- **Study files (`training/`):** `intensive-plan.md` (schedule + spec coverage), `assessment-review.md` (checked answers; 3 corrected), `concepts-qa.md` (26 Qs), `hpc-gpu-primer.md` (CKS node lifecycle, XIDs, NCCL, SUNK, verified against CoreWeave docs), `mock-interview.md` (say "start mock interview"), `support-playbook.md`, `cheatsheet.md`.
- **Reports:** `incident-reports/` (5 completed).

## Current state / open items
1. **Local lab not yet run or tested.** It needs Docker Desktop running and kind installed (`brew install kind`). Then:
   ```bash
   scripts/local-up.sh                                      # kind cluster + platform (~10 min)
   python3 simulator/validators/selftest.py                 # instructor self-test of all incidents
   ./lab linux up                                           # build the Linux drill box
   ```
   The new incidents and drills (especially `slurm`) have **not** been self-tested yet. Test before training on them.
2. **AWS teardown from Dec 2 is unverified.** The EKS lab was set to auto-delete at 2026-12-02 20:00 UTC via a Lambda reaper.
   After `aws sso login --sso-session secure-platform`, run `scripts/inventory.sh`. If the cluster is gone, run `scripts/down.sh`
   to remove the free leftovers (VPC, IAM roles, Lambda). If it still exists, it has been costing about $7/day: run `scripts/down.sh` now.
   The account ID lives only in the local `.lab-state/env` (gitignored).
3. **Mock interviews** not yet done (#1 before Monday, #2 before Wednesday).

## Resume commands
```bash
cd ~/Desktop/Projects/gpu-cloud-support-lab
git pull
./lab score          # progress
./lab next --guided  # next incident, guided
./lab linux list     # Linux drills
```
