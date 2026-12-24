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

OpenTofu also creates local state files, such as `terraform.tfstate` and `terraform.tfstate.backup`. They are intentionally excluded from version control. State can contain sensitive infrastructure data, so protect it and do not edit it manually.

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

When the practice environment is no longer needed, review the proposed destruction before removing its managed resources:

```powershell
tofu plan -destroy
tofu destroy
```
