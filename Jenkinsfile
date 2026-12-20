pipeline {
    agent any
    options {
        timeout(time: 5, unit: 'MINUTES')
        disableConcurrentBuilds()
    }
    stages {
        stage('Test API') {
            steps { sh 'make test' }
        }
        stage('Rehearse rollback') {
            steps { sh 'make demo' }
        }
    }
}
