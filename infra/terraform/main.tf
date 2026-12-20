terraform {
  required_providers {
    docker = {
      source  = "kreuzwerker/docker"
      version = "~> 4.7.0"
    }
  }
}

provider "docker" {}

data "docker_image" "api" {
  name = "devops-lab:v1"
}

resource "docker_container" "api" {
  name  = "devops-lab-terraform"
  image = data.docker_image.api.id
  env   = ["VERSION=v1"]

  read_only     = true
  security_opts = ["no-new-privileges:true"]

  capabilities {
    drop = ["ALL"]
  }

  ports {
    internal = 8080
    external = 8081
    ip       = "127.0.0.1"
  }
}
