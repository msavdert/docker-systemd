FROM amazonlinux:2023

LABEL maintainer="Melih Savdert"

ENV container=docker

# Repositories are locked to the base image release; releasever=latest lifts that.
RUN INSTALL_PKGS='findutils initscripts iproute python3 sudo' \
    && dnf makecache \
    && dnf upgrade -y --releasever=latest \
    && dnf install -y $INSTALL_PKGS \
    && dnf clean all

RUN find /etc/systemd/system \
    /lib/systemd/system \
    -path '*.wants/*' \
    -not -name '*journald*' \
    -not -name '*systemd-tmpfiles*' \
    -not -name '*systemd-user-sessions*' \
    -print0 | xargs -0 rm -vf

ENTRYPOINT ["/usr/sbin/init"]
