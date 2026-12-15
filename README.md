# gpu-cloud-support-lab: Kubernetes support workshop

A short hands-on workshop for a new support engineer. Four exercises on one small cluster,
either on your own computer or in your own AWS account:
StatefulSet, DaemonSet, pod storage, and an OOMKilled ticket worked end to end with Linux
checks on the node. Plus two break-fix tickets to try without a walkthrough.

**Goal:** by the end you can explain how pods keep (or lose) data, what a node agent is,
and work a crashing-pod ticket from `kubectl get pods` down to the kernel's OOM log.

**Time:** about 45 minutes.

## Choose where to run it

| | Local (default) | AWS, your own account |
|---|---|---|
| Cluster | 1-node kind cluster `workshop` in Docker | 1-node EKS cluster `k8s-workshop` (t3.medium) |
| Cost | Free | About $0.15/hour (about $3.60/day) until you delete it |
| Setup time | About 1 minute | About 15 minutes |
| You need | Docker Desktop (about 2 GB free memory), [kind](https://kind.sigs.k8s.io/), `kubectl` | An AWS account, [AWS CLI v2](https://docs.aws.amazon.com/cli/latest/userguide/getting-started-install.html) signed in, [Terraform](https://developer.hashicorp.com/terraform/install) 1.9+, `kubectl` |
| Node shell | `docker exec` into the node container | `kubectl debug node/...` + `chroot /host` |
| Default StorageClass | `standard` (local-path) | `gp3` (EBS) |
| Start | `./workshop/start.sh local` | `workshop/aws/up.sh`, then `./workshop/start.sh aws` |
| Delete | `kind delete cluster --name workshop` | `workshop/aws/down.sh` |

The exercises, the YAML and the answers are the same on both. No Helm. The workshop cluster is
separate from any other cluster you have.

### AWS: create and delete

```bash
aws sts get-caller-identity     # confirm which account you're signed in to
workshop/aws/up.sh              # shows the account, region and cost, then asks you to type 'yes'
./workshop/start.sh aws         # the workshop
workshop/aws/down.sh            # delete everything when done; it then lists leftovers (should be none)
```

`up.sh` uses Terraform (`workshop/aws/main.tf`) to create a VPC with two public subnets (no NAT
gateway, no load balancer), an EKS cluster whose API only accepts your current IP, one worker node,
the EBS CSI driver, and a default `gp3` StorageClass. It uses `AWS_REGION` if set, otherwise
`us-east-1`. Terraform state stays in `workshop/aws/` and is not committed.

`down.sh` deletes the `workshop` namespace first, so Kubernetes deletes the EBS disks behind the
PVCs, then runs `terraform destroy`. **The cluster bills by the hour until you run it.**

If your IP changes (new Wi-Fi, VPN), kubectl can't reach the cluster. Run `up.sh` again: it
updates the allowed IP.

## Quick start: the guided launcher

```bash
./workshop/start.sh
```

### What it does when it starts

1. Asks where to run: locally (1) or on AWS (2). Skip the question with `./workshop/start.sh local` or `./workshop/start.sh aws`.
2. **Local:** checks that Docker, kind and kubectl are installed and Docker is running. Creates the
   `workshop` cluster if it doesn't exist (about a minute), or resumes it if it was paused. If other
   kind clusters are running, offers to pause them so they don't eat CPU. Nothing is deleted.
3. **AWS:** checks for the `k8s-workshop-aws` kubectl context. If it's missing, offers to run
   `workshop/aws/up.sh` (which shows the cost and asks first). Reminds you the cluster is billing.
4. Shows the menu.

### The menu

```
  a) Full workshop, exercises 1-4 in order
  1) StatefulSet: stable names and storage
  2) DaemonSet: node monitoring agent
  3) Pod storage: emptyDir vs PVC
  4) OOMKilled: troubleshooting runbook (memory, Linux on the node)
  5) Break-fix ticket: PVC stuck Pending        (storage, hints only)
  6) Break-fix ticket: Pod stuck Pending        (scheduling, hints only)
  p) Pause the cluster (local only; saves CPU, start.sh resumes it)
  r) Reset (delete the workshop namespace)
  d) Delete the workshop cluster (on AWS this stops the charges)
  q) Quit
```

| Option | What it does |
|---|---|
| `a` | Runs exercises 1 to 4 back to back, with a pause between each. About 15 minutes. |
| `1` to `4` | Runs one guided exercise. Pick these to practise one topic. |
| `5`, `6` | Breaks something and gives you a ticket. No walkthrough: you investigate in another terminal. |
| `p` | Local: stops the cluster's container. It uses no CPU while paused, and your work is kept. Not available on AWS: an EKS control plane bills while it exists. |
| `r` | Deletes everything the exercises created, but keeps the cluster. Use it to start fresh. |
| `d` | Deletes the whole workshop cluster. Your other clusters are not touched. On AWS it runs `workshop/aws/down.sh`. |
| `q` | Quits. The cluster keeps running until you pause or delete it. On AWS it reminds you it's still billing. |

### Keys inside a guided exercise

Each step prints a **Why** line and the exact command, then waits:

| Key | Does |
|---|---|
| `Enter` | Runs the command and shows a **Look at** line saying what to check in the output |
| `s` | Skips this step |
| `m` | Goes back to the menu |

### Keys inside a break-fix ticket

| Key | Does |
|---|---|
| `c` | Checks your fix. Says "Fixed" or "Not fixed yet" |
| `h` | Shows the next hint (three per ticket, each more specific) |
| `g` | Gives up and shows the answer |
| `m` | Back to the menu (the broken resources stay, so you can keep going) |

To investigate, open a second terminal and run `kubectl config use-context kind-workshop`
(or `k8s-workshop-aws` on AWS) first.

### Shortcuts

```bash
./workshop/start.sh local all    # exercises 1-4 locally, no menu
./workshop/start.sh aws 4        # one exercise or ticket (1 to 6) on AWS
```

### Keep your laptop cool

- Only run one kind cluster at a time. The launcher offers to pause others.
- When you're done, press `p` (pause) or `d` (delete), then quit Docker Desktop.
- If the `gpu-lab` drill cluster is running, pause it with
  `docker stop gpu-lab-control-plane gpu-lab-worker gpu-lab-worker2`
  and resume it later with `docker start gpu-lab-control-plane gpu-lab-worker gpu-lab-worker2`.
  On this Mac it no longer starts by itself with Docker. To make it auto-start again:
  `docker update --restart=on-failure:1 gpu-lab-control-plane gpu-lab-worker gpu-lab-worker2`.

Prefer to type everything yourself? The manual steps are below. Run them from the repo root.

## Setup (manual)

Local:

```bash
kind create cluster --config workshop/kind-workshop.yaml
kubectl config use-context kind-workshop
kubectl apply -f workshop/00-namespace.yaml
```

AWS: run `workshop/aws/up.sh` (it sets the context), then:

```bash
kubectl config use-context k8s-workshop-aws
kubectl apply -f workshop/00-namespace.yaml
```

**What you should see:** `kubectl get nodes` shows one `Ready` node: `workshop-control-plane`
locally, or `ip-10-77-...ec2.internal` on AWS.

The commands below use the local node name `workshop-control-plane` and `docker exec`. On AWS,
replace `docker exec workshop-control-plane <command>` with:

```bash
kubectl debug node/<node-name> -n workshop -it --profile=sysadmin --image=busybox:1.36 -- chroot /host <command>
```

This starts a pod on the node with the node's filesystem at `/host`. `chroot /host` runs the command
as if you'd logged in to the node. Delete the `node-debugger-...` pods afterwards
(`kubectl -n workshop get pods`). The launcher does this for you.

---

## Exercise 1: StatefulSet

A StatefulSet gives each pod a fixed name and its own disk. Databases and anything that needs
"I am replica 0" use it.

```bash
kubectl apply -f workshop/01-statefulset/statefulset.yaml
kubectl -n workshop rollout status statefulset/web
kubectl -n workshop get pods,pvc -l app=web
kubectl -n workshop exec web-0 -- cat /data/boot.log
kubectl -n workshop delete pod web-0
kubectl -n workshop wait --for=condition=Ready pod/web-0
kubectl -n workshop exec web-0 -- cat /data/boot.log
```

**What you should see:** pods `web-0` and `web-1`, PVCs `data-web-0` and `data-web-1` `Bound`.
After deleting `web-0`, it comes back with the same name and its log has two lines.

## Exercise 2: DaemonSet as a node monitoring agent

A DaemonSet runs one copy of a pod on every node. A GPU cloud runs several of these on every
node: GPU health checks, a DCGM metrics exporter, a log shipper, the device plugin. When a node
joins, it gets the agents automatically. `node-agent` is a tiny version: it reads the node's own
`/proc` (mounted read-only) and prints available memory and load every 15 seconds. It tolerates
every taint, so it also lands on tainted nodes like the control plane or GPU nodes.

```bash
kubectl apply -f workshop/02-daemonset/node-agent.yaml
kubectl -n workshop get daemonset node-agent
kubectl -n workshop get pods -l app=node-agent -o wide
kubectl -n workshop logs daemonset/node-agent --tail=3
```

**What you should see:** `DESIRED 1  READY 1` (one node, one agent), and lines like
`node=workshop-control-plane mem_available_mib=4070 load1=3.44`.

When supporting a customer, a DaemonSet with `READY` lower than `DESIRED` means some node is
missing its agent. `-o wide` shows which.

## Exercise 3: Pod storage, emptyDir vs PVC

Two pods do the same thing: append a timestamp to `/data/notes.txt` on start. One writes to an
`emptyDir`, the other to a PVC that uses the cluster's default StorageClass (`standard` on kind, `gp3` on AWS).

```bash
./workshop/03-pod-storage/demo.sh
```

The script creates both pods, shows the file, deletes both pods, recreates them, and shows
the file again.

**What you should see:** after the recreate, `writer-emptydir` has one line and `writer-pvc`
has two.

**Why:** an `emptyDir` is created when the pod is scheduled and deleted with the pod. It's
scratch space, fine for caches and temp files. A PVC is its own object with its own lifecycle:
the pod only borrows it. Delete the pod and the PVC, and the data on it, stays until someone
deletes the PVC. For model checkpoints or anything a customer can't lose, use a PVC.

## Exercise 4: OOMKilled ticket

**Ticket:** "Our inference pod keeps restarting. Nothing in our code changed."

### Setup: metrics-server (once per cluster)

`kubectl top` needs metrics-server. On kind it also needs `--kubelet-insecure-tls`, because
kind's kubelet certificate has no IP address in it. Use this flag on local labs only.

```bash
kubectl apply -f https://github.com/kubernetes-sigs/metrics-server/releases/latest/download/components.yaml
kubectl -n kube-system patch deployment metrics-server --type=json \
  -p='[{"op":"add","path":"/spec/template/spec/containers/0/args/-","value":"--kubelet-insecure-tls"}]'
kubectl -n kube-system rollout status deployment/metrics-server
```

Wait about 30 seconds, then `kubectl top node` should print numbers.

### Break it

```bash
kubectl apply -f workshop/04-oomkilled/memory-hog.yaml
```

The app loads 150 MiB. Its memory limit is 64Mi.

### Runbook (in this order)

| # | Command | My first check is X because Y |
|---|---|---|
| 1 | `kubectl -n workshop get pods` | My first check is `get pods` because it shows status and restart count for every pod at once. |
| 2 | `kubectl -n workshop describe pod <pod>` | Next is `describe` because `Last State` says why the container died and `Limits` shows its memory cap. |
| 3 | `kubectl -n workshop logs <pod> --previous` | Then the previous logs, because they show what the crashed run printed before it died. |
| 4 | `kubectl top pod -n workshop` and `kubectl top node` | Then `top`, because it shows real usage against the limit and whether the node itself is short. |
| 5 | `docker exec workshop-control-plane free -h` | On the node, `free -h` first, because `available` tells me if the whole node is low on memory. |
| 6 | `docker exec workshop-control-plane cat /proc/meminfo` | Then `/proc/meminfo`, because it has the exact counters `free` is built from. |
| 7 | `docker exec workshop-control-plane top -b -n 1 -o %MEM` | Then `top`, because it shows which processes hold the most memory right now. |
| 8 | `docker exec workshop-control-plane df -h` | Then `df -h`, because a full disk causes evictions and crashes that look similar. |
| 9 | `docker exec workshop-control-plane journalctl -u kubelet --no-pager` | Then the kubelet log, because it records every restart and back-off it applied. |
| 10 | `docker exec workshop-control-plane sh -c "dmesg \| grep -i oom"` | Last, `dmesg`, because the kernel's OOM killer logs which process it killed and which limit it hit. |

On kind the node is a Docker container, so `docker exec` replaces SSH. On AWS, use the
`kubectl debug node/... -- chroot /host` form from [Setup](#setup-manual).

**What you should see:**

- `get pods`: `STATUS` flips between `OOMKilled` and `CrashLoopBackOff`, `RESTARTS` climbing.
- `describe`: `Last State: Terminated, Reason: OOMKilled, Exit Code: 137`, `Limits: memory: 64Mi`.
- `logs --previous`: `loading model weights: allocating 150 MiB` and no `loaded` line.
  On this kind version it sometimes says `unable to retrieve container logs`: the kubelet has
  already removed that run. Plain `kubectl logs <pod>` then shows the latest crash.
- `top pod`: `memory-hog` is often missing, because it dies before metrics-server samples it.
  `top node`: the node is far from full.
- `free -h`: several GiB `available`.
- `journalctl -u kubelet`: `CrashLoopBackOff: back-off ... restarting failed container=app`.
- `dmesg`: `Memory cgroup out of memory: Killed process ... (python)`.

### Fix it

```bash
diff workshop/04-oomkilled/memory-hog.yaml workshop/04-oomkilled/memory-hog-fixed.yaml
kubectl apply -f workshop/04-oomkilled/memory-hog-fixed.yaml
kubectl -n workshop rollout status deployment/memory-hog
```

Wait a minute, then confirm:

```bash
kubectl -n workshop get pods -l app=memory-hog
kubectl -n workshop logs deploy/memory-hog
kubectl top pod -n workshop -l app=memory-hog
```

**What you should see:** `1/1 Running`, `RESTARTS 0`, the log ends with `loaded, serving`,
and `top` shows about 153Mi used against the new 256Mi limit.

---

## Break-fix tickets (no walkthrough)

Run them from the launcher (options 5 and 6) to get a ticket, progressive hints and a
"check my fix" button. Or apply them yourself:

```bash
kubectl apply -f workshop/05-break-fix/pvc-wrong-class.yaml   # "scratch-writer has been Pending for 10 minutes"
kubectl apply -f workshop/05-break-fix/pod-too-big.yaml       # "big-job never starts"
```

Answers are in the answer key at the bottom.

## What went wrong?

| Symptom | How to diagnose |
|---|---|
| **PVC stuck `Pending`** | `kubectl -n workshop describe pvc <name>`, read `Events`. `storageclass "X" not found` means a typo or missing class: compare with `kubectl get storageclass`. On kind, `WaitForFirstConsumer` means the PVC stays `Pending` until a pod uses it, which is normal. |
| **Pod `Pending`** | `kubectl -n workshop describe pod <name>`, read `Events` at the bottom. `Insufficient memory` or `cpu`: the requests don't fit; compare with `kubectl describe node` under `Allocated resources`. `unbound PersistentVolumeClaims`: go fix the PVC first. `untolerated taint`: the pod needs a toleration. |
| **`CrashLoopBackOff`** | The container starts and exits. `describe pod` for `Last State` and `Exit Code` (137 = killed, often OOM; 1 = app error), then `logs --previous` for the app's own error. |
| **metrics-server not ready** (`Metrics API not available`) | `kubectl -n kube-system logs deploy/metrics-server`. `x509: cannot validate certificate ... doesn't contain any IP SANs` means it needs `--kubelet-insecure-tls` on kind. Right after install, wait 30 to 60 seconds for the first scrape. |
| **`unable to retrieve container logs`** with `--previous` | The kubelet already cleaned up that run. Use `kubectl logs <pod>` without `--previous`, or check `dmesg` and `describe` for the exit reason. |

## Clean up

Local:

```bash
kubectl delete namespace workshop          # keep the cluster, remove the exercises
kind delete cluster --name workshop        # remove everything
docker stop workshop-control-plane         # or just pause it; docker start resumes
```

AWS (stops the charges):

```bash
workshop/aws/down.sh
```

## Loom walkthrough (3 minutes)

| Time | Show | Say |
|---|---|---|
| 0:00 to 0:20 | This README, the menu (`./workshop/start.sh`) | "A short workshop a support team can hand a new hire. One local cluster, guided steps." |
| 0:20 to 0:45 | Exercise 3 result: emptyDir 1 line, PVC 2 lines | "emptyDir dies with the pod, a PVC outlives it. This is why checkpoints go on a PVC." |
| 0:45 to 1:05 | `get daemonset node-agent`, `logs` | "One agent per node, the same pattern as GPU health and DCGM exporters." |
| 1:05 to 2:30 | Exercise 4, the runbook: `get pods`, `describe` (OOMKilled, 137), `top`, `free -h`, `dmesg` | Say each "my first check is X because Y" line. Stress: node has memory, so it's the container limit. |
| 2:30 to 2:50 | Apply the fix, `get pods` Running 0 restarts, `top` 153Mi of 256Mi | "Raise the limit to what the app actually uses, then confirm it stays up." |
| 2:50 to 3:00 | [LINUX.md](LINUX.md), menu options 5 and 6 | "Linux cheat sheet and break-fix tickets for practice." |

Run exercise 4 about two minutes before recording so the crash loop is already visible.

## Also in this repo

- **[LINUX.md](LINUX.md):** Linux troubleshooting cheat sheet, grouped by memory, disk, processes, logs, networking and permissions.
- **GPU incident simulator:** customer tickets on a 3-node kind cluster with simulated GPU nodes (KWOK).
  Start it with `scripts/local-up.sh`, then `./lab start` and `./lab next`. It's heavier than the workshop, so run one at a time.
- **[training/](training/):** study notes, playbooks and cheat sheets.
- **[docs/eks-original.md](docs/eks-original.md):** the lab's original AWS EKS setup, before it moved to kind.

GPUs in this repo are simulated. It's a personal training lab, not production experience.

---

## Answer key

**Exercise 1.** `web-0` keeps its name and is reattached to `data-web-0`, so its boot log
survives the delete. A Deployment's pods get random names and would share or lose the volume.

**Exercise 2.** `DESIRED` equals the number of schedulable nodes the DaemonSet's tolerations
allow. With one node it's 1. Add a node and a new agent pod appears on it.

**Exercise 3.** `writer-emptydir` shows only the new timestamp. `writer-pvc` shows both the
old and new timestamps, because the PVC kept the file while no pod was using it.

**Exercise 4.** The container needs about 150 MiB and is limited to 64Mi. The kernel's OOM
killer stops it with SIGKILL (exit code 137 = 128 + 9). `dmesg` says `Memory cgroup out of
memory`, so this is the container's limit, not the node running out. The node had several GiB
available. Fix: raise the limit above real usage (256Mi here) in the manifest and re-apply.
Then confirm `RESTARTS 0` and usage under the limit for a few minutes.

**Break-fix: PVC stuck Pending.** `scratch-pvc` asks for StorageClass `fast-ssd`, which
doesn't exist (`kubectl get storageclass` shows `standard` on kind, `gp3` on AWS). A PVC's
class can't be changed in place: delete the pod and the PVC, set `storageClassName` to the
default class (or remove the line), and re-apply.

**Break-fix: Pod Pending.** `big-job` requests 64Gi of memory, the node has far less (about 8Gi on kind, 4Gi on the AWS t3.medium), so the
scheduler reports `Insufficient memory`. Requests can't be changed on a running pod: delete
it, lower `requests.memory` (for example `64Mi`), and re-apply.
