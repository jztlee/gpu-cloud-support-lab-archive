# HPC / GPU primer for CoreWeave support

> These concepts can't be faithfully simulated in the lab. Learn them so you can **talk** about them accurately,
> and be honest that your hands-on GPU practice used simulated nodes.

## The GPU node stack (bottom → top)
| Layer | What it is | Who owns it on CKS |
|---|---|---|
| GPU hardware (H100/A100, NVLink, NVSwitch) | The chips; NVLink connects GPUs *inside* a node at very high bandwidth | CoreWeave |
| NIC / InfiniBand HCA, BlueField DPU | Node-to-node fabric; DPU handles isolation/offload | CoreWeave |
| Kernel driver + NVML | `nvidia.ko` plus the user-space library tools use to query GPUs | CoreWeave (customer may pin the version per node pool) |
| GPU Operator / device plugin | Installs and manages the stack; advertises `nvidia.com/gpu` to Kubernetes | CoreWeave-managed (**don't install your own on CKS**) |
| DCGM / dcgm-exporter | Health and telemetry; Grafana GPU metrics | CoreWeave |
| CUDA runtime in the container | Comes with the customer's image (e.g. PyTorch) | Customer |
| Training code, NCCL settings, checkpointing | The workload | Customer |

## Tools to name in an interview
- `nvidia-smi`: GPUs, memory, utilisation, processes, driver/CUDA version. `nvidia-smi -q` gives details (ECC, retired pages). `nvidia-smi topo -m` shows the NVLink/PCIe/NIC topology.
- `dcgmi diag -r 3`: active hardware diagnostics. `dcgmi health`: health watches. dcgm-exporter feeds Prometheus with metrics like `DCGM_FI_DEV_GPU_UTIL`, `DCGM_FI_DEV_FB_USED` and `DCGM_FI_DEV_XID_ERRORS`.
- `dmesg | grep -i xid` / `journalctl -k`: where XID errors appear on the node.
- InfiniBand: `ibstat` / `ibv_devinfo` (port state Active, rate), `ib_write_bw` (perftest bandwidth).
- **nccl-tests** (`all_reduce_perf`): the standard multi-GPU / multi-node bandwidth sanity check.

## XID errors you should recognise
| XID | Meaning | Usually |
|---|---|---|
| 13 | Graphics engine exception | Often application (bad kernel/memory access) |
| 31 | GPU memory page fault | Usually application bug |
| 43 | GPU stopped processing | Often app-triggered; recheck |
| 48 | Double-bit ECC error | **Hardware**: drain + RMA |
| 63 / 64 | ECC page retirement / row remapping event (and failure) | Hardware health; may need reset or replacement |
| 74 | NVLink error | Hardware/interconnect |
| 79 | GPU fallen off the bus | **Hardware**: drain node + escalate |
| 94 / 95 | Contained / uncontained ECC error | 95 = hardware, needs a reset |

**Support move:** XIDs that point at hardware (48, 74, 79, 95) mean you cordon/drain the node, escalate with the node name, GPU index, XID and timestamp, and tell the customer to resume from their checkpoint. XIDs that point at the application (13, 31) mean you share the evidence and help the customer debug their code or CUDA versions.

## Distributed training and NCCL
- Data-parallel training: every GPU computes gradients, then an **all-reduce** (via NCCL) averages them. Every step waits for the **slowest rank**, so one bad GPU or link slows the whole job (lab `gpu-xid`).
- Inside a node, NCCL uses NVLink/NVSwitch. Across nodes it uses **InfiniBand with RDMA** (GPUDirect RDMA: the NIC reads and writes GPU memory directly, bypassing the CPU).
- Common NCCL tickets and what to check:
  - **Timeouts / hangs**: a dead rank, a network partition, or a mismatched world size (`--nnodes`). Check every pod is Running, look for XIDs, look at NCCL logs.
  - **Very slow multi-node**: NCCL fell back to TCP sockets instead of IB. Set `NCCL_DEBUG=INFO` and look for `NET/IB` vs `NET/Socket`. Check `NCCL_IB_HCA` and `NCCL_SOCKET_IFNAME`, and that the pod requests the RDMA/IB resources.
  - **`unhandled system error`**: often IB port down or a misconfigured HCA. Run `ibstat` on the node, which is provider-side.
- **SHARP**: in-network reduction on IB switches (CoreWeave says it's not enabled by default).

## InfiniBand vs Ethernet / RoCE
InfiniBand is lossless, credit-based and RDMA-native, with very low latency. CoreWeave describes a non-blocking fat-tree. **RoCE** is RDMA over Converged Ethernet. CoreWeave exposes fabric topology as **node labels**, so jobs can be placed close together.

## Scheduling at scale: Kueue and SUNK
- **Kueue**: a Kubernetes-native job queue with quotas and ResourceFlavors (GPU types). CoreWeave offers it as a chart. Pending with no events may mean the job is waiting in Kueue: `kubectl get workloads`.
- **SUNK (Slurm on Kubernetes)**: CoreWeave's way to run **Slurm** (the classic HPC batch scheduler: `sbatch`, `squeue`, `sinfo`) on CKS. Research teams keep their familiar Slurm workflow, while nodes and pods are managed by Kubernetes. Support angle: a job stuck in the Slurm queue could be Slurm partitions/limits, or underlying Kubernetes node availability.

## GPU memory vs system memory
GPU memory (HBM, 80 GB on H100/A100 80GB) holds the model, activations and optimizer state. "CUDA out of memory" is an **application** error (reduce the batch size, use activation checkpointing). A container **OOMKilled** (exit 137) is **system RAM** hitting its cgroup limit. That's a different fix: raise the memory limit or reduce dataloader workers.

## Honest one-liner for the interview
> "I haven't operated InfiniBand or physical H100s. I've studied how NCCL uses IB/RDMA and practised the support workflow on simulated GPU nodes. For a slow multi-node job, the first thing I'd check is whether NCCL is actually on the IB transport."
