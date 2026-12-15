#!/usr/bin/env bash
# Kubernetes support workshop: guided and menu-driven.
# Runs locally on a single-node kind cluster (free), or on a 1-node EKS cluster in your own AWS account.
#   ./workshop/start.sh                 asks local or AWS, then opens the menu
#   ./workshop/start.sh local           local kind cluster
#   ./workshop/start.sh aws             EKS cluster made by workshop/aws/up.sh
#   ./workshop/start.sh local all       run exercises 1-4 in order
#   ./workshop/start.sh aws 4           jump to one exercise (1-6)
# Each step shows the command, says why you run it, and waits for Enter before running it.
set -uo pipefail
cd "$(dirname "$0")"

CLUSTER=workshop
NS=workshop
TARGET=
CTX=
NODE=
NX=   # how to run a command on the node: docker exec (local) or kubectl debug (AWS)
METRICS_URL=https://github.com/kubernetes-sigs/metrics-server/releases/latest/download/components.yaml

# Every kubectl call in this script goes to the workshop cluster, whatever your current context is.
kubectl() { command kubectl --context "$CTX" "$@"; }

if [ -t 1 ]; then B=$'\e[1m'; DIM=$'\e[2m'; CY=$'\e[36m'; GR=$'\e[32m'; YE=$'\e[33m'; RE=$'\e[31m'; N=$'\e[0m'
else B= DIM= CY= GR= YE= RE= N=; fi

title() { echo; echo "${B}== $* ==${N}"; }
say()   { echo "$*"; }
ok()    { echo "${GR}$*${N}"; }
warn()  { echo "${YE}$*${N}"; }
pause() { read -r -p "${DIM}Press Enter to continue${N} " _; }

# step "why you run it" "command" ["what to look at"]
# Enter runs the command, s skips it, m goes back to the menu.
step() {
  local why=$1 cmd=$2 look=${3:-}
  echo
  echo "${DIM}Why:${N} $why"
  echo "${CY}\$ $cmd${N}"
  local a; read -r -p "${DIM}[Enter] run  [s] skip  [m] menu${N} " a
  case $a in s|S) return 0 ;; m|M) return 1 ;; esac
  eval "$cmd"
  [ -n "$look" ] && echo "${YE}Look at:${N} $look"
  return 0
}

need() { command -v "$1" >/dev/null 2>&1 || { echo "${RE}Missing: $1.${N} $2"; exit 1; }; }

choose_target() {
  case ${1:-} in
    local|aws) TARGET=$1; return ;;
  esac
  title "Where do you want to run the workshop?"
  cat <<EOF
  1) Locally on this computer (kind in Docker; free)
  2) On AWS, in your own account (1-node EKS; about \$0.15/hour until you delete it)
EOF
  local c; read -r -p "Choose [1]: " c
  case $c in 2) TARGET=aws ;; *) TARGET=local ;; esac
}

preflight_aws() {
  CTX=k8s-workshop-aws
  need kubectl "Install kubectl: https://kubernetes.io/docs/tasks/tools/"
  need aws "Install the AWS CLI v2: https://docs.aws.amazon.com/cli/latest/userguide/getting-started-install.html"
  if ! command kubectl config get-contexts "$CTX" >/dev/null 2>&1; then
    warn "No AWS workshop cluster yet (no kubectl context '$CTX')."
    say "workshop/aws/up.sh creates one in your AWS account. It shows the cost and asks before creating anything."
    local a; read -r -p "Run it now? [y/N] " a
    case $a in y|Y) ./aws/up.sh || exit 1 ;; *) exit 0 ;; esac
  fi
  if ! kubectl get nodes >/dev/null 2>&1; then
    echo "${RE}Can't reach the AWS cluster.${N} Check that the AWS CLI is signed in (aws sts get-caller-identity)."
    echo "The API only accepts your IP from when you ran up.sh. If your IP changed, run workshop/aws/up.sh again to update it."
    exit 1
  fi
  NODE=$(kubectl get nodes -o jsonpath='{.items[0].metadata.name}')
  # kubectl debug starts a pod on the node with the host filesystem at /host; chroot runs the command as if on the node.
  NX="kubectl debug node/$NODE -n $NS -q --profile=sysadmin --image=busybox:1.36 -i -- chroot /host"
  kubectl apply -f 00-namespace.yaml >/dev/null
  warn "Reminder: the AWS cluster costs money until you delete it (menu option d, or workshop/aws/down.sh)."
}

preflight() {
  if [ "$TARGET" = aws ]; then preflight_aws; return; fi
  CTX=kind-$CLUSTER
  NODE=$CLUSTER-control-plane
  NX="docker exec $NODE"
  need docker "Install Docker Desktop and start it."
  need kind   "Install kind: https://kind.sigs.k8s.io/docs/user/quick-start/#installation"
  need kubectl "Install kubectl: https://kubernetes.io/docs/tasks/tools/"
  docker info >/dev/null 2>&1 || { echo "${RE}Docker is not running.${N} Start Docker Desktop, then run this again."; exit 1; }
  if ! kind get clusters 2>/dev/null | grep -qx "$CLUSTER"; then
    warn "The '$CLUSTER' cluster doesn't exist yet. Creating it takes about a minute."
    local a; read -r -p "Create it now? [Y/n] " a
    case $a in n|N) exit 0 ;; esac
    kind create cluster --config kind-workshop.yaml || exit 1
  elif [ "$(docker inspect -f '{{.State.Running}}' "$NODE" 2>/dev/null)" != true ]; then
    say "The '$CLUSTER' cluster is paused. Starting it..."
    docker start "$NODE" >/dev/null || exit 1
  fi
  # Other running kind clusters compete for CPU and memory. Offer to pause them.
  local others; others=$(docker ps --filter label=io.x-k8s.kind.cluster --format '{{.Names}}' | grep -v "^$CLUSTER-" || true)
  if [ -n "$others" ]; then
    warn "Other kind clusters are running and will slow this one down: $(echo $others)"
    local p; read -r -p "Pause them for now? Nothing is deleted; 'docker start <name>' resumes them. [Y/n] " p
    case $p in n|N) ;; *) docker stop $others >/dev/null && ok "Paused." ;; esac
  fi
  kubectl wait --for=condition=Ready node/"$NODE" --timeout=120s >/dev/null
  kubectl apply -f 00-namespace.yaml >/dev/null
}

# ---------- Exercise 1: StatefulSet ----------
ex1() {
  title "Exercise 1: StatefulSet (stable names, one disk per pod)"
  say "A StatefulSet gives each pod a fixed name (web-0, web-1) and its own PVC."
  say "Delete a pod and it comes back with the same name and the same disk."
  step "Create the headless Service and the StatefulSet." \
       "kubectl apply -f 01-statefulset/statefulset.yaml && kubectl -n $NS rollout status statefulset/web --timeout=180s" || return
  step "Each pod got its own PVC, named data-<pod>." \
       "kubectl -n $NS get pods,pvc -l app=web" \
       "pods web-0 and web-1 Running; PVCs data-web-0 and data-web-1 Bound" || return
  step "web-0 wrote one boot line to its disk." \
       "kubectl -n $NS exec web-0 -- cat /data/boot.log" || return
  step "Delete web-0 and wait for it to come back." \
       "kubectl -n $NS delete pod web-0 && kubectl -n $NS wait --for=condition=Ready pod/web-0 --timeout=120s" || return
  step "Same name, same disk: there are now two boot lines." \
       "kubectl -n $NS exec web-0 -- cat /data/boot.log" \
       "two lines, both 'started on web-0'" || return
  ok "Done: a StatefulSet pod keeps its name and its PVC across restarts."
}

# ---------- Exercise 2: DaemonSet ----------
ex2() {
  title "Exercise 2: DaemonSet as a node monitoring agent"
  say "A DaemonSet runs one copy of a pod on every node. GPU clouds use this for GPU health"
  say "checks, DCGM metrics exporters and log shippers. This one reads the node's /proc."
  step "Deploy the agent." \
       "kubectl apply -f 02-daemonset/node-agent.yaml && kubectl -n $NS rollout status daemonset/node-agent --timeout=120s" || return
  step "DESIRED should equal the number of nodes (1 here)." \
       "kubectl -n $NS get daemonset node-agent && kubectl -n $NS get pods -l app=node-agent -o wide" \
       "DESIRED 1, READY 1; the NODE column shows which node each agent watches" || return
  say "The agent prints one line every 15 seconds. Waiting 16 seconds for fresh lines..."
  sleep 16
  step "Read what the agent reports about its node." \
       "kubectl -n $NS logs daemonset/node-agent --tail=3" \
       "node=..., mem_available_mib, load1" || return
  ok "Done: one agent per node. Add a node and the DaemonSet adds an agent to it."
}

# ---------- Exercise 3: emptyDir vs PVC ----------
ex3() {
  title "Exercise 3: Pod storage, emptyDir vs PVC"
  say "emptyDir lives and dies with the pod. A PVC outlives it."
  step "Run the storage demo: write, delete both pods, recreate, compare." \
       "./03-pod-storage/demo.sh" \
       "writer-emptydir has 1 line, writer-pvc has 2" || return
  ok "Done: only the PVC pod kept its file."
}

# ---------- Exercise 4: OOMKilled ----------
ensure_metrics() {
  if kubectl top node >/dev/null 2>&1; then return 0; fi
  warn "metrics-server isn't working yet, so 'kubectl top' won't. Installing it into the cluster."
  step "Install metrics-server (from the official release)." \
       "kubectl apply -f $METRICS_URL" || return 1
  if [ "$TARGET" = local ]; then
    step "kind's kubelet certificate has no IP SAN, so metrics-server must skip TLS checks. Local labs only; EKS doesn't need this." \
         "kubectl -n kube-system patch deployment metrics-server --type=json -p='[{\"op\":\"add\",\"path\":\"/spec/template/spec/containers/0/args/-\",\"value\":\"--kubelet-insecure-tls\"}]'" || return 1
  fi
  kubectl -n kube-system rollout status deployment/metrics-server --timeout=180s
  say "Waiting for the first metrics (up to 90 seconds)..."
  for _ in $(seq 1 18); do kubectl top node >/dev/null 2>&1 && break; sleep 5; done
}

clean_debug_pods() {
  [ "$TARGET" = aws ] || return 0
  local pods; pods=$(kubectl -n $NS get pods -o name | grep node-debugger || true)
  [ -n "$pods" ] && kubectl -n $NS delete $pods --wait=false >/dev/null && say "(Removed the kubectl debug pods.)"
  return 0
}

ex4() {
  title "Exercise 4: OOMKilled troubleshooting"
  say "A customer says: 'my inference pod keeps restarting'. The deployment has a 64Mi"
  say "memory limit, but the app loads 150 MiB. Work it like a ticket."
  ensure_metrics || return
  kubectl apply -f 04-oomkilled/memory-hog.yaml >/dev/null
  say "Deployed memory-hog. Waiting 40 seconds so it can crash a few times..."
  sleep 40
  POD=$(kubectl -n $NS get pod -l app=memory-hog -o jsonpath='{.items[0].metadata.name}')

  step "My first check is kubectl get pods because it shows status and restart count for every pod at once." \
       "kubectl -n $NS get pods -l app=memory-hog" \
       "STATUS flips between OOMKilled and CrashLoopBackOff; RESTARTS keeps climbing" || return
  step "Next is describe because Last State tells me why the container died." \
       "kubectl -n $NS describe pod $POD | sed -n '/State:/,/Ready:/p;/Limits:/,/Requests:/p'" \
       "Reason: OOMKilled, Exit Code: 137 (128 + signal 9, SIGKILL), Limits memory: 64Mi" || return
  step "Then logs --previous because it shows what the crashed run printed before it died." \
       "kubectl -n $NS logs $POD --previous || kubectl -n $NS logs $POD" \
       "'allocating 150 MiB' and no 'loaded' line: it died while loading. If --previous says 'unable to retrieve', the kubelet already removed that run; plain logs shows the latest crash" || return
  step "Then kubectl top because it shows real usage against the limit." \
       "kubectl top pod -n $NS; kubectl top node" \
       "memory-hog is often missing: it dies before metrics-server can sample it. The node has plenty of free memory, so this is the pod's limit, not the node" || return

  say ""
  if [ "$TARGET" = local ]; then
    say "Now the node. On kind the node is a Docker container, so we use docker exec."
    say "On a real cluster this is SSH, SSM, or a node debug pod."
  else
    say "Now the node ($NODE). We use kubectl debug: it starts a pod on the node with the"
    say "node's filesystem at /host, and chroot runs each command as if we were on the node."
  fi
  step "free -h because it shows the node's total, used and available memory." \
       "$NX free -h" \
       "'available' is the number that matters; plenty left means node memory pressure is not the cause" || return
  step "/proc/meminfo because it has the raw numbers free is built from." \
       "$NX grep -E 'MemTotal|MemAvailable|Committed_AS' /proc/meminfo" || return
  step "top because it shows which processes hold the most memory right now." \
       "$NX top -b -n 1 -o %MEM | head -12" || return
  step "df -h because a full disk causes evictions and crashes that look similar." \
       "$NX df -h / /var" \
       "Use% well under 85%" || return
  step "journalctl -u kubelet because the kubelet logs every restart and back-off it applies." \
       "$NX sh -c \"journalctl -u kubelet --no-pager --since '-10min' | grep memory-hog | tail -3\"" \
       "'CrashLoopBackOff: back-off ... restarting failed container'" || return
  step "dmesg because the kernel's OOM killer writes the process it killed and the cgroup limit it hit." \
       "$NX sh -c \"dmesg | grep -i 'killed process' | tail -3\"" \
       "'Memory cgroup out of memory: Killed process ... (python)'. 'Memory cgroup' means a container limit, not the whole node" || return
  clean_debug_pods

  say ""
  say "Root cause: the container needs ~150 MiB and is limited to 64Mi. Fix: raise the limit."
  step "Apply the fixed manifest (limit 256Mi)." \
       "diff 04-oomkilled/memory-hog.yaml 04-oomkilled/memory-hog-fixed.yaml; kubectl apply -f 04-oomkilled/memory-hog-fixed.yaml && kubectl -n $NS rollout status deployment/memory-hog --timeout=120s" || return
  say "Waiting 60 seconds to confirm it stays up..."
  sleep 60
  step "Confirm it's stable: Running, 0 restarts, and memory under the new limit." \
       "kubectl -n $NS get pods -l app=memory-hog; kubectl -n $NS logs deploy/memory-hog; kubectl top pod -n $NS -l app=memory-hog" \
       "1/1 Running, RESTARTS 0, 'loaded, serving', about 153Mi used of 256Mi" || return
  ok "Done: OOMKilled found, explained and fixed."
}

# ---------- Break-fix tickets (no walkthrough) ----------
# breakfix "title" "ticket text" file check-command hint1 hint2 hint3
breakfix() {
  local name=$1 ticket=$2 file=$3 check=$4; shift 4
  title "Break-fix: $name"
  kubectl apply -f "$file" >/dev/null
  say "${B}Ticket:${N} $ticket"
  say "Investigate in another terminal with: kubectl config use-context $CTX"
  say "(Manifest: workshop/$file. Fix it and re-apply, or fix it live.)"
  local i=0 a
  while true; do
    echo
    read -r -p "${DIM}[c] check my fix  [h] hint  [g] give up (show answer)  [m] menu${N} " a
    case $a in
      c|C) if eval "$check" >/dev/null 2>&1; then ok "Fixed. Nice work."; return; else warn "Not fixed yet."; fi ;;
      h|H) if [ $i -lt $(($# - 1)) ]; then i=$((i+1)); eval "echo \"Hint $i: \${$i}\""; else say "No more hints. Try [g]."; fi ;;
      g|G) eval "echo \"Answer: \${$#}\""; return ;;
      m|M) return ;;
    esac
  done
}

ex5() {
  breakfix "PVC stuck Pending" \
    "Our scratch-writer pod in namespace workshop has been Pending for 10 minutes." \
    05-break-fix/pvc-wrong-class.yaml \
    "kubectl -n $NS wait --for=condition=Ready pod/scratch-writer --timeout=5s" \
    "Start with: kubectl -n $NS get pods,pvc" \
    "The pod waits on its PVC. Run: kubectl -n $NS describe pvc scratch-pvc and read Events." \
    "Compare the PVC's StorageClass with: kubectl get storageclass" \
    "The PVC asks for StorageClass 'fast-ssd', which doesn't exist. storageClassName can't be changed on an existing PVC: delete the pod and PVC, set storageClassName to the default class (standard on kind, gp3 on AWS) or remove the line, re-apply."
}

ex6() {
  breakfix "Pod Pending" \
    "Our big-job pod in namespace workshop never starts." \
    05-break-fix/pod-too-big.yaml \
    "kubectl -n $NS wait --for=condition=Ready pod/big-job --timeout=5s" \
    "Start with: kubectl -n $NS describe pod big-job and read Events at the bottom." \
    "FailedScheduling says why no node fits. Compare with: kubectl describe node | grep -A 8 'Allocated resources'" \
    "Look at the pod's resources.requests.memory against the node's allocatable memory." \
    "It requests 64Gi and the node has far less (about 8Gi on kind, 4Gi on an AWS t3.medium). Requests can't change on a running pod: delete it, lower requests.memory (e.g. 64Mi), re-apply."
}

reset_ns() {
  title "Reset"
  step "Delete everything the workshop created (the cluster stays)." \
       "kubectl delete namespace $NS --wait=true; kubectl apply -f 00-namespace.yaml" || return
}

pause_cluster() {
  if [ "$TARGET" = aws ]; then
    warn "An EKS cluster can't be paused for free: the control plane bills while it exists. Use d to delete it."
    return
  fi
  title "Pause the workshop cluster"
  say "Stops the cluster's container so it uses no CPU. Your work is kept."
  say "Running ./workshop/start.sh again resumes it."
  step "Stop the node container." "docker stop $NODE" || return
  exit 0
}

delete_cluster() {
  if [ "$TARGET" = aws ]; then
    title "Delete the AWS workshop cluster"
    step "Deletes the workshop namespace (and its EBS disks), then everything up.sh created, then checks for leftovers." \
         "./aws/down.sh" || return
    exit 0
  fi
  title "Delete the workshop cluster"
  step "Removes the whole '$CLUSTER' kind cluster. Your other clusters are not touched." \
       "kind delete cluster --name $CLUSTER" || return
  exit 0
}

run_all() { ex1 && pause && ex2 && pause && ex3 && pause && ex4; }

menu() {
  while true; do
    title "Kubernetes support workshop ($([ "$TARGET" = aws ] && echo "AWS: $NODE" || echo "local kind cluster: $CLUSTER"))"
    cat <<EOF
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
EOF
    local c; read -r -p "Choose: " c
    case $c in
      a|A) run_all ;; 1) ex1 ;; 2) ex2 ;; 3) ex3 ;; 4) ex4 ;; 5) ex5 ;; 6) ex6 ;;
      p|P) pause_cluster ;; r|R) reset_ns ;; d|D) delete_cluster ;;
      q|Q) [ "$TARGET" = aws ] && warn "The AWS cluster is still running and billing. Delete it with: workshop/aws/down.sh"; exit 0 ;;
      *) warn "Pick one of the letters or numbers above." ;;
    esac
  done
}

case ${1:-} in local|aws) choose_target "$1"; shift ;; *) choose_target ;; esac
preflight
case ${1:-} in
  all) run_all ;;
  [1-6]) "ex$1" ;;
  "") menu ;;
  *) echo "Usage: $0 [local|aws] [all|1-6]"; exit 1 ;;
esac
