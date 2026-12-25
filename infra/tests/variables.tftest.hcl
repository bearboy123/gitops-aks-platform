mock_provider "azurerm" {}

run "reject_invalid_environment" {
  command = plan

  variables {
    environment        = "staging"
    location           = "westeurope"
    acr_name           = "gitopsaksdev123"
    kubernetes_version = "1.36"
  }

  expect_failures = [var.environment]
}
