### Getting current my ip to be the default ssh to ec2 instance
data "http" "getmyip" {
  url = "https://ipv4.icanhazip.com"
}

### AWS resources
resource "aws_resourcegroups_group" "vpn_group" {
  name = join("-", [
    "ec2vpn",
    var.standard_ec2vpn_tag_bundle.Environment,
    var.standard_ec2vpn_tag_bundle.Tier
  ])

  resource_query {
    type = "TAG_FILTERS_1_0"

    query = jsonencode({
      ResourceTypeFilters = [
        "AWS::AllSupported"
      ]
      TagFilters = [
        for key, value in var.standard_ec2vpn_tag_bundle : {
          Key    = key
          Values = [value]
        }
      ]
    })
  }
}

# create a /27 subnet within the VPC and output it's range
resource "aws_subnet" "vpn-sub" {
  vpc_id     = var.vpc_id
  cidr_block = cidrsubnet(var.vpc_cidr, 11, 0) # assuming generic /16 vpc
  tags       = var.standard_ec2vpn_tag_bundle

}

# create security group with the ruleset for it
resource "aws_security_group" "vpn_instance_ruleset" {
  name        = "vpn_instance_ruleset"
  description = "allows wireguard and ssh from my current ip only"

  vpc_id = var.vpc_id

  tags = var.standard_ec2vpn_tag_bundle
}

resource "aws_vpc_security_group_ingress_rule" "allow_wireguard" {
  security_group_id = aws_security_group.vpn_instance_ruleset.id
  ip_protocol       = "udp"
  cidr_ipv4         = "0.0.0.0/0"
  from_port         = 51820
  to_port           = 51820
}

resource "aws_vpc_security_group_ingress_rule" "allow_myip_ssh" {
  security_group_id = aws_security_group.vpn_instance_ruleset.id
  ip_protocol       = "tcp"
  cidr_ipv4         = join("", [chomp(data.http.getmyip.response_body), "/32"])
  from_port         = 22
  to_port           = 22
}

resource "aws_vpc_security_group_egress_rule" "allow_egress_ipv4" {
  security_group_id = aws_security_group.vpn_instance_ruleset.id
  cidr_ipv4         = "0.0.0.0/0"
  ip_protocol       = "-1" # all protocols allowed to go out
}

# creating Elastic IP for the peers to access 
resource "aws_eip" "vpn_eip" {
  domain = "vpc"
  tags   = var.standard_ec2vpn_tag_bundle
}


# creating a route table for the internet gateway specified which would
# make a public subnet
resource "aws_route_table" "vpn_public_rt" {
  vpc_id = var.vpc_id

  route {
    cidr_block = "0.0.0.0/0"
    gateway_id = var.igw_id
  }

  tags = var.standard_ec2vpn_tag_bundle
}

# bind route table with the vpn subnet
resource "aws_route_table_association" "vpn_public_subnet" {
  subnet_id      = aws_subnet.vpn-sub.id
  route_table_id = aws_route_table.vpn_public_rt.id
}

# getting public key to add into the known_hosts for me to be able to ssh into the thing
data "aws_ssm_parameter" "ec2pubkey_parameter" {
  name = "ec2pubkey"
}

resource "aws_instance" "vpn_ec2_intance" {
  ami           = "ami-0b75f821522bcff85" # Debian 13 AMI
  instance_type = "t3.micro"              # we'll see if it will be actually able to handle this thing

  associate_public_ip_address = false # we'll connect EIP

  # apparently you can attach stuff directly to the ec2 in tf
  subnet_id              = aws_subnet.vpn-sub.id
  vpc_security_group_ids = [aws_security_group.vpn_instance_ruleset.id]

  # cloud init config from the separate file with injection of the public key i'm pulling
  user_data = templatefile("${path.module}/cloud-init.yaml.tftpl", {
    ec2pubkey = data.aws_ssm_parameter.ec2pubkey_parameter.value
  })
  user_data_replace_on_change = false

  tags = var.standard_ec2vpn_tag_bundle
}

# so you can use separate resource to glue EIP directly to EC2
resource "aws_eip_association" "vpn_ec2_attachement" {
  instance_id   = aws_instance.vpn_ec2_intance.id
  allocation_id = aws_eip.vpn_eip.id
}
