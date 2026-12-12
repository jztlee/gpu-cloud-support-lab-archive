# Mock interview: CoreWeave TSE III (45 min)

How it runs: tell Claude **"start mock interview"**. Claude asks **one question at a time**, waits for your spoken-style answer, and scores it 1–5 on **accuracy, structure, customer focus and seniority**. You get a better answer before the next question.

## Round 1: Kubernetes and GPU scheduling (10 min)
1. A customer's 8-GPU training pod has been Pending for an hour, and they say capacity is free. Walk me through it.
2. Pods keep restarting but the logs look fine. What are the possible causes, and how do you tell them apart?
3. When would you cordon versus drain a GPU node? When do you uncordon it?

## Round 2: Linux and networking (10 min)
4. A node is NotReady. You have SSH/SSM access. What do you run, in order?
5. One in three API requests fails. How do you find out why?
6. Explain what happens on the network when a pod resolves and calls a Service name.
7. "Our training is 3× slower across nodes than on one node." Where do you look? (HPC)

## Round 3: Storage and observability (7 min)
8. A PVC has been Pending for 10 minutes. What do you check?
9. Grafana shows zero traffic, but the customer says they're serving normally. Which one do you trust, and why?

## Round 4: Level III / CX (12 min)
10. **Escalation:** you see an XID 79 on a customer's node at 3 AM during your shift. Walk me through the next 30 minutes, including who you contact and what you tell the customer.
11. **Customer comms:** explain the CoreDNS outage (lab `coredns-outage`) as a status-page update for non-technical stakeholders. Do it in 4 sentences.
12. **Ticket QA:** a teammate closed a ticket with "restarted the pod, fixed." What feedback do you give them?
13. **Mentoring:** a new hire keeps escalating customer-config issues as platform bugs. How do you coach them?
14. **Prioritisation:** you have two P1s, from two customers, at the same time. What do you do?

## Round 4b: CoreWeave depth (8 min)
14a. A node has been cordoned with `cordonReason=NLCCPendingExitProduction` for two days and never reboots. Why, and what do you tell the customer? *(The crash-looping, non-interruptible pod trap.)*
14b. A SUNK user says their job has been PENDING for an hour. `sinfo -R` shows `NHC: check_file_test: -e /dev/infiniband returned 1`. What does that mean, and whose problem is it?
14c. A job keeps dying with exit 139, always on GPU 3 of the same node. What do you conclude?
14d. A customer's multi-node NCCL job throws "NCCL error 6" on 64 ranks. Where do you start?

## Round 4c: Practical (5 min, maybe on a shared screen)
14e. "Here's a REST API that lists machines as JSON. Mark every unhealthy one offline." Talk through `curl ... | jq` and a loop. (Practice it: `./lab linux start fleet-api`.)
14f. "Design a safe way to reboot 200 GPU nodes." Cover batches, drain first, max unavailable, health check between batches, stop on failures, respect running jobs (interruptible labels / PDBs), and comms.
14g. "Explain these two commands": `ps aux --sort=-%mem | head` and `find /var/log -size +100M -mtime -1`.

## Round 5: Behavioural (6 min)
15. Tell me about a time you resolved a high-pressure incident. (Use STAR: the Velera onboarding automation or an IAM incident.)
16. Why CoreWeave, and why move from IAM into GPU cloud support?
17. Tell me about something you built to learn. (This lab: be honest that the GPUs were simulated.)
18. What's the worst production mistake you've made, and what did you change afterwards?
19. Who are CoreWeave's competitors? (Hyperscalers AWS/Azure/GCP/Oracle; GPU clouds such as Lambda, Crusoe, Nebius, Together AI.) What makes CoreWeave different? (Bare-metal Kubernetes for AI, InfiniBand fabric, managed node lifecycle/Mission Control, SUNK.)
20. Multiprocessing vs multithreading? (concepts-qa Q24)

## Ticket practice from CoreWeave's own support articles
Read each article's *symptom* only, close it, and answer as if it were a ticket. Then compare with the article.
- [Why is my pod stuck in Pending](https://docs.coreweave.com/support/cks/articles/why-is-my-pod-stuck-in-pending)
- [What do GPU XID error codes mean](https://docs.coreweave.com/support/cks/articles/what-do-gpu-xid-error-codes-mean)
- [Why is my multi-node NCCL training slow](https://docs.coreweave.com/support/platform/articles/why-is-my-multi-node-nccl-training-slow.md)
- [What do NCCL errors mean](https://docs.coreweave.com/support/sunk/articles/what-do-nccl-errors-mean)
- [Why is my SUNK node drained or cordoned](https://docs.coreweave.com/support/sunk/articles/why-is-my-node-drained-or-cordoned)
- [What do training job exit codes mean](https://docs.coreweave.com/support/sunk/articles/what-do-training-job-exit-codes-mean)

## Scoring rubric (per answer, 1–5)
- **Accuracy:** technically correct, no hand-waving.
- **Structure:** scope, then evidence, then hypothesis, then fix, then verify, then prevent.
- **Customer focus:** impact, communication, expectations.
- **Seniority:** knows when to escalate, thinks about risk, mentions documentation and prevention.
