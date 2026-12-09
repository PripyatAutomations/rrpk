.DEFAULT_GOAL := help
.PHONY: help audit-duplication test-audit-duplication
help:
	@printf '%s\n' 'Use ./toolkit.sh build for package builds.' 'make audit-duplication: report cross-repository source duplication' 'make test-audit-duplication: test the audit against temporary repositories'
audit-duplication:
	perl tools/audit-duplication.pl
test-audit-duplication:
	bash tests/test-audit-duplication.sh
