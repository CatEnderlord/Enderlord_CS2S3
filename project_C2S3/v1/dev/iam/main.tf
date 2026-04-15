resource "aws_iam_instance_profile" "fck_nat_profile" {
  name = "dev-fck-nat-profile"
  role = aws_iam_role.fck_nat_role.name
}

resource "aws_iam_instance_profile" "monitoring_profile" {
  name = "dev-monitoring-profile"
  role = aws_iam_role.monitoring_role.name
}

resource "aws_iam_instance_profile" "runner_profile" {
  name = "dev-runner-profile"
  role = aws_iam_role.runner_role.name
}

resource "aws_iam_role" "ecs_task_execution_role" {
  name               = "dev-ecs-task-execution-role"
  assume_role_policy = jsonencode({ "Statement" : [{ "Action" : "sts:AssumeRole", "Effect" : "Allow", "Principal" : { "Service" : "ecs-tasks.amazonaws.com" } }], "Version" : "2012-10-17" })
}

resource "aws_iam_role" "ecs_task_role" {
  name               = "dev-ecs-task-role"
  assume_role_policy = jsonencode({ "Statement" : [{ "Action" : "sts:AssumeRole", "Effect" : "Allow", "Principal" : { "Service" : "ecs-tasks.amazonaws.com" } }], "Version" : "2012-10-17" })
}

resource "aws_iam_role" "fck_nat_role" {
  name               = "dev-fck-nat-role"
  assume_role_policy = jsonencode({ "Statement" : [{ "Action" : "sts:AssumeRole", "Effect" : "Allow", "Principal" : { "Service" : "ec2.amazonaws.com" } }], "Version" : "2012-10-17" })
}

resource "aws_iam_role" "lambda_role" {
  name               = "dev-lambda-role"
  assume_role_policy = jsonencode({ "Statement" : [{ "Action" : "sts:AssumeRole", "Effect" : "Allow", "Principal" : { "Service" : "lambda.amazonaws.com" } }], "Version" : "2012-10-17" })
}

resource "aws_iam_role" "monitoring_role" {
  name               = "dev-monitoring-role"
  assume_role_policy = jsonencode({ "Statement" : [{ "Action" : "sts:AssumeRole", "Effect" : "Allow", "Principal" : { "Service" : "ec2.amazonaws.com" } }], "Version" : "2012-10-17" })
}

resource "aws_iam_role" "runner_role" {
  name               = "dev-runner-role"
  assume_role_policy = jsonencode({ "Statement" : [{ "Action" : "sts:AssumeRole", "Effect" : "Allow", "Principal" : { "Service" : "ec2.amazonaws.com" } }], "Version" : "2012-10-17" })
}

resource "aws_iam_role_policy" "ecs_task_execution_policy" {
  name   = "dev-ecs-task-execution-policy"
  role   = aws_iam_role.ecs_task_execution_role.id
  policy = jsonencode({ "Version" : "2012-10-17", "Statement" : [{ "Action" : ["ecr:GetAuthorizationToken", "ecr:BatchGetImage", "ecr:GetDownloadUrlForLayer", "ecr:DescribeRepositories", "ecr:ListImages"], "Effect" : "Allow", "Resource" : "*" }, { "Action" : ["logs:CreateLogGroup", "logs:CreateLogStream", "logs:PutLogEvents"], "Effect" : "Allow", "Resource" : "arn:aws:logs:*:*:*" }, { "Action" : ["secretsmanager:GetSecretValue", "secretsmanager:DescribeSecret"], "Effect" : "Allow", "Resource" : "*" }] })
}

resource "aws_iam_role_policy" "ecs_task_policy" {
  name   = "dev-ecs-task-policy"
  role   = aws_iam_role.ecs_task_role.id
  policy = jsonencode({ "Version" : "2012-10-17", "Statement" : [{ "Action" : ["sqs:SendMessage", "sqs:ReceiveMessage", "sqs:DeleteMessage", "sqs:GetQueueAttributes", "sqs:GetQueueUrl"], "Effect" : "Allow", "Resource" : "*" }, { "Action" : ["sns:Publish", "sns:Subscribe"], "Effect" : "Allow", "Resource" : "*" }, { "Action" : ["logs:CreateLogGroup", "logs:CreateLogStream", "logs:PutLogEvents"], "Effect" : "Allow", "Resource" : "*" }, { "Action" : ["lambda:InvokeFunction"], "Effect" : "Allow", "Resource" : "arn:aws:lambda:*:*:function:*-soar-block-ip-action" }] })
}

resource "aws_iam_role_policy" "fck_nat_policy" {
  name   = "dev-fck-nat-policy"
  role   = aws_iam_role.fck_nat_role.id
  policy = jsonencode({ "Version" : "2012-10-17", "Statement" : [{ "Action" : ["ec2:AssignPrivateIpAddresses", "ec2:UnassignPrivateIpAddresses"], "Effect" : "Allow", "Resource" : "*" }] })
}

resource "aws_iam_role_policy" "lambda_policy" {
  name   = "dev-lambda-policy"
  role   = aws_iam_role.lambda_role.id
  policy = jsonencode({ "Version" : "2012-10-17", "Statement" : [{ "Action" : ["ec2:DescribeNetworkInterfaces", "ec2:DescribeNetworkAcls", "ec2:CreateNetworkAclEntry", "ec2:DeleteNetworkAclEntry", "ec2:DescribeSubnets"], "Effect" : "Allow", "Resource" : "*" }, { "Action" : ["sqs:ReceiveMessage", "sqs:DeleteMessage", "sqs:GetQueueAttributes", "sqs:ChangeMessageVisibility"], "Effect" : "Allow", "Resource" : "*" }, { "Action" : ["sns:Publish"], "Effect" : "Allow", "Resource" : "*" }, { "Action" : ["secretsmanager:GetSecretValue"], "Effect" : "Allow", "Resource" : "*" }, { "Action" : ["kms:Decrypt", "kms:DescribeKey"], "Effect" : "Allow", "Resource" : "*" }] })
}

resource "aws_iam_role_policy" "monitoring_policy" {
  name   = "dev-monitoring-policy"
  role   = aws_iam_role.monitoring_role.id
  policy = jsonencode({ "Version" : "2012-10-17", "Statement" : [{ "Action" : ["cloudwatch:ListMetrics", "cloudwatch:GetMetricData", "cloudwatch:GetMetricStatistics", "ec2:DescribeTags", "ec2:DescribeInstances", "ec2:DescribeRegions", "logs:CreateLogGroup", "logs:CreateLogStream", "logs:PutLogEvents", "logs:DescribeLogStreams", "logs:DescribeLogGroups", "logs:GetLogEvents", "logs:FilterLogEvents", "logs:StartQuery", "logs:StopQuery", "logs:DescribeQueries", "logs:GetQueryResults", "oam:ListSinks", "oam:ListAttachedLinks", "sts:AssumeRole"], "Effect" : "Allow", "Resource" : "*" }] })
}

resource "aws_iam_role_policy" "runner_policy" {
  name   = "dev-runner-policy"
  role   = aws_iam_role.runner_role.id
  policy = jsonencode({ "Version" : "2012-10-17", "Statement" : [{ "Action" : ["ec2:*", "ecs:*", "lambda:*", "rds:*", "s3:*", "ecr:*", "secretsmanager:*", "dynamodb:*", "sns:*", "sqs:*", "route53:*"], "Effect" : "Allow", "Resource" : "*" }] })
}

resource "aws_iam_role_policy_attachment" "ecs_task_execution_role_policy" {
  role       = aws_iam_role.ecs_task_execution_role.name
  policy_arn = "arn:aws:iam::aws:policy/service-role/AmazonECSTaskExecutionRolePolicy"
}

resource "aws_iam_role_policy_attachment" "lambda_basic_execution" {
  role       = aws_iam_role.lambda_role.name
  policy_arn = "arn:aws:iam::aws:policy/service-role/AWSLambdaBasicExecutionRole"
}

resource "aws_iam_role_policy_attachment" "lambda_vpc_execution" {
  role       = aws_iam_role.lambda_role.name
  policy_arn = "arn:aws:iam::aws:policy/service-role/AWSLambdaVPCAccessExecutionRole"
}

resource "aws_iam_role_policy_attachment" "ssm_monitoring" {
  role       = aws_iam_role.monitoring_role.name
  policy_arn = "arn:aws:iam::aws:policy/AmazonSSMManagedInstanceCore"
}

