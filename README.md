# Collections CI/CD lab (FastAPI + Windows EC2 + PostgreSQL/RDS)

This starter repository is a small learning project for demonstrating the interview scenario:

**GitHub -> CodePipeline -> CodeBuild (test/package) -> S3 artifact -> CodeDeploy -> Windows EC2**

It is intentionally a one-server lab. It includes an optional Alembic migration that adds a `payment_status` column to a PostgreSQL `sponsor_payments` table.

## Before you start

- Use a test AWS account and one AWS Region for all resources. For South Africa, `af-south-1` is a reasonable starting region if the required EC2/RDS instance options are offered there.
- Check **Billing / Free Tier / Credits** first. “Free account” offers depend on account creation date and plan. Do not assume Windows EC2, a public IPv4 address, RDS storage, snapshots, NAT gateways, or data transfer are free.
- Create only one Windows EC2 instance and (optionally) one small single-AZ RDS PostgreSQL database for this lab. Do not create four production-sized environments just to practise.
- Never put passwords, database URLs, access keys, or `.env` files in GitHub.

## 1. Run the app locally first

Use Python 3.11 or later:

```bash
python -m venv .venv
source .venv/bin/activate       # macOS/Linux
# On Windows PowerShell instead: .\.venv\Scripts\Activate.ps1
python -m pip install -r requirements-dev.txt
python -m pytest -q
uvicorn app.main:app --reload
```

Open `http://127.0.0.1:8000/` and `http://127.0.0.1:8000/health`.

## 2. Push the project to GitHub

Create a new private GitHub repository, for example `collections-cicd-lab`, then from this folder run:

```bash
git init
git add .
git commit -m "Add Collections FastAPI deployment lab"
git branch -M main
git remote add origin https://github.com/YOUR-USERNAME/collections-cicd-lab.git
git push -u origin main
```

Replace `YOUR-USERNAME` with your GitHub username. Do not commit credentials.

## 3. Prepare one Windows EC2 instance

Create an EC2 instance using a Windows Server AMI that is available and eligible for your account/region. Use a small instance for the lab only if AWS currently marks it eligible and it can run the workload.

Tag it:

- Key: `Environment`
- Value: `DEV`

Attach an EC2 instance role (instance profile) that has:

- `AmazonSSMManagedInstanceCore` if using Systems Manager;
- permission for the instance to download the specific CodePipeline artifact objects from the pipeline's artifact S3 bucket (add this after the pipeline creates the bucket);
- read access only to the database connection parameter in Parameter Store if using the optional RDS migration.

For RDP, restrict TCP 3389 to **your own current public IP only**. Do not open RDP to `0.0.0.0/0`.

Install Python 3.11+ on the Windows instance and make sure `python` is available in PowerShell's PATH. Install the AWS CLI if you intend to use the Parameter Store migration helper.

### Install the CodeDeploy agent

Run PowerShell as Administrator on the Windows instance. Change the region if your resources are not in `af-south-1`:

```powershell
$region = 'af-south-1'
New-Item -Path 'C:\Temp' -ItemType Directory -Force | Out-Null
$url = "https://s3.$region.amazonaws.com/aws-codedeploy-$region/latestv2/codedeploy-agent.msi"
Invoke-WebRequest -Uri $url -OutFile 'C:\Temp\codedeploy-agent.msi'
Start-Process msiexec.exe -ArgumentList '/i C:\Temp\codedeploy-agent.msi /quiet /l*v C:\Temp\codedeploy-install.log' -Wait
Get-Service -Name codedeployagent
```

The service should show `Running`. Use the CodeDeploy agent installer from the same AWS Region as your CodeDeploy application.

## 4. Create the CodeDeploy application and deployment group

In the AWS Console, select the same Region as your EC2 instance:

1. Open **CodeDeploy -> Applications -> Create application**.
2. Name it `CollectionsApi`.
3. Compute platform: **EC2/On-premises**.
4. Create a deployment group named `Collections-DEV-DG`.
5. Select the CodeDeploy service role (the console can guide you through creating one).
6. Choose **Amazon EC2 instances** and select instances by tag: `Environment = DEV`.
7. Choose **In-place** deployment for this first lab.

## 5. Create the pipeline

1. Open **CodePipeline -> Create pipeline -> Build custom pipeline**.
2. Name: `CollectionsApi-Pipeline`.
3. Use the default S3 artifact store created by the wizard in the same Region.
4. Source provider: **GitHub via GitHub App / AWS CodeConnections**. Create/authorize the connection and select your repository and `main` branch.
5. Add a **Build** stage using CodeBuild. Create a new project with a Linux managed image, standard environment, and a supported Python 3.11 runtime. Use the repository's `buildspec.yml`.
6. Make the CodeBuild output the pipeline artifact (for example, `BuildArtifact`). The build runs the tests and passes the packaged revision to the next stage.
7. Add a **Deploy** stage using **AWS CodeDeploy**. Select application `CollectionsApi` and deployment group `Collections-DEV-DG`.
8. Create the pipeline and let the first run finish.

The pipeline wizard creates service roles for the pipeline/build actions where needed. Review permissions and restrict them for a real system.

## 6. Test an application change

Edit the message or version in `app/main.py`, commit and push:

```bash
git add .
git commit -m "Change Collections API response"
git push
```

Watch CodePipeline. It should:

1. notice the GitHub change;
2. run CodeBuild and the tests;
3. stop if the tests fail;
4. place the built revision in the pipeline artifact store;
5. ask CodeDeploy to install that revision on the DEV Windows EC2 instance;
6. run the PowerShell lifecycle hooks and the `/health` check.

The app listens on TCP port 8000 for this lab. The PowerShell start script launches it as a background process for learning purposes; a production Windows deployment should run the API under a properly managed Windows service or an IIS/reverse-proxy arrangement with an appropriate restart policy. Add an inbound rule for port 8000 from your own IP only if you need to open it in a browser. Do not expose it publicly in a real deployment; use a load balancer and appropriate network controls.

## 7. Optional: add PostgreSQL RDS and run the migration

Do this only after the application pipeline works. It can incur charges.

1. Create a PostgreSQL RDS database in the same VPC as the EC2 instance.
2. Set **Public access = No**.
3. Create a database security group with inbound TCP 5432 allowed **from the EC2 instance security group only**. Do not allow `0.0.0.0/0`.
4. Store the connection URL as a **SecureString standard parameter** in Systems Manager Parameter Store, for example `/collections/dev/database-url`. Use a database URL shaped like `postgresql+psycopg://USER:PASSWORD@RDS-ENDPOINT:5432/DBNAME`; do not put a real URL in this repository. URL-encode special characters in the username/password.
5. Give the EC2 instance role permission to read only that parameter (and decrypt it if your KMS key requires it).
6. Set the machine-level variable on the Windows EC2 instance, replacing the path with the actual parameter name:

```powershell
[Environment]::SetEnvironmentVariable('COLLECTIONS_DB_PARAMETER', '/collections/dev/database-url', 'Machine')
```

7. Install the AWS CLI on the instance, confirm its instance role can read that one parameter, and reboot the test instance so the machine-level setting is available to deployment hooks.
8. Push a new change to trigger deployment. The `migrate.ps1` hook reads the secret from Parameter Store and runs `alembic upgrade head`. The `start.ps1` hook reads the same parameter again and passes the connection URL to the FastAPI process, so its health check can verify the database connection.

The migrations create `sponsor_payments`, then add `payment_status` with a default of `PENDING`. They do not copy Development data into another environment.

**Important production rule:** this sample runs the migration from the deployment hook because the lab has one target EC2 instance. Do not let every web-server instance run the same migration in a multi-instance production deployment. Use a separate, one-time migration action/job in the pipeline (for example, a controlled CodeBuild job attached to the VPC) and make the deployment wait for it to succeed.

## 8. Extend the lab to UAT, Staging, and Production

For a real setup, each environment has its own resources and database:

- EC2 tags: `Environment=DEV`, `UAT`, `STAGING`, `PROD`.
- CodeDeploy groups: `Collections-DEV-DG`, `Collections-UAT-DG`, `Collections-STAGING-DG`, `Collections-PROD-DG`.
- RDS databases: separate database instances or securely isolated databases per environment; never overwrite Production with Development data.
- Parameter Store paths: `/collections/dev/database-url`, `/collections/uat/database-url`, and so on.

Add CodePipeline stages in this order:

1. Source
2. Build + automated tests
3. Deploy DEV + smoke tests
4. Deploy UAT + business-user testing
5. Manual approval for UAT sign-off
6. Deploy Staging + integration/performance tests
7. Manual Production approval
8. Deploy Production + health checks

Each deployment action consumes the **same BuildArtifact**. Do not rebuild the code between environments. Use a separate deployment group and environment-specific configuration for each stage.

## 9. Clean up after practising

To avoid ongoing charges:

1. Delete the CodePipeline pipeline.
2. Delete the CodeDeploy deployment group and application.
3. Delete the CodeBuild project.
4. Delete the RDS DB instance and any manual snapshots you no longer need.
5. Terminate the EC2 instance (stopping it may still leave storage and public IPv4 charges).
6. Delete unused EBS volumes, Elastic IP addresses, NAT gateways, load balancers, S3 buckets/artifacts, and Parameter Store values.
7. Check Billing / Cost Explorer after cleanup.

## Interview explanation

"I connected GitHub to CodePipeline. CodeBuild runs the tests and packages one version of the FastAPI application. The package is kept as an artifact in S3. CodeDeploy uses its agent on the Windows EC2 instance and the appspec.yml lifecycle scripts to install and start that version. The pipeline then promotes the same artifact through UAT, Staging and Production, with testing and approvals between stages. PostgreSQL changes are versioned with Alembic and applied as a controlled one-time migration to each environment's own private RDS database. I keep credentials outside the repository, use IAM roles, and clean up or right-size non-production resources to manage cost."
