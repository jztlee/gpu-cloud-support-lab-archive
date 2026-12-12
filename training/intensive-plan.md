# CoreWeave TSE III: interview intensive (Dec 12–16)

Format for every item: **guided first** (Claude walks you through it), then **`./lab redo` solo** (timed, no help).
Everything runs **locally and free** (kind + Docker). No AWS needed.

## Coverage vs. the original 40-scenario spec

| Spec # | Scenario | Lab id | Status |
|---|---|---|---|
| 1 | GPU Pending, insufficient GPUs | `gpu-insufficient` | ✅ done solo |
| 2–3 | Unavailable GPU model / selector mismatch | `wrong-gpu-model` | ⬜ |
| 4 | Untolerated GPU taint | `untolerated-taint` | ⬜ |
| 5 | GPUs no longer advertised | `gpu-not-advertised` | ✅ guided |
| 6 | Cordoned node | `cordoned-nodes` | ✅ done solo |
| 7 | Node NotReady (kubelet) | `node-notready` | ✅ guided |
| 8 | GPU quota exhaustion | `gpu-quota` | ✅ guided |
| 9, 34 | GPU health degradation / GPU alert | `gpu-xid` | ✅ guided |
| 10 | GPU utilisation anomaly | `gpu-util-anomaly` | 🆕 |
| 11, 16 | CrashLoopBackOff / bad config | `crashloop-config` | ⬜ |
| 12 | ImagePullBackOff | `image-pull` | ⬜ |
| 13 | OOMKilled | `oomkilled`, `limitrange-default` 🆕 | ⬜ |
| 14 | Liveness probe | `liveness-probe` | 🆕 |
| 15, 22 | Readiness / no healthy endpoints | `readiness-probe` | ⬜ |
| 17 | Missing Secret | `missing-secret` | ⬜ |
| 18 | Failed Job | `rbac-serviceaccount`, `pvc-pending`, `netpol-dns` (all fail the ETL Job) | ⬜ |
| 19, 39 | CoreDNS failure / platform escalation | `coredns-outage` | 🆕 |
| 20, 38 | NetworkPolicy block / customer issue reported as platform outage | `netpol-dns` | ⬜ |
| 21 | Wrong Service selector | `service-selector` | ⬜ |
| 23 | Wrong targetPort | `target-port` | 🆕 |
| 24 | PVC Pending | `pvc-pending` | ⬜ |
| 25 | Storage attachment/mount | `storage-affinity` | 🆕 |
| — | Load balancing (bad backend in pool) | `lb-rogue-endpoint` | 🆕 |
| — | LimitRange max (assessment Q K4) | `limitrange-max` | 🆕 |
| — | CKS node lifecycle: pending reboot stalled by non-interruptible pod | `lifecycle-stalled` | 🆕 |
| — | Slurm/SUNK: drained node, pending job | Linux drill `slurm` | 🆕 |
| — | Practical: REST API + JSON (mark machines offline) | Linux drill `fleet-api` | 🆕 |
| 26 | AWS security group | AWS-only; talk-through in mock interview | 📖 |
| 27–31 | CPU / memory / disk / failed service / permissions | Linux drills `resources`, `systemd`, `perms` | 🆕 |
| 32–33 | Prometheus scrape failure / misleading Grafana | `scrape-failure` | 🆕 |
| 35–36 | RBAC / ServiceAccount | `rbac-serviceaccount` | ⬜ |
| 37 | Multi-tenant isolation failure | `tenant-isolation` | 🆕 |
| 40 | Multi-layer, 2 root causes | `multi-layer` | 🆕 |

Linux drills (`./lab linux list`): hosts, route, dns, sudoedit, systemd, perms, text (awk/sed/grep), regex, disk (dd/mount),
files (rmdir/FHS), kernel (config/GRUB), vim, resources. Together they cover **every** topic from the assessment.

## Schedule

**Study files** (read, then answer out loud), plus CoreWeave's own support articles listed at the end of `mock-interview.md`: `assessment-review.md`, `concepts-qa.md` (20 Qs), `hpc-gpu-primer.md`, `mock-interview.md`.

**Sat evening (2 h)**
- Read `training/assessment-review.md` (20 min). Fix the 3 wrong answers in your head.
- `concepts-qa.md` Q1–Q8 out loud (30 min).
- Linux drills: `sudoedit`, `hosts`, `route` (guided → solo).
- `hpc-gpu-primer.md`: the XID table (who acts on each code) and the Node lifecycle section.

**Sun (6–7 h), the core day**
- AM: K8s workloads: `crashloop-config`, `liveness-probe`, `readiness-probe`, `oomkilled` + `limitrange-default`.
- Midday: networking/LB: `service-selector`, `target-port`, `lb-rogue-endpoint`, `netpol-dns`, `coredns-outage` (compare the last two: customer vs platform).
- PM: Linux drills: `systemd`, `text`, `regex`, `perms`, `disk`, `files`. K8s: `lifecycle-stalled`, `wrong-gpu-model`, `untolerated-taint`.
- Evening: `hpc-gpu-primer.md` (30 min) + `concepts-qa.md` Q9–Q20 out loud. Then **mock interview #1** (Rounds 1–3, 30 min).

**Mon (interview day)**
- 60-min warm-up only: 2 solo redos you already know + `kernel` and `vim` drills, then re-read the XID table and Q17–Q18. Then stop and rest before the call.

**Tue**
- NCCL slow-training answer out loud (primer playbook) + Linux drills `slurm` and `fleet-api`; mock Rounds 4b–4c.
- Storage + limits: `pvc-pending`, `storage-affinity`, `limitrange-max`, `gpu-quota` solo.
- Observability: `scrape-failure`, `gpu-util-anomaly`, `gpu-xid` solo (Grafana).
- Security: `tenant-isolation`, `rbac-serviceaccount`.
- `multi-layer` (the senior-level one). **Mock interview #2: the full 45 min, including Round 4 (escalation, comms, ticket QA, mentoring).**

**Wed (interview day)**
- Warm-up: 2 solo redos + review your incident reports + the primer's one-liners, then rest.

## How to talk about it (honest framing)
> "To prepare, I built a separate Kubernetes training lab: first on EKS, then locally on kind. It has simulated H100/A100 GPU nodes and three fictional customers. I worked through incidents across GPU scheduling, node management, networking, storage, observability and Linux, guided first and then solo against the clock."

Only cite incidents you have actually completed solo (`./lab score`).
