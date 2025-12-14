Host bastion
  HostName ${bastion_host}
  User ${bastion_user}
  IdentityFile ${bastion_key}
  IdentitiesOnly yes

%{ for ph in private_hosts ~}
Host ${ph.name}
  HostName ${ph.ip}
  User ${ph.user}
  IdentityFile ${ph.key}
  IdentitiesOnly yes
  ProxyJump bastion
%{ endfor ~}