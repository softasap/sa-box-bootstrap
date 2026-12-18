init:
	poetry install

vagrant-login:
	poetry run molecule login -s default

# Default libvirt-backed test (KVM/QEMU). Requires vagrant + vagrant-libvirt.
molecule-libvirt:
	MOLECULE_TEST_ROLE=$(notdir $(CURDIR)) poetry run molecule test -s default

molecule-libvirt-converge:
	MOLECULE_TEST_ROLE=$(notdir $(CURDIR)) poetry run molecule converge -s default

molecule-docker:
	ansible-galaxy collection install community.docker
	MOLECULE_TEST_ROLE=$(notdir $(CURDIR)) poetry run molecule test -s docker

# GitHub owner/repo slug. The GitHub repository uses a dashed name
# (softasap/sa-box-bootstrap) while the Ansible role / local directory use
# underscores (sa_box_bootstrap); derive the real slug from the git origin so
# the gh CLI and the secret/workflow API calls target the correct repository.
# `$$` escapes the shell `$` for Make; `%` is the sed delimiter (the ERE
# pattern uses `|` for alternation; `#` is avoided as Make treats it as a comment).
GITHUB_REPO := $(shell git remote get-url origin | sed -E 's%(git@github.com:|https://github.com/)%%; s%\.git$$%%')

# Galaxy release automation. API key lives in the pass backend and is synced
# to the GitHub repo secret GALAXY_API_KEY (used by .github/workflows/release.yml).
galaxy-secret:
	pass show psst/softasap/ansible/galaxy_api_key | gh secret set GALAXY_API_KEY -R $(GITHUB_REPO)

galaxy-secret-check:
	gh secret list -R $(GITHUB_REPO) | grep -q GALAXY_API_KEY && echo "GALAXY_API_KEY present" || (echo "GALAXY_API_KEY missing — run: make galaxy-secret"; exit 1)

# Pre-push gate: workflows disabled through inactivity never run on push.
workflows-enable:
	gh workflow enable ci.yml -R $(GITHUB_REPO) || true
	gh workflow enable release.yml -R $(GITHUB_REPO) || true
	gh workflow list -R $(GITHUB_REPO) --all

# Push-triggered workflows don't fire on enable alone — empty commit does.
ci-trigger:
	git commit --allow-empty -m "chore: trigger CI" && git push origin HEAD
