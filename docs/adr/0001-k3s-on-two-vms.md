# 0001. k3s on two VMs

**Decision:** one k3s server (private subnet) and one agent (public subnet), created by Terraform and cloud-init.

**Alternatives:** AKS (easier, but managed and costs more); one VM (no node failure drill).

**Why:** the variant requires two nodes. The database sits on the node without a public IP; the agent is the only entry point.
**Cost:** one control plane and one database disk, so the server node is a single point of failure.
