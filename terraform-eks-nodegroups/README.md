# terraform-eks-nodegroups

Isolated Terraform module for the EKS T3 → T2 migration. The current remote
state manages two managed node groups, `aws_eks_node_group.t2_1a` and
`aws_eks_node_group.t2_1b`. This preparation proposes a third independent group,
`aws_eks_node_group.t2_1c`, in `us-east-1b`. The module only reads the cluster,
node role, and existing subnets through data sources. It does not manage the
cluster, network, role, T3, or Kubernetes workloads.

**Decision status:** ready only for review and versioning if the plan remains
`1 add, 0 change, 0 destroy`. An apply remains **NO-GO** until the operational
prerequisites in this document are closed and separate authorization is
obtained.

## Ownership

- Formal owner: **pending / TODO**.
- Before versioning or execution, record the team or person responsible for
  reviewing plans, operating the backend, coordinating activation, and rollback.
- Ownership is not attributed to the person who prepared these files.

## Backend and state

The `backend "s3"` block in `providers.tf` is the configuration source. It uses
a dedicated remote S3 backend, encrypted at rest, with S3 native locking through
`use_lockfile`; it does not use DynamoDB. The directory is already initialized
against that backend. Credentials must come from the standard AWS credential
chain (environment, profile, or role), never from versioned files or the backend
block.

Safe operation:

1. Confirm access to the correct account and region without printing credentials.
2. If the local cache must be rebuilt, run `terraform init
   -lockfile=readonly` without `-reconfigure`, `-migrate-state`, or backend
   changes. If Terraform proposes migration or reconfiguration, stop.
3. Keep encryption, bucket versioning, and locking enabled. Before an authorized
   apply, confirm that recovery through object versions is available for the
   state object. Do not copy raw state as a repository "backup".
4. Respect active locks. Do not routinely use `force-unlock`; first identify the
   operator and confirm that no live operation exists.
5. Never version local or remote state, local variables, or credentials.

## Prerequisites

- Terraform `>= 1.10, < 2.0` and the AWS provider pinned by
  `.terraform.lock.hcl`.
- Read access to AWS for the cluster, node groups, subnets, instances, and
  state; write permissions only during a separately authorized apply.
- The existing cluster and node groups must have no drift. T2-1a and T2-1b
  must remain on EKS 1.35 with the configured release, active and healthy.
- The subnet read by `data.aws_subnet.private_1b` must belong exactly to
  `us-east-1b`; no subnet ID is hardcoded in T2-1c.
- The regional CPU credit default for the T2 family must be `standard`, and the
  live T2 instances must remain on `standard`.
- Formal owner, isolation design review, M5 extension design/review, and
  separate apply authorization.

### CPU credits

An EKS managed node group without a launch template cannot declare
`credit_specification`. T2-1c inherits the regional default, which was
`standard` during the preparation read. Terraform **does not enforce it**. A
launch template is not added because it would create a second resource and
conflict with the node group's `disk_size`. If the default is no longer
`standard`, the apply is **NO-GO**. Verify the default immediately before apply
and verify `CpuCredits=standard` on the created instance.

## Proposed T2-1c

- Independent resource, without migrating T2-1a/T2-1b to `for_each`.
- One subnet obtained from the `us-east-1b` data source.
- `t2.medium`, `ON_DEMAND`, `AL2023_x86_64_STANDARD`.
- EKS 1.35 and the same release configured for the current T2 groups.
- Scaling `min/desired/max = 1/1/1`, 50 GiB root disk, and
  `max_unavailable = 1`. The resource without a launch template declares only
  the size; live T2 groups using the same pattern use `gp3`, which must also be
  confirmed on the T2-1c volume.
- Exact general-worker labels: `omegaup.com/pool=workers` and
  `role=workers`. It includes no `reserved=true`, canary label, or canary taint.
- Name and tags follow the existing T2 convention.

## Two-stage isolation and activation

The prepared flow creates T2-1c with the exact temporary taint
`omegaup.com/activation=pending:NoSchedule`. Before creating the node group, the
exact declarative toleration for `monitoring/node-exporter` must first be
versioned, reviewed, and deployed. After confirming the rollout, the seven
required Linux DaemonSets (`aws-node`, `ebs-csi-node`, `efs-csi-node`,
`eks-pod-identity-agent`, `kube-proxy`, `fluent-bit`, and `node-exporter`) can
occupy the isolated node while general workloads cannot. EKS-managed add-ons
may change their DaemonSets; repeat this check immediately before apply.

Prepared sequence:

1. Version, review, and deploy the `node-exporter` toleration first, then
   confirm a healthy rollout of all seven DaemonSets.
2. Separately version, review, and apply the tainted T2-1c Terraform creation.
   Validate that the node is `Ready`, healthy, in `us-east-1b`, has a 50 GiB
   `gp3` root volume, and uses `standard` CPU credits; only the DaemonSets
   should land there.
3. Separately deploy the M5 extension and validate the **3 T2 / 41** targets,
   along with N-1 capacity, pods, requests, memory, PVCs, and AZ distribution.
4. Preferably pre-place selected controllers while the node remains isolated,
   using explicit placement and tolerations in separate changes. The
   alternative requires approval: activate neutral capacity by removing the
   taint in a second Terraform change.
5. The final activation plan must show `0 add, 1 change, 0 destroy` and remove
   only the taint. Validate scheduling and health afterward; the later T3
   35-16 retirement is a separate operation.

Rollback by stage: revert the `node-exporter` manifest only if T2-1c does not
yet depend on it; if creation fails, keep the taint and prepare a separate,
authorized destroy; coordinate an M5 rollback if 3/41 is not achieved; remove
controller placement/tolerations if pre-placement fails; if activation fails,
restore the taint through a reviewed plan before removing capacity. Never use
`state rm`.

## Safe workflow

```bash
terraform fmt -check -recursive
terraform validate
terraform plan -input=false -lock=false -refresh=true -detailed-exitcode -no-color
```

Do not use `-out` for this review. Capture and review the plan privately. The
only acceptable result is exit code 2 and exactly:

- create: `aws_eks_node_group.t2_1c`;
- `1 add, 0 change, 0 destroy`;
- no action on T2-1a, T2-1b, providers, or the backend.

Any difference, material warning, or drift means stop. Do not use
`ignore_changes`, `refresh=false`, or lifecycle changes to hide it. An apply
requires plan review, operational preflight, and separate explicit
authorization. Never run apply from an unreviewed plan.

## Versioning and hygiene

The directory was excluded by a local rule in `.git/info/exclude`; that single
rule was removed for this preparation. Approved files are added explicitly, and
local artifacts remain protected by this `.gitignore`.

| Classification | Files |
|---|---|
| Must be versioned | `*.tf` sources, `README.md`, `.terraform.lock.hcl`, `.gitignore`, and sanitized examples such as `terraform.tfvars.example` if needed |
| Never version | `.terraform/`, `*.tfstate*`, `*.tfplan*`, crash logs, `terraform.tfvars`, `*.auto.tfvars`, overrides, and backend/credential files with local or sensitive values |

No variables example file is needed: the current configuration already
documents its inputs, and an example would add duplication.

## Local recovery

If the local directory is lost, rebuild it from the versioned source, restore
access through the standard AWS credential chain, initialize without migrating
the backend, and compare `terraform state pull`/`terraform plan` in memory. Do
not copy raw state into the repository or attempt to rebuild resources with
`state rm`, improvised imports, or manual state editing. If source and state do
not correspond, stop and review the versioning and remote history.

## Rollback

**Before productive placement:** keep the node isolated through the approved
mechanism. If health, disk, credits, or DaemonSets fail, do not activate it.
Removing the node group is allowed only through a separate Terraform change,
reviewed plan, and destroy authorization.

**After productive placement:** first move and verify workloads and PVCs,
restore N-1 capacity, and coordinate the rollback of M5 to its previous targets.
Then prepare a Terraform plan that destroys only T2-1c. Never use
`terraform state rm`; it would leave infrastructure orphaned.

## Dependencies and separate operations

- Ingress/ACME and DNS are independent of T2-1c. Do not combine them with this
  apply.
- Retirement of the T3 35-16 candidate occurs after validating T2-1c and N-1
  capacity. Do not combine creation and retirement in one operation.
- M5 is not modified by this module. Its 3T2/41 extension must have its own
  design, review, and deployment before activating the neutral node.
- Do not modify the cluster, workloads, monitors, or baselines as a side effect
  of this module.
