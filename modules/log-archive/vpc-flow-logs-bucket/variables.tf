variable "retention_days" {
  description = "Number of days to retain VPC Flow Log objects before expiration."
  type        = number

  validation {
    condition     = var.retention_days > 0 && floor(var.retention_days) == var.retention_days
    error_message = "retention_days must be a positive whole number."
  }
}

variable "tags" {
  description = "Tags to apply to the central VPC Flow Logs bucket."
  type        = map(string)
  default     = {}
}
