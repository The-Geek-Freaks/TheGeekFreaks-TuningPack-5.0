# Each lifecycle starts with a separate throw-away system, never the CI host's APT state.
ARG base=24.04
FROM ubuntu:${base}
ENV DEBIAN_FRONTEND=noninteractive LC_ALL=C
RUN set -eu; \
    case "$(dpkg --print-architecture)" in amd64) mirror=http://archive.ubuntu.com/ubuntu;; arm64) mirror=http://ports.ubuntu.com/ubuntu-ports;; *) exit 2;; esac; \
    . /etc/os-release; \
    mkdir -p /old /new /old/lists/partial /new/lists/partial; \
    printf 'deb %s %s main universe\ndeb %s %s-updates main universe\n' "$mirror" "$VERSION_CODENAME" "$mirror" "$VERSION_CODENAME" >/old/sources.list; \
    printf 'deb %s resolute main universe\ndeb %s resolute-updates main universe\n' "$mirror" "$mirror" >/new/sources.list; \
    for source in old new; do \
      printf 'Dir::Etc::sourcelist "/%s/sources.list";\nDir::Etc::sourceparts "-";\nDir::State::lists "/%s/lists";\nAcquire::Retries "3";\n' "$source" "$source" >"/$source/apt.conf"; \
      APT_CONFIG="/$source/apt.conf" apt-get -q update; \
    done
COPY guest.test /guest.test
COPY apt-case.sh /apt-case.sh
ENTRYPOINT ["/bin/bash","/apt-case.sh"]
