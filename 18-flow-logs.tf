# ---- VPC flow logs: a record of who talked to whom on the network ----

# 1. The logbook: where the records are kept, for 14 days
resource "aws_cloudwatch_log_group" "vpc_flow_logs" {
  name              = "/vpc/${var.vpc_name}/flow-logs"
  retention_in_days = 14
}

# 2. The permission: lets the flow logs service write in that logbook
resource "aws_iam_role" "vpc_flow_logs" {
  name = "${var.cluster_name}-vpc-flow-logs"

  assume_role_policy = jsonencode({
    Version = "2012-10-17"
    Statement = [{
      Effect    = "Allow"
      Principal = { Service = "vpc-flow-logs.amazonaws.com" }
      Action    = "sts:AssumeRole"
    }]
  })
}

resource "aws_iam_role_policy" "vpc_flow_logs" {
  name = "write-vpc-flow-logs"
  role = aws_iam_role.vpc_flow_logs.id

  policy = jsonencode({
    Version = "2012-10-17"
    Statement = [{
      Effect = "Allow"
      Action = [
        "logs:CreateLogStream",
        "logs:PutLogEvents",
        "logs:DescribeLogGroups",
        "logs:DescribeLogStreams",
      ]
      Resource = "${aws_cloudwatch_log_group.vpc_flow_logs.arn}:*"
    }]
  })
}

# 3. The guard: watches the whole VPC and writes down all traffic
resource "aws_flow_log" "vpc" {
  vpc_id          = aws_vpc.vpc.id
  traffic_type    = "ALL"
  log_destination = aws_cloudwatch_log_group.vpc_flow_logs.arn
  iam_role_arn    = aws_iam_role.vpc_flow_logs.arn

  tags = {
    Name = "${var.vpc_name}-flow-logs"
  }

  depends_on = [aws_iam_role_policy.vpc_flow_logs]
}

# 4. The counter: counts every blocked connection in the logbook
resource "aws_cloudwatch_log_metric_filter" "vpc_rejected" {
  name           = "vpc-rejected-connections"
  log_group_name = aws_cloudwatch_log_group.vpc_flow_logs.name
  pattern        = "[version, account, eni, source, destination, srcport, destport, protocol, packets, bytes, windowstart, windowend, action=\"REJECT\", status]"

  metric_transformation {
    name          = "RejectedConnections"
    namespace     = "CartForge/VPC"
    value         = "1"
    default_value = "0"
  }
}

# 5. The alarm: turns red in CloudWatch when too many are blocked in 10 minutes
resource "aws_cloudwatch_metric_alarm" "vpc_rejected" {
  alarm_name          = "${var.vpc_name}-many-rejected-connections"
  alarm_description   = "More than 500 blocked connections in 10 minutes"
  namespace           = "CartForge/VPC"
  metric_name         = "RejectedConnections"
  statistic           = "Sum"
  period              = 600
  evaluation_periods  = 1
  threshold           = 500
  comparison_operator = "GreaterThanThreshold"
  treat_missing_data  = "notBreaching"
}
