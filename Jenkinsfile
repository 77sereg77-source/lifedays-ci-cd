pipeline {
    agent { label 'linux-python' }

    options {
        skipDefaultCheckout()
        disableConcurrentBuilds()
    }

    triggers {
        pollSCM('H/2 * * * *')
    }

    environment {
        DEPLOY_HOST = '172.17.0.1'
        DEPLOY_PORT = '2223'
    }

    stages {
        stage('Checkout') {
            steps {
                deleteDir()
                checkout scm
            }
        }

        stage('Dependencies') {
            steps {
                sh '''
                    python3 -m venv .venv
                    .venv/bin/python -m pip install -r requirements-dev.txt
                '''
            }
        }

        stage('Tests') {
            steps {
                sh '.venv/bin/python -m pytest -q --junitxml=results.xml'
            }
            post {
                always {
                    junit 'results.xml'
                }
            }
        }

        stage('Package') {
            steps {
                sh '''
                    mkdir -p dist
                    tar -czf dist/lifedays.tar.gz \
                        app.py calculator.py VERSION \
                        requirements.txt templates static scripts config
                '''
                archiveArtifacts artifacts: 'dist/lifedays.tar.gz', fingerprint: true
            }
        }

        stage('Deploy') {
            steps {
                sshagent(credentials: ['deploy-ssh']) {
                    sh '''
                        scp -P "$DEPLOY_PORT" -o BatchMode=yes \
                            dist/lifedays.tar.gz \
                            deploy@$DEPLOY_HOST:/opt/lifedays/incoming/$BUILD_NUMBER.tar.gz

                        ssh -p "$DEPLOY_PORT" -o BatchMode=yes \
                            deploy@$DEPLOY_HOST \
                            "bash -s -- $BUILD_NUMBER" < scripts/deploy.sh
                    '''
                }
            }
        }

        stage('Smoke test') {
            steps {
                sh '''
                    curl -fsS http://$DEPLOY_HOST:8001/health
                    curl -fsS http://$DEPLOY_HOST:8001/ | grep -q LifeDays
                '''
            }
        }
    }
}
