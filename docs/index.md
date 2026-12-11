# DevOps Bootcamp Final Project

Name: Dini (GitHub: muhddinii)
Bootcamp: Infratify DevOps Bootcamp 2026, cohort 2

Links:
- Web app: https://web.dini.asia
- Monitoring (Grafana): https://monitoring.dini.asia (the login is in my Infratify submission)
- Code: https://github.com/muhddinii/devops-bootcamp-project

## 1. What I built

For this project I built a small system on AWS in the Singapore region (ap-southeast-1). I used Terraform to create the servers and network, and Ansible to set up the software on them. I did not create anything by clicking in the AWS console.

There are three servers:

| Server | Private IP | Where | What it does |
|---|---|---|---|
| Web server | 10.0.0.5 (also has an Elastic IP) | public subnet | Runs my web app in a Docker container on port 80 |
| Ansible controller | 10.0.0.135 | private subnet | Runs the Ansible playbooks on the other two servers |
| Monitoring server | 10.0.0.136 | private subnet | Runs Prometheus, Grafana and the Cloudflare Tunnel |

How it works in short: when someone opens web.dini.asia, Cloudflare gives them https and sends the request to my web server. The monitoring server does not have any open port. It connects out to Cloudflare by itself, and that is how people reach Grafana.

## 2. Infrastructure (Terraform)

All the Terraform files are in the `terraform` folder. One `terraform apply` creates 27 resources.

State file: Terraform saves its state in an S3 bucket called `devops-bootcamp-terraform-dini`. I made this bucket first with the AWS CLI, because Terraform needs the bucket to exist before it can save state there. Versioning is turned on, and locking is on too.

![Terraform state file in S3](images/10-s3-state.png)

Network: I made a VPC called `devops-vpc` (10.0.0.0/24) with two subnets, one public (10.0.0.0/25) and one private (10.0.0.128/25). The public subnet goes to the internet through the internet gateway. The private subnet uses a NAT gateway, so the servers there can download things but nobody from the internet can reach them.

![VPC resource map](images/07-vpc.png)

Security groups:
- `devops-public-sg`: port 80 from anywhere, port 9100 only from the monitoring server, and SSH (22) only from inside the VPC.
- `devops-private-sg`: SSH (22) only from inside the VPC. Nothing else.

![Public security group rules](images/08-security-groups.png)

Servers: three t3.small servers with Ubuntu 24.04 and a 20 GB disk each. They all have an IAM role with SSM access, so I log in with Session Manager and not with SSH from the internet. The role can also read from ECR, so the web server can pull my image.

![The three EC2 instances](images/06-ec2.png)

## 3. Configuration (Ansible)

I run Ansible from the controller server. It connects to the other two servers over the private network. The playbooks are in the `ansible` folder:

- `docker.yaml`: installs Docker on the web server and the monitoring server.
- `monitoring.yaml`: installs node_exporter on the web server, and runs Prometheus and Grafana with Docker Compose on the monitoring server.
- `app.yaml`: sets up the login to ECR and runs my app container on the web server.
- `tunnel.yaml`: runs the Cloudflare Tunnel (cloudflared) on the monitoring server.

The app: it is a small 3D ship web page from the bootcamp (Vite and three.js). I changed it to show my name. My Dockerfile has two stages. The first stage builds the page with node. The second stage serves the files with nginx. I pushed the image to a private ECR repository called `devops-bootcamp/final-project-dini` with the tag v1. The web server pulls it using its IAM role, so there is no password to store.

![Image in ECR](images/09-ecr.png)

Idempotent: I ran every playbook a second time and nothing changed. The result is changed=0 and failed=0 for all four.

![Ansible results with changed=0](images/05-ansible-idempotent.png)

Secrets: the Grafana password and the Cloudflare tunnel token are not saved in the repository. I give them when I run the playbook, with `-e`.

## 4. Monitoring

- node_exporter runs on the web server. It shares CPU, memory and disk numbers on port 9100.
- Prometheus on the monitoring server reads these numbers from the web server every 15 seconds. It also monitors itself. Both targets show as up.
- Grafana shows the numbers. I set it up with files, so the Prometheus data source and the "Web Server" dashboard are there from the start, without clicking. The dashboard has three graphs: CPU, memory and disk.

![Grafana Web Server dashboard](images/02-grafana-dashboard.png)

## 5. Domain and secure access

Domain: web.dini.asia points to the Elastic IP of my web server. I made the DNS record in Cloudflare and turned the proxy on (orange cloud).

SSL: the Cloudflare SSL mode is Flexible. This means the visitor uses https to Cloudflare, and Cloudflare uses http to my server on port 80.

![SSL mode is Flexible](images/04-ssl-flexible.png)

![The web app on web.dini.asia](images/01-web-domain.png)

Cloudflare Tunnel: cloudflared runs in Docker on the monitoring server. It connects out to Cloudflare, and the address monitoring.dini.asia is sent through that connection to Grafana (localhost:3000). Because the connection goes out and not in, the monitoring server has no open inbound ports. It is also in the private subnet.

![Tunnel is healthy](images/03-tunnel-healthy.png)

## 6. How to build it again

1. Make the S3 bucket for the state file and the ECR repository.
2. Run `terraform init` and `terraform apply` in the `terraform` folder.
3. Open the controller with Session Manager, clone this repo and run `ansible-galaxy install -r requirements.yml`.
4. Build the app image and push it to ECR.
5. Run the playbooks in this order: docker, monitoring, app, tunnel.
6. In Cloudflare: add the DNS record for web, set SSL to Flexible, and add the tunnel route for monitoring.
7. When finished, run `terraform destroy` so AWS stops charging.

## 7. What I learned

- With Terraform I could delete and rebuild the whole system several times, and it came back the same each time.
- Private servers with SSM and a tunnel mean I did not have to open any risky ports.
- Ansible playbooks are safe to run again, because they only change what is different.
- Passwords and tokens should never go in the repository.
- The hardest parts for me were understanding how the VPC, routes and NAT fit together, and fixing DNS errors in WSL when Terraform failed in the middle of an apply.

I did not do the bonus CI/CD part. I built and pushed the image by hand.
