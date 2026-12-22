pipeline {
  agent any

  environment {
    GITHUB_REPO_URL  = 'https://github.com/srinutechguru/p01-3tier-nodejs-mysql-nginx.git'
    DOCKERHUB_USER   = 'srinutechguru'
    FRONTEND_IMAGE   = "${DOCKERHUB_USER}/p01-frontend:v1.0.${BUILD_NUMBER}"
    BACKEND_IMAGE    = "${DOCKERHUB_USER}/p01-backend:v1.0.${BUILD_NUMBER}"
    SONAR_HOST       = 'http://localhost:9000'
    SLACK_CHANNEL    = '#srinutechguru-cicd'
    KUBECONFIG_CRED  = 'kubeconfig-kind'
  }

  stages {
    stage('1. Checkout') {
      steps {
        git branch: 'main', url: "${GITHUB_REPO_URL}"
      }
      post {
        success { slackSend(channel: env.SLACK_CHANNEL, color: 'good', message: ":white_check_mark: *[P01 #${BUILD_NUMBER}] Checkout succeeded* (<${BUILD_URL}|View Build>)") }
        failure { slackSend(channel: env.SLACK_CHANNEL, color: 'danger', message: ":x: *[P01 #${BUILD_NUMBER}] Checkout FAILED* (<${BUILD_URL}|View Build>)") }
      }
    }

    stage('2. Test Backend') {
      steps {
        dir('app/backend') {
          sh 'npm install && npm test'
        }
      }
      post {
        success { slackSend(channel: env.SLACK_CHANNEL, color: 'good', message: ":white_check_mark: *[P01 #${BUILD_NUMBER}] Backend tests passed*") }
        failure { slackSend(channel: env.SLACK_CHANNEL, color: 'danger', message: ":x: *[P01 #${BUILD_NUMBER}] Backend tests FAILED* (<${BUILD_URL}|Logs>)") }
      }
    }

    stage('3. SonarQube Scan') {
      steps {
        withCredentials([string(credentialsId: 'sonarqube-token', variable: 'SONAR_TOKEN')]) {
          sh "sonar-scanner -Dsonar.projectKey=p01-3tier -Dsonar.sources=. -Dsonar.host.url=${SONAR_HOST} -Dsonar.login=\${SONAR_TOKEN} || true"
        }
      }
      post {
        success { slackSend(channel: env.SLACK_CHANNEL, color: 'good', message: ":mag: *[P01 #${BUILD_NUMBER}] SonarQube scan completed* (<${SONAR_HOST}|Open SonarQube>)") }
        failure { slackSend(channel: env.SLACK_CHANNEL, color: 'danger', message: ":x: *[P01 #${BUILD_NUMBER}] SonarQube scan FAILED* (<${BUILD_URL}|Logs>)") }
      }
    }

    stage('4. Validate Kustomize Overlays') {
      steps {
        sh '''
          for env in dev qa perf uat pre-prod prod; do
            kubectl kustomize "k8s/overlays/${env}" > /dev/null
            echo "OK: k8s/overlays/${env}"
          done
        '''
      }
      post {
        success { slackSend(channel: env.SLACK_CHANNEL, color: 'good', message: ":white_check_mark: *[P01 #${BUILD_NUMBER}] All 6 Kustomize overlays valid*") }
        failure { slackSend(channel: env.SLACK_CHANNEL, color: 'danger', message: ":x: *[P01 #${BUILD_NUMBER}] Kustomize validation FAILED* (<${BUILD_URL}|Logs>)") }
      }
    }

    stage('5. Build Docker Images') {
      steps {
        sh """
          docker build -t ${FRONTEND_IMAGE} ./app/frontend
          docker build -t ${BACKEND_IMAGE} ./app/backend
        """
      }
      post {
        success { slackSend(channel: env.SLACK_CHANNEL, color: 'good', message: ":whale: *[P01 #${BUILD_NUMBER}] Built Docker images* (`${FRONTEND_IMAGE}`, `${BACKEND_IMAGE}`)") }
        failure { slackSend(channel: env.SLACK_CHANNEL, color: 'danger', message: ":x: *[P01 #${BUILD_NUMBER}] Docker build FAILED* (<${BUILD_URL}|Logs>)") }
      }
    }

    stage('6. Trivy Security Scan (Local CLI)') {
      steps {
        sh """
          trivy image --severity HIGH,CRITICAL --exit-code 0 ${FRONTEND_IMAGE}
          trivy image --severity HIGH,CRITICAL --exit-code 0 ${BACKEND_IMAGE}
        """
      }
      post {
        success { slackSend(channel: env.SLACK_CHANNEL, color: 'good', message: ":shield: *[P01 #${BUILD_NUMBER}] Trivy image scan completed*") }
        failure { slackSend(channel: env.SLACK_CHANNEL, color: 'danger', message: ":x: *[P01 #${BUILD_NUMBER}] Trivy scan FAILED* (<${BUILD_URL}|Logs>)") }
      }
    }

    stage('7. Push to Docker Hub') {
      steps {
        withCredentials([usernamePassword(credentialsId: 'dockerhub-creds', usernameVariable: 'DOCKER_USER', passwordVariable: 'DOCKER_PASS')]) {
          sh '''
            echo "$DOCKER_PASS" | docker login -u "$DOCKER_USER" --password-stdin
            docker push "${FRONTEND_IMAGE}"
            docker push "${BACKEND_IMAGE}"
          '''
        }
      }
      post {
        success { slackSend(channel: env.SLACK_CHANNEL, color: 'good', message: ":rocket: *[P01 #${BUILD_NUMBER}] Pushed images to Docker Hub (`${DOCKERHUB_USER}`)*") }
        failure { slackSend(channel: env.SLACK_CHANNEL, color: 'danger', message: ":x: *[P01 #${BUILD_NUMBER}] Docker Hub push FAILED* (<${BUILD_URL}|Logs>)") }
      }
    }

    stage('8. Deploy to KinD (dev)') {
      steps {
        withCredentials([file(credentialsId: env.KUBECONFIG_CRED, variable: 'KUBECONFIG')]) {
          sh '''
            kubectl create namespace p01-dev --dry-run=client -o yaml | kubectl apply -f -
            kubectl apply -k k8s/overlays/dev
            kubectl rollout status deployment/backend -n p01-dev --timeout=90s
            kubectl rollout status deployment/frontend -n p01-dev --timeout=90s
          '''
        }
      }
      post {
        success { slackSend(channel: env.SLACK_CHANNEL, color: 'good', message: ":white_check_mark: *[P01 #${BUILD_NUMBER}] Deployed to DEV (`p01-dev`)*") }
        failure { slackSend(channel: env.SLACK_CHANNEL, color: 'danger', message: ":x: *[P01 #${BUILD_NUMBER}] DEV deploy FAILED* (<${BUILD_URL}|Logs>)") }
      }
    }

    stage('9. Approve & Deploy (qa)') {
      steps {
        script {
          slackSend(channel: env.SLACK_CHANNEL, color: 'warning', message: ":hourglass_flowing_sand: *[P01 #${BUILD_NUMBER}] Approval required for QA* — <${BUILD_URL}input|Click to Approve>")
          timeout(time: 30, unit: 'MINUTES') {
            input message: 'Deploy P01 to QA (p01-qa)?', ok: 'Yes, Deploy QA'
          }
        }
        withCredentials([file(credentialsId: env.KUBECONFIG_CRED, variable: 'KUBECONFIG')]) {
          sh '''
            kubectl create namespace p01-qa --dry-run=client -o yaml | kubectl apply -f -
            kubectl apply -k k8s/overlays/qa
            kubectl rollout status deployment/backend -n p01-qa --timeout=90s
            kubectl rollout status deployment/frontend -n p01-qa --timeout=90s
          '''
        }
      }
      post {
        success { slackSend(channel: env.SLACK_CHANNEL, color: 'good', message: ":white_check_mark: *[P01 #${BUILD_NUMBER}] Deployed to QA (`p01-qa`)*") }
        failure { slackSend(channel: env.SLACK_CHANNEL, color: 'danger', message: ":x: *[P01 #${BUILD_NUMBER}] QA deploy FAILED or aborted*") }
      }
    }

    stage('10. Approve & Deploy (perf)') {
      steps {
        script {
          slackSend(channel: env.SLACK_CHANNEL, color: 'warning', message: ":hourglass_flowing_sand: *[P01 #${BUILD_NUMBER}] Approval required for PERF* — <${BUILD_URL}input|Click to Approve>")
          timeout(time: 30, unit: 'MINUTES') {
            input message: 'Deploy P01 to PERF (p01-perf)?', ok: 'Yes, Deploy PERF'
          }
        }
        withCredentials([file(credentialsId: env.KUBECONFIG_CRED, variable: 'KUBECONFIG')]) {
          sh '''
            kubectl create namespace p01-perf --dry-run=client -o yaml | kubectl apply -f -
            kubectl apply -k k8s/overlays/perf
            kubectl rollout status deployment/backend -n p01-perf --timeout=90s
            kubectl rollout status deployment/frontend -n p01-perf --timeout=90s
          '''
        }
      }
      post {
        success { slackSend(channel: env.SLACK_CHANNEL, color: 'good', message: ":white_check_mark: *[P01 #${BUILD_NUMBER}] Deployed to PERF (`p01-perf`)*") }
        failure { slackSend(channel: env.SLACK_CHANNEL, color: 'danger', message: ":x: *[P01 #${BUILD_NUMBER}] PERF deploy FAILED or aborted*") }
      }
    }

    stage('11. Approve & Deploy (uat)') {
      steps {
        script {
          slackSend(channel: env.SLACK_CHANNEL, color: 'warning', message: ":hourglass_flowing_sand: *[P01 #${BUILD_NUMBER}] Approval required for UAT* — <${BUILD_URL}input|Click to Approve>")
          timeout(time: 30, unit: 'MINUTES') {
            input message: 'Deploy P01 to UAT (p01-uat)?', ok: 'Yes, Deploy UAT'
          }
        }
        withCredentials([file(credentialsId: env.KUBECONFIG_CRED, variable: 'KUBECONFIG')]) {
          sh '''
            kubectl create namespace p01-uat --dry-run=client -o yaml | kubectl apply -f -
            kubectl apply -k k8s/overlays/uat
            kubectl rollout status deployment/backend -n p01-uat --timeout=90s
            kubectl rollout status deployment/frontend -n p01-uat --timeout=90s
          '''
        }
      }
      post {
        success { slackSend(channel: env.SLACK_CHANNEL, color: 'good', message: ":white_check_mark: *[P01 #${BUILD_NUMBER}] Deployed to UAT (`p01-uat`)*") }
        failure { slackSend(channel: env.SLACK_CHANNEL, color: 'danger', message: ":x: *[P01 #${BUILD_NUMBER}] UAT deploy FAILED or aborted*") }
      }
    }

    stage('12. Approve & Deploy (pre-prod)') {
      steps {
        script {
          slackSend(channel: env.SLACK_CHANNEL, color: 'warning', message: ":hourglass_flowing_sand: *[P01 #${BUILD_NUMBER}] Approval required for PRE-PROD* — <${BUILD_URL}input|Click to Approve>")
          timeout(time: 30, unit: 'MINUTES') {
            input message: 'Deploy P01 to PRE-PROD (p01-pre-prod)?', ok: 'Yes, Deploy PRE-PROD'
          }
        }
        withCredentials([file(credentialsId: env.KUBECONFIG_CRED, variable: 'KUBECONFIG')]) {
          sh '''
            kubectl create namespace p01-pre-prod --dry-run=client -o yaml | kubectl apply -f -
            kubectl apply -k k8s/overlays/pre-prod
            kubectl rollout status deployment/backend -n p01-pre-prod --timeout=90s
            kubectl rollout status deployment/frontend -n p01-pre-prod --timeout=90s
          '''
        }
      }
      post {
        success { slackSend(channel: env.SLACK_CHANNEL, color: 'good', message: ":white_check_mark: *[P01 #${BUILD_NUMBER}] Deployed to PRE-PROD (`p01-pre-prod`)*") }
        failure { slackSend(channel: env.SLACK_CHANNEL, color: 'danger', message: ":x: *[P01 #${BUILD_NUMBER}] PRE-PROD deploy FAILED or aborted*") }
      }
    }

    stage('13. Approve & Deploy (prod)') {
      steps {
        script {
          slackSend(channel: env.SLACK_CHANNEL, color: 'warning', message: ":rotating_light: *[P01 #${BUILD_NUMBER}] PRODUCTION approval required!* — <${BUILD_URL}input|Click to Approve>")
          timeout(time: 30, unit: 'MINUTES') {
            input message: 'FINAL APPROVAL: Deploy P01 to PRODUCTION (p01-prod)?', ok: 'Yes, Deploy PROD'
          }
        }
        withCredentials([file(credentialsId: env.KUBECONFIG_CRED, variable: 'KUBECONFIG')]) {
          sh '''
            kubectl create namespace p01-prod --dry-run=client -o yaml | kubectl apply -f -
            kubectl apply -k k8s/overlays/prod
            kubectl rollout status deployment/backend -n p01-prod --timeout=90s
            kubectl rollout status deployment/frontend -n p01-prod --timeout=90s
          '''
        }
      }
      post {
        success { slackSend(channel: env.SLACK_CHANNEL, color: 'good', message: ":tada: *[P01 #${BUILD_NUMBER}] PRODUCTION (`p01-prod`) DEPLOYED SUCCESSFULLY!*") }
        failure { slackSend(channel: env.SLACK_CHANNEL, color: 'danger', message: ":x: *[P01 #${BUILD_NUMBER}] PRODUCTION deploy FAILED or aborted!*") }
      }
    }
  }
}
