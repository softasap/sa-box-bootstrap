[![CI](https://github.com/softasap/sa-box-bootstrap/actions/workflows/ci.yml/badge.svg)](https://github.com/softasap/sa-box-bootstrap/actions/workflows/ci.yml)
[![Release](https://github.com/softasap/sa-box-bootstrap/actions/workflows/release.yml/badge.svg)](https://github.com/softasap/sa-box-bootstrap/actions/workflows/release.yml)

sa_box_bootstrap
================

Role to perform basic securing of a fresh instance for further automated deploy:
deploy user with your ssh keys, sshd key-only hardening, firewall, fail2ban, monit.

Supported platforms
-------------------

* Ubuntu 22.04 (jammy), 24.04 (noble)
* Debian 12 (bookworm), 13 (trixie)
* Alpine 3.19 (appliance-style bootstrap: user/keys/sshd hardening; no firewall)

Requires ansible >= 2.18.

Firewall follows the platform: `ufw` on the Debian family, `firewalld` on RedHat, none on Alpine.

Example of usage
----------------

Simple

```yaml

  roles:
    - {
        role: "sa_box_bootstrap",
        deploy_user: "jenkins",
        deploy_user_authorized_keys:
          - "{{playbook_dir}}/files/ssh/vyacheslav.pub",
        timezone: "Europe/Kyiv"
      }
```

Advanced (all options are optional, defaults shown in the table below)

```yaml

  roles:
    - {
        role: "sa_box_bootstrap",
        deploy_user: "jenkins",
        deploy_user_authorized_keys:
          - "{{playbook_dir}}/files/ssh/vyacheslav.pub",
        deploy_user_authorized_key_lines:
          - "ssh-ed25519 AAAAC3Nza... user@host",
        timezone: "Europe/Kyiv",

        option_copy_initial_authorized_keys: true,
        option_enforce_ssh_keys_login: true,
        option_file2ban: true,
        option_firewall: true,
        option_monit: true
      }
```

Deploy user with sudo password
------------------------------

If you do not provide `deploy_user_sudo_password`, the created deploy user is
allowed to `sudo` without a password. When you provide it, pass it **hashed**:

```yaml

  roles:
    - {
        role: "sa_box_bootstrap",
        deploy_user: "slavko",
        deploy_user_authorized_keys:
          - "~/.ssh/id_rsa.pub",
        deploy_user_sudo_password: "{{ user_sudo_pass | password_hash('sha512') }}",
        option_enforce_ssh_keys_login: true
      }
```

A sudo-password deploy user needs the password at become time — provide it via
`ansible_become_password` in your inventory or `-e`.

Usage with ansible galaxy workflow
----------------------------------

If you installed the role using the command

```
   ansible-galaxy install softasap.sa_box_bootstrap
```

the role will be available in the folder `roles/softasap.sa_box_bootstrap`.
Please adjust the path accordingly.

```yaml

     - {
         role: "softasap.sa_box_bootstrap"
       }
```

Role variables
--------------

### Options (feature switches)

| Variable | Default | Description |
|----------|---------|-------------|
| `option_create_deploy_user` | `true` | Create the `deploy_user` (group + sudoers entry). |
| `option_inject_keys` | `true` | Provision deploy user keys (`deploy_user_key`, `deploy_user_pub_key`, authorized keys). |
| `option_copy_initial_authorized_keys` | `true` | Copy the initial (root/cloud-init) `authorized_keys` to the new deploy user — your lifeline before keys are injected. |
| `option_enforce_ssh_keys_login` | `true` | Apply `sshd_config_lines` and restart sshd. Role **fails** if no authorized keys are provided — prevents locking yourself out. |
| `option_file2ban` | `true` | Install and configure fail2ban for sshd. |
| `option_firewall` | `true` | Enable the platform firewall. **Renamed from `option_ufw`** — the old name still works with a hint message. |
| `option_monit` | `true` | Install and enable monit. |
| `option_skip_deploy_sudo_password` | `false` | Force passwordless sudo even when `deploy_user_sudo_password` is set. |

### Deploy user

| Variable | Default | Description |
|----------|---------|-------------|
| `deploy_user` | undefined | Name of the deploy user to create. |
| `deploy_user_authorized_keys` | `[]` | Paths (local to the controller) of public keys to authorize. |
| `deploy_user_authorized_key_lines` | `[]` | Inline public key lines to authorize. |
| `deploy_user_key` / `deploy_user_pub_key` | undefined | Private/public key pair copied to `~/.ssh/id_rsa(.pub)` on the box. |
| `deploy_user_sudo_password` | undefined | **Hashed** sudo password. Unset → `NOPASSWD` sudoer. |
| `deploy_user_group` | `sudo` (Debian) / `wheel` (Alpine, RedHat) | Group granting sudo. |
| `deploy_deps` | `['sudo']` | Packages needed for user creation (Alpine adds `shadow` for the busybox userland). |

### System

| Variable | Default | Description |
|----------|---------|-------------|
| `hostname` | detected (`ansible_nodename`) | Hostname set in `/etc/hostname`, `/etc/hosts`, kernel. |
| `timezone` | `UTC` | System timezone. |

### SSH hardening

| Variable | Default | Description |
|----------|---------|-------------|
| `sshd_config_lines` | see `defaults/main.yml` | `lineinfile` rules applied when `option_enforce_ssh_keys_login`: `PermitRootLogin no`, `PubkeyAuthentication yes`, `KbdInteractiveAuthentication no`, `PasswordAuthentication no`, `MaxAuthTries 3`. Modern OpenSSH (9.x) compatible — legacy directives (`Protocol`, `RSAAuthentication`, `ChallengeResponseAuthentication`) were dropped, they break `sshd -t`. |

### Firewall (ufw on Debian family, firewalld on RedHat)

| Variable | Default | Description |
|----------|---------|-------------|
| `ufw_rules_default` | incoming `deny`, outgoing `allow` | Default policy. |
| `ufw_rules_allow` | `80/tcp`, `443/tcp`, `22/tcp` | Inbound allow rules. |
| `ufw_rules_allow_from_hosts` | `[]` | Inbound allow rules restricted to source addresses (e.g. `{port: 22, proto: tcp, address: "192.168.0.0/16"}`). |

### fail2ban

| Variable | Default | Description |
|----------|---------|-------------|
| `fail2ban_packages` | family-specific | `fail2ban` (+`fail2ban-systemd` on RedHat). |
| `fail2ban_action` | `ufw` (Debian) / `iptables-multiport` (Alpine) / `firewallcmd-ipset` (RedHat) | Ban action. |
| `whitelistedips` | undefined | IPs/CIDRs added to fail2ban `ignoreip` (office gateway, CI runner...). |

### monit

| Variable | Default | Description |
|----------|---------|-------------|
| `monit_version` | `default` | Install monit from the distribution repo. Pin a `.deb` version (e.g. `"5.23.0-2"`) to force the source-build fallback path. |

Local testing
-------------

* default scenario: QEMU/KVM via vagrant-libvirt — ubuntu2404 (`cloud-image/ubuntu-24.04`), debian13 (`debian/trixie64`), alpine319 (`generic/alpine319`)
* CI scenario: docker, geerlingguy images (`docker-ubuntu2404-ansible`, `docker-ubuntu2604-ansible`)
* Poetry env: `make init` (`poetry install`), then

```shell
make molecule-libvirt            # full libvirt matrix
make molecule-libvirt-converge   # libvirt, converge only
make molecule-docker             # docker CI scenario
```

(equivalent to `poetry run molecule test -s default` / `-s docker`)

Copyright and license
---------------------

Code is dual licensed under the [BSD 3 clause] (https://opensource.org/licenses/BSD-3-Clause) and the [MIT License] (http://opensource.org/licenses/MIT). Choose the one that suits you best.

Reach us:

Subscribe for roles updates at [FB] (https://www.facebook.com/SoftAsap/)

Join gitter discussion channel at [Gitter](https://gitter.im/softasap)

Discover other roles at  http://www.softasap.com/roles/registry_generated.html

visit our blog at http://www.softasap.com/blog/archive.html
