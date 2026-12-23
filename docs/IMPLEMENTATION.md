# Jenkins CI/CD Implementation Report

## 1. Project Overview

This project implements an automated CI/CD pipeline for the LifeDays Python web application.

The infrastructure consists of three logical components:

- Jenkins Controller — pipeline orchestration and management.
- Jenkins Agent — executes pipeline stages.
- Deployment Server — receives and runs application releases.

The implementation covers source code checkout, dependency installation, automated testing, packaging, remote deployment, and post-deployment verification.

## 2. Infrastructure Architecture

| Component | Environment | Purpose |
|---|---|---|
| Jenkins Controller | Ubuntu 26.10 VM | Pipeline orchestration |
| Jenkins Agent | Ubuntu 24.04 Docker container | Pipeline execution |
| Deployment Server | Ubuntu 24.04 Docker container | Application deployment |
| Source Repository | GitHub | Version control |
| Application Runtime | Python 3.12 / Gunicorn | Runs the web application |

The Jenkins Controller runs separately in an Ubuntu virtual machine. The Agent and Deployment Server run in dedicated Docker containers on the same Ubuntu host.

### Network Configuration

| Service | Address / Port |
|---|---|
| Jenkins Web Interface | 192.168.64.7:8080 |
| Agent SSH | Host port 2222 |
| Deployment SSH | Host port 2223 |
| Application HTTP | Host port 8001 |

The internal Docker network is used for communication between the Agent and Deployment Server.

## 3. Jenkins Controller Installation

The Controller was installed on Ubuntu Linux.

### 3.1 Java Installation

OpenJDK 21 was installed:

```bash
sudo apt update
sudo apt install -y openjdk-21-jdk
java -version
```

### 3.2 Jenkins Installation

The official Jenkins stable repository was configured and the Jenkins package installed.

```bash
sudo mkdir -p /etc/apt/keyrings

sudo wget -O /etc/apt/keyrings/jenkins-keyring.asc \
https://pkg.jenkins.io/debian-stable/jenkins.io-2026.key

echo "deb [signed-by=/etc/apt/keyrings/jenkins-keyring.asc] https://pkg.jenkins.io/debian-stable binary/" \
| sudo tee /etc/apt/sources.list.d/jenkins.list

sudo apt update
sudo apt install -y jenkins
```

The Jenkins service was enabled and started:

```bash
sudo systemctl enable --now jenkins
sudo systemctl status jenkins
```

### 3.3 Initial Configuration

The Jenkins web interface was opened at:

`http://192.168.64.7:8080/`

Initial setup included:

- Unlocking Jenkins.
- Installing suggested plugins.
- Creating an administrator account.
- Configuring the Jenkins URL.
- Setting the built-in Controller executor count to zero.

The SSH Agent plugin was installed for SSH-based deployment operations in Pipeline.

## 4. Jenkins Agent Configuration

A dedicated Ubuntu 24.04 Docker container was configured as the Jenkins Agent.

The Agent environment includes:

- OpenSSH Server.
- OpenJDK 21.
- Python 3.12.
- Git.
- pip and virtual environment support.
- ZIP and curl utilities.

A dedicated `jenkins` user was created.

SSH public-key authentication was configured between the Controller and Agent.

The node was registered in Jenkins with:

| Setting | Value |
|---|---|
| Node name | linux-python-agent |
| Label | linux-python |
| Remote root | /home/jenkins |
| Executors | 1 |
| SSH port | 2222 |

The Agent connection was tested and the node became Online.

## 5. Deployment Server Configuration

A separate Ubuntu 24.04 Docker container was configured as the Deployment Server.

A dedicated `deploy` user was created.

The following packages were installed:

- OpenSSH Server.
- Python 3.
- Python virtual environment support.
- pip.
- Git.
- curl.

The deployment directories were created:

```text
/opt/lifedays/
├── incoming/
├── releases/
└── current
```

The `current` symbolic link identifies the active application release.

The application is served by Gunicorn on port 8000 inside the container. The host exposes the application on port 8001.

## 6. SSH Authentication and Jenkins Credentials

SSH key authentication was configured for remote operations.

Two Jenkins credentials were configured:

| Credential ID | Purpose |
|---|---|
| agent-ssh-key-fixed | Controller to Agent |
| deploy-ssh | Agent to Deployment Server |

The private keys were stored in Jenkins Credentials.

The public keys were installed in the appropriate users' `authorized_keys` files.

SSH and SCP connectivity were tested before executing the deployment pipeline.

No private keys, passwords, or access tokens are stored in the Git repository.

Note: host key verification for the Jenkins Agent connection was relaxed for this isolated lab environment. Production environments should use strict host key verification.

## 7. Jenkins Pipeline Implementation

The pipeline is defined as code in the `Jenkinsfile`.

The pipeline uses the `linux-python` agent label.

### Pipeline Stages

| Stage | Description |
|---|---|
| Checkout | Retrieves source code from GitHub |
| Dependencies | Creates a virtual environment and installs dependencies |
| Tests | Runs pytest and publishes JUnit results |
| Package | Creates a release archive |
| Deploy | Transfers the package using SSH and SCP |
| Smoke Test | Checks application health and HTTP response |

SCM polling is configured to check the repository for changes every two minutes.

### Pipeline Workflow

```mermaid
flowchart TD
    A[GitHub] --> B[Jenkins Controller]
    B --> C[Jenkins Agent]
    C --> D[Checkout]
    D --> E[Dependencies]
    E --> F[Automated Tests]
    F --> G[Package]
    G --> H[SSH / SCP Deployment]
    H --> I[Deployment Server]
    I --> J[Gunicorn Application]
    J --> K[Smoke Tests]
```

## 8. Application Testing

Automated tests are executed with pytest.

The test command is:

```bash
python -m pytest -v
```

The verified test result was:

- 11 tests passed.
- 0 test failures.

Jenkins publishes the test results in JUnit format.

## 9. Deployment and Verification

The deployment script is located at:

`scripts/deploy.sh`

The deployment process:

1. Validates the build number.
2. Extracts the release archive.
3. Creates a Python virtual environment.
4. Installs application dependencies.
5. Stops the previous Gunicorn process.
6. Switches the active release.
7. Starts the new application process.
8. Checks application health.
9. Restores the previous release if the health check fails.

The health endpoint is:

`http://127.0.0.1:8000/health`

The application is accessible externally through:

`http://192.168.64.7:8001`

## 10. Troubleshooting and Resolution

During deployment testing, a Gunicorn PID file conflict was identified.

### Symptoms

Gunicorn reported that another process was already running or that the PID file was stale.

### Root Cause

The previous Gunicorn master process had not fully terminated before the new process attempted to use the shared PID file.

### Resolution

The deployment script was updated to:

- Check process state.
- Wait for graceful termination.
- Remove the PID file after process termination.
- Start the new release.
- Retry the health check for up to 30 seconds.
- Attempt rollback if the new release does not become healthy.

### Verification

Jenkins Build #11 completed successfully.

The Deployment Server confirmed:

- Active release: `releases/11`
- Gunicorn master process: running
- Health endpoint: HTTP 200
- Application status: `ok`
- Application version: `1.0.0`

## 11. Final Results

The following results were verified:

- Jenkins Controller installed and running.
- Jenkins Agent connected and Online.
- Deployment Server configured and accessible.
- SSH authentication configured.
- CI/CD pipeline implemented as code.
- Automated tests executed successfully.
- Application package deployed remotely.
- Gunicorn application process running.
- Health check returned HTTP 200.
- Successful Jenkins Build #11 completed in 21 seconds.

## 12. Evidence and Screenshots

Screenshots documenting the implementation are stored in:

`docs/screenshots/`

| File | Evidence |
|---|---|
| 01-jenkins-dashboard-build-12.png | Jenkins Controller |
| 02-jenkins-nodes-agent.png | Jenkins Agent Online |
| 03-linux-docker-deployment.png | Deployment Server |
| 04-jenkins-pipeline-stages-build-12.png | Successful Jenkins Pipeline |
| 05-test-results.png | Automated test results |
| 06-deployment-verified.png | Active release and health check |

## 13. Conclusion

The project demonstrates an end-to-end CI/CD workflow using Jenkins, Linux, Docker, GitHub, Python, and SSH.

The implementation includes separate Controller, Agent, and Deployment Server roles, automated testing, remote deployment, health checks, and rollback handling.

The pipeline was successfully executed and the deployed application was verified.

---

**Project Repository:**  
https://github.com/77sereg77-source/lifedays-ci-cd
