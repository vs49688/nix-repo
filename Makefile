.PHONY: all
all:

ALL_SOPS_FILES=$(wildcard hosts/*/secrets.yaml) hosts/cadance/lldap_server_key

.PHONY: update-sops-keys
update-sops-keys: .sops.yaml ${ALL_SOPS_FILES}
	sops updatekeys -y ${ALL_SOPS_FILES}
	git add $^
