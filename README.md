# AWS VPC with OpenTofu

This directory contains an OpenTofu configuration for a practice AWS network in `ap-south-1`. It defines a VPC with public and private subnets, Internet and NAT gateways, route tables, a security group, and an EC2 instance.

## Project layout

```text
VPC/
├── README.md
├── .gitignore
├── terraform.tf          # AWS provider and region
├── variable.tf           # Input declarations
├── terraform.tfvars      # Local input values (ignored by Git)
├── data.tf               # Availability Zone and Ubuntu AMI lookups
├── local.tf              # Derived public/private subnet maps
├── main.tf               # AWS resources and connections
├── output.tf             # Resource IDs shown after apply
├── .terraform.lock.hcl   # Provider selections; keep in version control
└── .terraform/           # OpenTofu working directory; generated locally
```

State can contain sensitive infrastructure data, so protect it and do not edit it manually. Without a remote backend, OpenTofu stores state locally in files such as `terraform.tfstate` and `terraform.tfstate.backup`. With the S3 backend configured below, the active state is stored in S3; local state files may remain from before migration and should be kept secure until the migration is verified.

## Network design

- VPC CIDR: `10.7.0.0/16`
- Two public subnets: `10.7.2.0/24` and `10.7.3.0/24`
- Two private subnets: `10.7.1.0/24` and `10.7.4.0/24`
- The subnets use the first two available Availability Zones returned by AWS.
- Public subnet traffic has a default route through an Internet Gateway.
- Both private subnets route outbound traffic through one NAT Gateway in the first public subnet.
- An EC2 instance is placed in the first public subnet. The security group permits inbound TCP port 80 from any IPv4 address.
- The instance uses the latest matching Canonical Ubuntu 20.04 AMI and the `t3.small` instance type.

This is a learning setup, not a production-ready high-availability design. A single NAT Gateway serves both private subnets and can incur ongoing charges. The security group makes HTTP reachable at the network layer, but the configuration does not install or start a web server. Review the image lifecycle, access rules, availability, and costs before adapting this configuration for other uses.

## Configure inputs

`terraform.tfvars` provides values for the variables declared in `variable.tf`. The current practice values are:

```hcl
vpc_cidr_block             = "10.7.0.0/16"
public_subnet_cidr_blocks  = ["10.7.2.0/24", "10.7.3.0/24"]
private_subnet_cidr_blocks = ["10.7.1.0/24", "10.7.4.0/24"]
instance_type              = "t3.small"
```

The `.gitignore` excludes `*.tfvars` to help prevent local or sensitive values from being committed. Create or edit this file locally as needed. Do not put AWS credentials or secrets in it; configure AWS credentials using your local AWS credential chain or another approved secret-management method.

## S3 backend and state locking

The main VPC configuration's backend block in `terraform.tf` stores state in
the S3 bucket `devops-open-tofu-state`, under the key `terraform.tfstate` in
`ap-south-1`. The copy in `s3-remote-backend/` has its backend block in
`backend.tf`; OpenTofu loads it along with the other `.tf` files in that
configuration directory. Both enable `use_lockfile = true`, which uses an S3
lock file to prevent concurrent operations from changing the same state. A
DynamoDB table is not required for this setup. OpenTofu still supports DynamoDB
locking; it is not deprecated.

The backend-enabled VPC configuration is also available in
`AWS/VPC/s3-remote-backend/` under the workspace root. It manages the VPC
resources; it does not create or bootstrap the S3 bucket.

**State key warning:** this subdirectory and its parent configuration currently
use the same bucket and key. They therefore share one state file. Treat them as
alternative copies of the same configuration, and do not run them independently.
If the subdirectory is intended to manage separate resources, give it a unique
backend key (for example, `s3-remote-backend/terraform.tfstate`) before
initializing it.

The S3 backend does not create its bucket. Before initializing the backend:

- Create the bucket in `ap-south-1` and ensure its name is globally unique.
- Enable bucket versioning so a previous state can be recovered if needed.
- Configure AWS credentials and permissions to list the bucket and read, write,
  and delete the state and lock-file objects. Do not store credentials in the
  backend block.

To migrate the `s3-remote-backend` copy from local state to S3, first make a
secure backup of its local state. From the workspace root, run:

```powershell
Set-Location .\AWS\VPC\AWS\VPC\s3-remote-backend
tofu init -migrate-state
```

Only confirm the migration if the destination key is empty or contains exactly
the state being migrated. If OpenTofu reports an existing remote state, stop and
verify it rather than overwriting it. After migration, verify that `tofu plan`
sees the existing managed resources before relying on the remote state. Keep
the backup secure; state files can contain sensitive values.

## Requirements

- OpenTofu installed and available as `tofu`.
- AWS credentials configured locally, with permissions to manage the resources in this configuration.
- AWS account access to the `ap-south-1` region.

## Initialize, review, and apply

From the workspace root, enter this directory in PowerShell and run:

```powershell
Set-Location .\AWS\VPC
tofu init
tofu fmt -check
tofu validate
tofu plan
```

Review the plan before applying it. If the proposed changes are expected, apply them and inspect the outputs:

```powershell
tofu apply
tofu output
```

The outputs are the VPC ID, security group ID, and web instance ID. Creating resources such as EC2 instances and NAT Gateways can incur AWS charges.

## Change the instance type or name without replacing the instance

The EC2 resource in `main.tf` currently has the OpenTofu address
`aws_instance.web`. If you want to rename that resource address, for example to
`aws_instance.web_server`, add a `moved` block and update the resource label:

```hcl
moved {
  from = aws_instance.web
  to   = aws_instance.web_server
}

resource "aws_instance" "web_server" {
  ami                    = data.aws_ami.ubuntu.id
  instance_type          = "t3.medium"
  subnet_id              = aws_subnet.public["az1"].id
  vpc_security_group_ids = [aws_security_group.web_sg.id]

  tags = {
    Name = "DevOps_Web_Server"
  }
}
```

Keep the instance's other settings the same as your existing configuration. The
`moved` block tells OpenTofu that `aws_instance.web_server` is the same managed
instance previously tracked as `aws_instance.web`; it does not itself change
the AWS instance or prevent replacement caused by other configuration changes.
The example also changes the EC2 instance type and its `Name` tag. Those changes
are separate from the address rename: changing the tag is normally in-place,
and changing the instance type can require stopping and starting the instance,
but should not require replacing it for this EBS-backed instance.

Run `tofu plan` and confirm it reports the address move and does not propose
destroying and recreating the instance before applying:

```powershell
tofu plan
tofu apply
```

Keep the `moved` block in the configuration so existing users' state can be
migrated when they adopt the renamed resource.

When the practice environment is no longer needed, review the proposed destruction before removing its managed resources:

```powershell
tofu plan -destroy
tofu destroy
```
