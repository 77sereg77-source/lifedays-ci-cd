# LifeDays — CI/CD Deployment Platform

A Python web application delivered through an automated CI/CD pipeline using Jenkins, Docker, Linux, and SSH-based deployment.

The project demonstrates an end-to-end delivery workflow: source code checkout, dependency installation, automated testing, packaging, remote deployment, and post-deployment verification.

## Architecture

```mermaid
flowchart TD
    A[GitHub Repository] -->|Source changes| B[Jenkins Controller]
    B -->|Pipeline orchestration| C[Jenkins Agent]
    C --> D[Checkout and Dependencies]
    D --> E[Automated Tests]
    E --> F[Build Package]
    F -->|SSH / SCP| G[Deployment Server]
    G --> H[Gunicorn]
    H --> I[LifeDays Flask Application]
    I --> J[HTTP Smoke Tests]
```

### Infrastructure

| Component | Role |
|---|---|
| Jenkins Controller | Pipeline orchestration and job management |
| Jenkins Agent | Executes pipeline stages |
| Deployment Server | Receives and runs application releases |
| GitHub | Source code repository and change tracking |
| Docker | Provides isolated runtime environments |

The current deployment topology uses an Ubuntu host with dedicated Docker containers for the Jenkins Agent and Deployment Server.

## Technology Stack

- **Operating System:** Ubuntu Linux
- **CI/CD:** Jenkins
- **Containers:** Docker
- **Application:** Python 3.12, Flask
- **Application Server:** Gunicorn
- **Version Control:** Git, GitHub
- **Remote Access:** OpenSSH, SSH keys, SCP
- **Testing:** pytest
- **Automation:** Jenkins Pipeline, Bash

## CI/CD Pipeline

The Jenkins pipeline is defined as code in `Jenkinsfile`.

| Stage | Description |
|---|---|
| Checkout | Retrieves the source code from GitHub |
| Dependencies | Creates a Python virtual environment and installs dependencies |
| Tests | Executes automated tests and publishes JUnit results |
| Package | Creates a release archive containing the application and deployment files |
| Deploy | Transfers the release to the deployment server over SSH |
| Smoke Test | Verifies the deployed health endpoint and application response |

The pipeline runs on an agent with the `linux-python` label.

SCM polling is configured to check for repository changes every two minutes.

## Deployment Process

The deployment process uses SSH-based authentication and SCP file transfer.

Release archives are transferred to the deployment server and processed by `scripts/deploy.sh`.

The deployment layout uses release directories and a `current` symbolic link:

```text
/opt/lifedays/
├── incoming/
├── releases/
│   └── <BUILD_NUMBER>/
└── current -> releases/<BUILD_NUMBER>
```

The application runs using Gunicorn and is exposed through the deployment host on port `8001`.

## Application Verification

The pipeline performs post-deployment checks:

- `GET /health` — verifies application health.
- `GET /` — verifies that the application page is accessible.

The health endpoint returns the application status and version.

## Test Results

The automated test suite is executed with pytest.

Verified project results:

- 11 automated tests passed.
- Jenkins pipeline completed successfully.
- Application package was transferred to the deployment server.
- Gunicorn application process started successfully.
- Health endpoint returned HTTP 200.
- Application was accessible through a web browser.

## Repository Structure

```text
.
├── app.py
├── calculator.py
├── config/
├── scripts/
│   └── deploy.sh
├── static/
├── templates/
├── tests/
├── Jenkinsfile
├── Dockerfile
├── requirements.txt
├── requirements-dev.txt
└── VERSION
```

## Local Development

Create and activate a virtual environment:

```bash
python3 -m venv .venv
source .venv/bin/activate
```

Install dependencies:

```bash
python -m pip install -r requirements-dev.txt
```

Run tests:

```bash
python -m pytest -v
```

Start the application locally:

```bash
python -m flask --app app run --host 0.0.0.0
```

## Configuration

The Jenkins pipeline expects the following configuration:

- Agent label: `linux-python`
- Deployment SSH credential ID: `deploy-ssh`
- Deployment host and port configured in `Jenkinsfile`
- SSH access from the Jenkins Agent to the Deployment Server

Private keys and credentials are managed through Jenkins Credentials. Secrets must not be committed to the repository.

For hardened environments, SSH host key verification should be enabled and configured explicitly.

## Engineering Scope

This implementation demonstrates:

- Linux-based service and environment configuration
- Docker container management
- Jenkins Pipeline as Code
- Automated testing in CI
- SSH-based remote deployment
- Release directory management
- Application health checks and smoke testing

The architecture can be extended with infrastructure automation, monitoring, centralized logging, container orchestration, and cloud deployment.

---

**Project:** LifeDays CI/CD Deployment Platform
**Repository:** [GitHub](https://github.com/77sereg77-source/lifedays-ci-cd)

## Troubleshooting & Engineering Decisions

### Gunicorn PID file conflict

During deployment testing, consecutive releases exposed a Gunicorn process lifecycle issue.

**Observed symptoms:**

- Gunicorn reported that another process was already running.
- The PID file could refer to a process that had not fully terminated.
- The deployment health check failed and triggered rollback.

**Root cause:**

The deployment script sent SIGTERM to the previous Gunicorn master and attempted to start a new instance before the old process had fully exited. This created a race condition around the shared PID file and application port.

**Resolution:**

The deployment script was updated to:

- Check whether the Gunicorn master process is still alive.
- Wait for graceful process termination.
- Remove the PID file after the process has stopped.
- Start the new release.
- Retry the health check for up to 30 seconds.
- Restore the previous release if the new deployment does not become healthy.

**Verification:**

The updated pipeline completed successfully in Jenkins Build #11.

The deployment server confirmed:

- Active release: `releases/11`
- Gunicorn master process: running
- Health endpoint: HTTP 200
- Application status: `ok`
- Application version: `1.0.0`

This incident demonstrates practical troubleshooting of process management, deployment sequencing, health checks, and rollback behavior.

## Future Improvements

Potential next steps:

- Add automated infrastructure provisioning.
- Introduce centralized application and system logging.
- Add monitoring and alerting.
- Implement container orchestration.
- Improve SSH host key management and deployment security.
- Add automated deployment recovery tests.
