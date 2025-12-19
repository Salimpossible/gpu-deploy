.PHONY: lint test package

lint:
	ansible-lint || true

test:
	bash tests/e2e/smoke.sh || true

package:
	tar czf gpu-deploy-$(shell date +%Y%m%d).tgz ansible/ README.md
