# CartForge Cloud Infrastructure

Terraform code that builds the AWS network and Kubernetes cluster for **CartForge**, an online shop made of 24 services. One push to GitHub checks the code, scans it and builds everything on AWS.

**Built with:** Terraform · AWS EKS · GitHub Actions · Helm · Argo CD · SonarQube · tfsec

## Architecture

```
Traffic in:   Visitor -> Load balancer -> NGINX Ingress -> Shop services
Traffic out:  Worker nodes -> NAT gateway -> Internet gateway -> Internet
```

The network covers two Availability Zones in `eu-west-3` (Paris). The worker nodes are in private subnets, so nobody can connect to them directly from the internet.

## What it creates

| Resource | What it is for |
|---|---|
| VPC | A private network for the whole project |
| 2 public subnets | Hold the load balancer and the NAT gateway |
| 2 private subnets | Hold the worker nodes |
| Internet gateway | Connects the VPC to the internet |
| NAT gateway | Lets private nodes reach the internet, but not the reverse |
| EKS cluster | Runs Kubernetes, with the control plane managed by AWS |
| 3 worker nodes | EC2 Spot instances that run the services at a lower cost |
| NGINX Ingress | Sends each web address to the right service |
| cert-manager | Gets and renews free HTTPS certificates from Let's Encrypt |
| Argo CD | Deploys the shop from Git and keeps the cluster matching it |
| EBS and EFS storage | Keep data when a pod restarts |
| VPC flow logs | Record network traffic, with an alarm for many blocked connections |

## How the pipeline works

Every push to `main` runs these jobs in order:

1. **Init and validate:** checks the formatting and that the code is valid.
2. **tfsec:** scans the Terraform code for security problems.
3. **SonarQube:** scans the code for security and quality problems.
4. **Plan and apply:** shows what will change, then builds it on AWS.

Terraform records what it has built in a state file. The file is kept in an encrypted S3 bucket, with locking, so two runs cannot change it at the same time.

> **Note:** a push to `main` changes real AWS resources. Add `[skip ci]` to the commit message for documentation changes.

## Security

- **No saved AWS keys.** GitHub Actions uses OIDC to get temporary AWS credentials for each run.
- **Private worker nodes.** They have no public IP addresses.
- **HTTPS** on the public websites, with certificates that renew automatically.
- **Encrypted storage** for the Terraform state and the EFS file system.
- **SonarQube issues reduced from 4 to 0.** I turned off an unneeded access token and set resource limits on a test pod.

## My work on this project

This started as a training project. I rebuilt it in my own AWS account, and I:

- moved it to my own region, domain, state bucket and GitHub pipeline
- fixed the SonarQube findings
- added VPC flow logs with a CloudWatch alarm
- deployed the shop on it with Argo CD and completed a test order

## What I would improve

- Add a second NAT gateway, so losing one zone does not cut off the other.
- Allow only known IP addresses to reach the cluster's API.
- Make the pipeline stop when a security scan fails. Today it only reports the problem.

## Related repositories

- [cartforge-app](https://github.com/IfediliCloud2026/cartforge-app): the code for the 24 services and their image pipeline
- [cartforge-k8s-gitops](https://github.com/IfediliCloud2026/cartforge-k8s-gitops): the Kubernetes files that Argo CD deploys

The cluster runs only when I need it, to control cost.