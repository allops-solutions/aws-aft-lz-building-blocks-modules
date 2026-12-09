variable "tags" {
  description = "Tags to apply to taggable VPC Flow Logs enforcement resources."
  type        = map(string)
  default     = {}
}

variable "traffic_type" {
  description = "Traffic type required by the Config rule and used when remediating VPCs."
  type        = string
  default     = "ALL"

  validation {
    condition     = contains(["ALL", "ACCEPT", "REJECT"], var.traffic_type)
    error_message = "traffic_type must be one of ALL, ACCEPT, or REJECT."
  }
}
