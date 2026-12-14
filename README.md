# Gatus on Azure Container Apps

I containerised Gatus (a health monitoring dashboard) and deployed it on Azure Container Apps, with the infrastructure built in Terraform and shipped through GitHub Actions.

> This is the Azure version of my earlier AWS project, [gatus-ecs](https://github.com/Haashim1/gatus-ecs). I built it on AWS ECS Fargate first, then migrated the same app to Azure to learn the equivalent services. The app, the Dockerfile approach and the pipeline design carry over. The platform underneath is what changed.

## Project overview

Gatus checks websites and services on a schedule and shows whether they're up. I configured it to check AWS, Terraform, Google, Docker and itself.

It runs on a custom domain behind Azure Front Door with HTTPS. The domain is still registered with AWS Route 53 from the earlier project, so Route 53 hands one subdomain over to an Azure DNS zone, and from there Azure DNS answers for the app.

Front Door is the public entry point. It redirects HTTP to HTTPS, serves a free managed certificate and forwards requests to the app. The app runs as an Azure Container App with one small replica, and pulls its image from Azure Container Registry using a managed identity, so there are no registry passwords.

I built the infrastructure in Terraform from the start, with no console ClickOps this time because I'd already done that on AWS. Four GitHub Actions pipelines build, check, deploy and destroy it, logging into Azure with OIDC, so no Azure secrets are stored anywhere.

> I destroy the stack when I'm not using it to avoid paying for Front Door, so the live site is usually down. The screenshots below were taken while it was running.

## App demo

![Demo](docs/images/demo.gif)

![Live dashboard](docs/images/01-live-site.png)
![HTTPS padlock](docs/images/02-https-secure.png)

## Architecture

![Architecture](docs/images/Azure_Architecture_Diagram.png)

1. A visitor looks up the app's name. The parent domain is registered in AWS Route 53, which holds an NS record that delegates a subdomain to Azure.
2. The **Azure DNS zone** for that subdomain answers, with a CNAME pointing at **Azure Front Door**.
3. Front Door terminates HTTPS with its managed certificate and forwards to the **Container App** on port 8080, over HTTPS.
4. The app pulls its image from **Azure Container Registry** and writes logs to **Log Analytics**.

The diagram shows Azure DNS on its own to keep the picture clean. In reality the parent domain stays on Route 53 and only the subdomain lives in Azure.

### What changed from AWS

| | AWS (gatus-ecs) | Azure (this repo) |
|---|---|---|
| Containers | ECS Fargate | Azure Container Apps |
| Registry | ECR | Azure Container Registry |
| Entry point and TLS | ALB and ACM | Front Door and managed certificate |
| DNS | Route 53 | Route 53 for the parent domain, delegating a subdomain to Azure DNS |
| Logs | CloudWatch | Log Analytics |
| CI/CD login | IAM roles with GitHub OIDC | Managed identities with federated credentials |
| Terraform state | S3 | Azure Blob Storage |

## Project structure

```
azure-gatus/
├── .github/workflows/
│   ├── docker.yml
│   ├── terraform-plan.yml
│   ├── deploy.yml
│   └── destroy.yml
├── app/
│   └── config.yaml
├── infra/
│   ├── bootstrap/
│   ├── modules/
│   │   ├── container-app/
│   │   ├── front-door/
│   │   └── dns/
│   ├── main.tf
│   ├── backend.tf
│   └── *.tf
├── docs/
├── Dockerfile
├── .dockerignore
└── .gitignore
```

## Local setup

**Prerequisites:**
- Go
- Docker
- Azure CLI
- Terraform
- Git

### Run with Go

From the `app/` folder:

```bash
cd app
GATUS_CONFIG_PATH=config.yaml go run .
```

Then, in another terminal:

```bash
curl http://localhost:8080/health
# {"status":"ok"}
```

The dashboard is at http://localhost:8080.

### Run with Docker

From the repo root:

```bash
docker build -t gatus .
docker run -p 8080:8080 gatus
```

Then check it's healthy:

```bash
curl http://localhost:8080/health
# {"status":"ok"}
```

A plain `docker build` makes an image for your own machine, which is fine for testing. The pipeline builds for `linux/amd64`, which is what Container Apps runs. To build the same thing locally, add `--platform linux/amd64`.

### Dockerfile choices

- **Multi-stage build:** Go compiles in the first stage, and only the binary goes into the final image. That keeps it small (see [Image size](#image-size)), so it pushes and pulls faster and has less in it to attack.
- **Distroless:** there's no shell or package manager, just the app. Trivy scans every build, and the pipeline fails on any fixable critical vulnerability.
- **Non-root:** the final image uses the `nonroot` tag and an explicit `USER nonroot:nonroot`, which limits the damage if something goes wrong.
- **`CGO_ENABLED=0`:** the binary is self-contained, which distroless needs.
- **amd64:** Container Apps runs amd64 images, but my Mac is ARM. The Dockerfile cross-compiles with Go (using `--platform=$BUILDPLATFORM` and `TARGETARCH`) instead of emulating, so the build stays fast on both.

### Image size

I measured this on the ECS version of the project. A single-stage build came to **2.41 GB** (528 MB compressed), and the multi-stage distroless build came to **79.3 MB** (25.2 MB compressed), about **97% smaller**. The Azure image uses the same approach, built for amd64 instead of ARM64. The full comparison is in the [gatus-ecs README](https://github.com/Haashim1/gatus-ecs#image-size).

## Infrastructure (Terraform)

I split the Terraform into two parts.

I run **`infra/bootstrap/`** once from my laptop. It creates the two resource groups, the storage account for Terraform state, the container registry, the Azure DNS zone and the three managed identities GitHub and the app use. The pipelines need these before they can do anything, so they live outside the main stack and don't get deleted when I tear it down.

**`infra/`** is the main stack, which the pipelines build and destroy. It lives in the `rg-gatus-dev` resource group, which bootstrap creates, so destroying the stack empties the group without deleting it.

### Modules

Each part of the main stack has its own module:

- **`container-app`:** the Log Analytics workspace, the Container Apps environment and the app itself (one replica, 0.25 vCPU and 0.5 GiB, with liveness and readiness probes on `/health`)
- **`front-door`:** the profile, endpoint and origin, a health probe on `/health`, the custom domain with its managed certificate, and the route that redirects HTTP to HTTPS
- **`dns`:** the CNAME record pointing at Front Door, and the validation TXT record that proves I own the name so Azure can issue the certificate

### State and locking

Terraform state is stored remotely in Azure Blob Storage, so the pipelines and my laptop all share the same state:

```hcl
terraform {
  backend "azurerm" {
    resource_group_name  = "rg-gatus-shared"
    storage_account_name = "stgatustfhaashim"
    container_name       = "tfstate"
    key                  = "gatus.terraform.tfstate"
    use_azuread_auth     = true
  }
}
```

The azurerm backend uses Azure Blob Storage's built-in locking while a run is happening, so nothing else can change the state at the same time. I didn't need a separate lock table. The pipelines pass `-lock-timeout=5m`, so a run waits its turn instead of failing.

`use_azuread_auth = true` means access goes through Entra ID, so there are no storage account keys to manage. The pipeline identity only has the Storage Blob Data Contributor role on that one account.

The storage account has versioning on, a private container, no public blob access and TLS 1.2 as the minimum, and `prevent_destroy` is set so it can't be deleted by mistake.

### Running it

**One-off bootstrap, from my laptop:**

```bash
cd infra/bootstrap
terraform init && terraform apply
```

**Delegate the subdomain.** The apply outputs four Azure name servers. In Route 53, add an NS record for the subdomain with those four values. Until that exists, the Azure DNS zone isn't reachable from the internet.

**Set the GitHub repository variables** (these are IDs, not secrets): `AZURE_TENANT_ID`, `AZURE_SUBSCRIPTION_ID`, `AZURE_PUSH_CLIENT_ID`, `AZURE_TF_CLIENT_ID` and `ACR_NAME`. The bootstrap outputs give the values.

**Deploy:** run the **Docker Build and Push** workflow. When it succeeds, **Deploy** starts on its own. A from-scratch deploy takes 15 minutes or more, because the Container Apps environment and Front Door are slow to create.

**Tear down:** run **Terraform Destroy** and type `destroy`.

### In the Azure portal

**The Container App running in `rg-gatus-dev`**
![Container App](docs/images/08-container-app-overview.png)

**The image in Azure Container Registry, tagged with the commit SHA**
![ACR](docs/images/07-acr-repository.png)

**Front Door: the custom domain, approved with a managed certificate, and the origin group**
![Front Door domain](docs/images/09-front-door-domain.png)
![Origin group](docs/images/09b-front-door-origin-group.png)

**The Azure DNS zone**
![DNS](docs/images/10-public-dns-zones.png)

## CI/CD pipelines

There are four GitHub Actions workflows:

- **`docker.yml`:** runs the tests, builds the image for `linux/amd64`, smoke-tests it, scans it with Trivy and pushes it to ACR tagged with the commit SHA. It runs when the app changes.
- **`terraform-plan.yml`:** checks the Terraform and shows the plan. It runs on pull requests.
- **`deploy.yml`:** applies Terraform and checks the site is healthy. It runs after a merge or a new image.
- **`destroy.yml`:** tears down the main stack, and leaves the bootstrap alone. It only runs manually, after you type `destroy`.

### How a change gets to production

I work on a branch and open a pull request. The plan workflow runs lint, a security scan and a real `terraform plan` against the shared state, so I see exactly what's going to change before anything happens. When I merge the pull request into `main`, the right pipelines run on their own. An infrastructure change goes straight to deploy. An app change builds a new image, and as soon as that succeeds, the deploy picks up the new tag (after checking the tag exists in ACR).

The last step calls `/health` on the live site, and if it doesn't come back healthy, the pipeline fails. It retries for up to about 20 minutes, because a brand new Front Door takes a while to start answering.

Deploy and destroy share one concurrency group, so they queue instead of running at the same time. Destroy takes about 30 minutes, and Front Door is the slowest part.

### Keeping the pipelines fast

- **Path filters:** README and docs changes don't trigger anything.
- **No emulation:** the image is cross-compiled for amd64, so there's no slow emulated build.
- **Docker layer cache:** unchanged layers are reused between runs.
- **Parallel jobs:** lint, security and plan run at the same time (about 26 seconds in total).

### Screenshots

**Docker build and push (with the Trivy report saved as an artifact)**
![Docker build](docs/images/03-docker-pipeline.png)

**Terraform plan on a pull request**
![Plan jobs](docs/images/04-pr-terraform-plan.png)
![PR checks](docs/images/12-pr-checks-green.png)

**Deploy, including the health check**
![Deploy](docs/images/05-deploy-pipeline.png)

**Destroy**
![Destroy](docs/images/06-destroy-pipeline.png)

## Security

**No stored Azure secrets.** GitHub logs into Azure with OIDC, so there are no keys or client secrets anywhere. Each run gets a short-lived token, and Azure only trusts runs from this repo. I used GitHub's immutable subject format, which includes the numeric owner and repo IDs, so if someone deleted and recreated a repo with the same name, it still wouldn't be trusted.

![Federated credentials](docs/images/11-federated-credentials.png)

**Least privilege.** There are three managed identities rather than one admin:
- `id-gatus-pull` can only pull from the registry (AcrPull). It's the one the app uses.
- `id-gatus-gh-push` can only push to the registry (AcrPush, plus Reader), and only from `main`.
- `id-gatus-gh-terraform` has Contributor on the dev resource group only, plus the specific roles it needs: Reader on the shared group, Storage Blob Data Contributor on the state account, DNS Zone Contributor on the one zone, AcrPull on the registry and Managed Identity Operator on the pull identity. It can sign in from `main` and from pull requests, so plans can run before a merge.

**Registry.** The admin user is off, so there are no registry passwords. The app pulls with its managed identity.

**Traffic.** Front Door redirects HTTP to HTTPS and talks to the app over HTTPS only, and the Container App itself refuses plain HTTP. The certificate is a Front Door managed one, so there's no certificate for me to buy or install.

**Image.** The image is distroless and runs as non-root. Trivy scans every build, and the pipeline fails on any fixable critical vulnerability. Images are tagged with the commit SHA, never `latest`.

**Scanning.** Checkov (which checks the Terraform for security misconfigurations) and tflint (which catches Terraform mistakes and bad practices) run on every pull request, and the main stack passes. The one-off `infra/bootstrap` folder is excluded from the pipeline scan because I apply it by hand, but a local scan raised 17 findings. I went through them rather than hiding them:
- **Accepted, Premium tier only:** ACR zone redundancy, geo-replication, quarantine, image signing and dedicated data endpoints. Premium costs about $50 a month, against about $5 for Basic.
- **Accepted, needs a VNet:** ACR public network access and a private endpoint for the state storage. Private networking costs more and would block the GitHub runners.
- **Accepted for a learning project:** customer-managed keys, extra storage logging and SAS expiry. I'd turn these on in production.
- **Worth fixing next:** soft delete, and turning off shared-key access on the state account. Both are cheap, but they need a careful re-apply of the bootstrap.

**Tests.** The pipeline runs the app's own tests but skips four upstream packages (`client`, `config/endpoint`, `config/web` and `controller`). They need ICMP, live TLS behaviour or fixture files that a GitHub runner can't provide.

**Supply chain.** The Trivy action is pinned to a commit SHA, and the other actions are pinned to major versions.

**Known gap.** The Container App has external ingress, so it can also be reached directly at its own Azure address, not only through Front Door. To close that, I'd restrict ingress to Front Door only, by checking the Front Door ID header or limiting source addresses.

## Design decisions

**Two Terraform stacks.** The bootstrap (state, registry, DNS zone, identities) is created once and never destroyed. The main stack (app, Front Door, DNS records) is created and destroyed by the pipeline. That keeps the image, the DNS delegation and the state safe when I tear things down.

**No database.** Gatus keeps check history in memory, so it resets on every deploy. For a real setup, I'd add storage for it.

**One replica.** Gatus doesn't share work between copies, so running two would just mean every check runs twice.

**Container Apps.** It's the closest Azure match to Fargate. There's no cluster or servers to manage, which suits a single small app better than AKS would.

**Front Door.** It gives me a free managed certificate and the HTTP to HTTPS redirect without needing a virtual network. The catch is the always-on base fee, which is why I destroy the stack between sessions.

**amd64.** Container Apps runs amd64 images, so I build for that, and the pipeline builds on amd64 runners. It's the opposite of the ECS project, where ARM64 was cheaper.

**Terraform from the start.** I did the manual console version on AWS, so this time I went straight to Terraform and kept the console for checking.

## Lessons learned


**Terraform versions have to match.** State written by Terraform 1.17.3 can't be read by an older version. I pinned the workflows to the same version I use locally.

**Upstream tests failed in CI.** Some of Gatus's own tests need ICMP, live TLS or fixture files. I scoped the test step to the packages that run reliably instead of turning testing off.

**Checkov failed the first pull request.** All 17 findings were in the one-off bootstrap. I excluded that folder from the pipeline scan and wrote down the accepted risks above.

**Check the CPU architecture.** My Mac is ARM and Container Apps is amd64, so the image needs an explicit `linux/amd64` target. I also found my local Go was the Intel build, and replaced it with the native ARM one.

## Cost

Front Door Standard has a base fee of about $35 a month (roughly $1.17 a day), and it's charged for as long as the profile exists, even when nobody's using the site. That's why I destroy the stack after each session and redeploy it with one pipeline run when I need it.

What stays up between sessions costs very little: the state storage account, the Azure DNS zone and the identities. The Container Apps part is pennies while it's running. I also deleted the container registry once I'd finished (Basic is about $5 a month, always on) with a targeted destroy. To bring it back, run `terraform apply` in `infra/bootstrap`, then run the **Docker Build and Push** workflow.