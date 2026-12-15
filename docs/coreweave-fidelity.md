# How this lab is modeled on CoreWeave's public documentation

_Audit date: 2026-12-12. Sources: docs.coreweave.com (CKS, node lifecycle, support articles, ticket templates, instances, cluster components)._

## Why I built it this way

A support engineer at a GPU cloud spends their day between two worlds: the customer's
symptom ("my pods are Pending", "step time doubled") and the platform's own signals
(node lifecycle labels, cordon reasons, XIDs, events). I wanted to practise the
translation between the two, so I audited the lab against CoreWeave's published docs and
changed it wherever the simulation used generic names for something CoreWeave documents
precisely. The GPUs are simulated (KWOK nodes plus a simulated device plugin and DCGM
exporter); the Kubernetes behaviour around them is real.

## What the lab now mirrors

| Area | What CoreWeave documents | What the lab does |
|---|---|---|
| Instance types | Instance IDs such as `gd-8xh100ib-i128` and `gd-8xa100-i128` in `node.kubernetes.io/instance-type` and `node.coreweave.cloud/type` | Simulated H100 and A100 nodes carry those IDs, the 128 vCPU / 2 TB shape, and CoreWeave region/zone naming (`US-EAST-04A`) |
| Node lifecycle | `node.coreweave.cloud/state` and `pending-state` labels, `production` → `production-reboot` / `triage` transitions | Every GPU node carries a lifecycle state; one scenario reproduces a pending reboot end to end |
| Cordon reasons | `node.coreweave.cloud/cordonReason` annotation (`NLCCPendingExitProduction`, `NeedsTriage`, `AdminTemporaryFailure`); an empty value means a plain `kubectl cordon` | Cordon scenarios use the same annotation, and the triage routine starts by reading it |
| Lifecycle events | `CWNCPhaseNccPendingChange` and `CWNCPhasePendingTenantWorkloadRunning`, read with `kubectl events --for node/<name>` | The lab emits events with those reasons and message shapes |
| Interruption labels | `qos.coreweave.cloud/interruptable` (historic spelling), `qos.coreweave.com/graceful-interruptible`, `qos.coreweave.com/explicit-eviction` | Customer workloads carry these labels where CoreWeave recommends them |
| Taints | Soft GPU taint `is_gpu=true:PreferNoSchedule`; eviction taints not to be tolerated; no `NoExecute` custom taints on GPU nodes (they block HPC Verification) | Simulated GPU nodes carry `is_gpu`; dedicated capacity uses a `NoSchedule` taint, the way a customer would set Node Pool `nodeTaints` |
| Node Pools | `compute.coreweave.com/node-pool` label | Nodes are grouped into an Atlas H100 pool and a shared A100 pool |
| XID handling | XID 48 → immediate reboot; 63 / 160 → pending reboot; 79 → immediate triage and replacement; 13 / 31 usually the application | XID drills are judged against that table: first confirm what automation already did, then escalate with node, PCI address, timestamped XID lines and events |
| GPU stack | CoreWeave runs the NVIDIA GPU Operator (`cw-nvidia-gpu-operator`); customers must not install their own; driver version chosen per Node Pool | Device-plugin incidents are treated as platform-side, with the customer-pinned-driver exception |
| Ticket intake | Every ticket: org, cluster, region/zone, namespace, exact error, when it started, what changed, priority Low / Medium / High / Urgent | Lab tickets now open with org ID, cluster, region/zone, namespace and a CoreWeave-style priority |
| Responsibility split | "What CoreWeave manages" by layer | Every scenario's debrief states who owns the fix: customer, platform, or shared |

## What is deliberately different

- **One shared cluster, three tenants.** On CKS each customer gets their own cluster; the lab
  packs three customers into namespaces so one laptop can host tenant-isolation drills.
- **No node conditions from CoreWeave's controller.** KWOK rewrites node conditions on every
  heartbeat, so custom conditions such as `GPURowRemap` or `PendingPhaseState` can't persist.
  Labels, annotations and events carry the signal instead.
- **No lifecycle controller.** Nothing reboots or replaces a node by itself. Scenarios that
  depend on automation treat "automation didn't fire" as the case to escalate, which is one
  of the reasons CoreWeave's XID article gives for opening a ticket.
- **No `cwic`.** The lab uses plain `kubectl`; where CoreWeave documents a `cwic` command
  (manual cordon, reboot, verification), the debrief names it.
- **No InfiniBand, NVLink or real GPUs.** NCCL, SUNK/Slurm and fabric topics are covered in
  study notes and Linux drills, not in live incidents.

## How I'd talk about it

"I built a local lab that simulates a GPU cloud's support queue, then audited it against your
public docs so the node labels, cordon reasons, lifecycle events, XID handling and ticket fields
match what your support engineers actually see. Where the simulation can't match, I wrote down
why. The audit taught me as much as the drills did: for example, before touching a cordoned
node I now read its cordon reason first, because uncordoning a node your automation cordoned
just gets it cordoned again."
