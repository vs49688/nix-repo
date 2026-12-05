.PHONY: all
all:

ALL_SOPS_FILES=hosts/morningstar/secrets.yaml

.PHONY: update-sops-keys
update-sops-keys: .sops.yaml ${ALL_SOPS_FILES}
	sops updatekeys -y ${ALL_SOPS_FILES}
	git add $^
