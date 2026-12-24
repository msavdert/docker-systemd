FROM opensuse/tumbleweed:latest

LABEL maintainer="Melih Savdert"

ENV container=docker

# Tumbleweed is a rolling release: dup is its supported update path.
# hadolint ignore=DL3035
RUN INSTALL_PKGS='findutils iproute2 python3 sudo systemd' \
    && zypper refresh \
    && zypper dup -y \
    && zypper install -y $INSTALL_PKGS \
    && zypper clean

RUN find /etc/systemd/system \
    /lib/systemd/system \
    -path '*.wants/*' \
    -not -name '*journald*' \
    -not -name '*systemd-tmpfiles*' \
    -not -name '*systemd-user-sessions*' \
    -print0 | xargs -0 rm -vf

ENTRYPOINT ["/usr/sbin/init"]
