import os

import testinfra.utils.ansible_runner

testinfra_hosts = testinfra.utils.ansible_runner.AnsibleRunner(
    os.environ['MOLECULE_INVENTORY_FILE']).get_hosts('all')


def test_hosts_file(host):
    f = host.file('/etc/hosts')

    assert f.exists
    assert f.user == 'root'
    assert f.group == 'root'


def test_deploy_user(host):
    user = host.user("ubuntu")

    assert user.exists
    assert "sudo" in user.groups or "wheel" in user.groups


def test_sshd_running(host):
    service = host.service("ssh") if host.system_info.distribution != "alpine" else host.service("sshd")

    assert service.is_running


def test_core_packages(host):
    dist = host.system_info.distribution
    packages = ["sudo", "monit", "fail2ban"]
    if dist == "alpine":
        packages.append("shadow")
    else:
        packages.append("ufw")

    for pkg in packages:
        assert host.package(pkg).is_installed


def test_monit_running(host):
    if host.system_info.distribution == "alpine":
        cmd = host.run("rc-service monit status")
        assert "started" in cmd.stdout
    else:
        cmd = host.run("systemctl is-active monit")
        assert "active" in cmd.stdout
