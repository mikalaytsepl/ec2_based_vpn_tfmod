# show what is going to be the CIDR block 
output "vpn_cidr_block" {
  description = "CIDR block for the vpn subnet is"
  value       = aws_subnet.vpn-sub.cidr_block
}

output "myip" {
  description = "Default management ip allowed on ec2 is"
  value       = chomp(data.http.getmyip.response_body)
}

output "instanceip" {
  description = "ip of the ec2 instance created"
  value = aws_eip.vpn_eip.address
}