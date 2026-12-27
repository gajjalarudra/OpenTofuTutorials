terraform {
  backend "s3" {
    bucket       = "devops-open-tofu-state"
    key          = "terraform.tfstate"
    region       = "ap-south-1"
    encrypt      = true
    use_lockfile = true
  }
}