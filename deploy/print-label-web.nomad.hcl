# Reference Nomad job spec for homelab (tofu/nomad/jobs/print-label-web.nomad.hcl).
# Runs on home-vm (node_pool = "home", bridged onto the LAN) so it can reach
# the Brother PT-P900W directly at 192.168.1.86:9100 with no relay.
job "print-label-web" {
  region      = "global"
  datacenters = ["dc1"]
  namespace   = "default"
  node_pool   = "home"
  type        = "service"

  group "web" {
    count = 1

    network {
      port "http" {
        static       = 4567
        to           = 4567
        host_network = "tailscale"
      }
    }

    service {
      name     = "print-label-web"
      port     = "http"
      provider = "nomad"

      check {
        type     = "http"
        path     = "/health"
        interval = "15s"
        timeout  = "3s"
      }
    }

    task "server" {
      driver = "docker"

      config {
        image = "ghcr.io/nateberkopec/print-label-web:latest"
        ports = ["http"]
      }

      env {
        PRINTER_IP         = "192.168.1.86"
        PRINTER_PORT       = "9100"
        DEFAULT_TAPE_WIDTH = "12"
      }

      resources {
        cpu    = 300
        memory = 256
      }
    }
  }
}
