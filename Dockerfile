# ============================================================
# RayzHost — Ubuntu SSH for Railway
# Ubuntu 24.04 + OpenSSH + Node.js LTS + PM2 + HTTP health
# Telegram: https://t.me/RayzGembel
# ============================================================

FROM ubuntu:24.04

ENV DEBIAN_FRONTEND=noninteractive \
    LANG=en_US.UTF-8 \
    LC_ALL=en_US.UTF-8 \
    TERM=xterm-256color \
    PORT=8080

RUN userdel -r ubuntu 2>/dev/null || true

RUN sed -i 's/^Components: .*/Components: main restricted universe multiverse/' /etc/apt/sources.list.d/ubuntu.sources 2>/dev/null || true \
    && printf 'Acquire::Retries "5";\nAcquire::http::Timeout "30";\nAcquire::https::Timeout "30";\n' > /etc/apt/apt.conf.d/80-retries

RUN set -eux; \
    apt-get update -y; \
    apt-get install -y --no-install-recommends \
      ca-certificates curl wget gnupg locales \
      openssh-server sudo \
      git vim nano unzip \
      net-tools iputils-ping \
      htop tmux; \
    apt-get clean; \
    rm -rf /var/lib/apt/lists/* /tmp/* /var/tmp/*

# Configure SSH. Host keys are generated at container startup,
# so each running instance gets its own host identity.
RUN mkdir -p /run/sshd /root/.ssh /root/bots /etc/ssh/sshd_config.d \
    && chmod 755 /run/sshd \
    && chmod 700 /root/.ssh \
    && printf '%s\n' \
      'PermitRootLogin yes' \
      'PasswordAuthentication yes' \
      'PubkeyAuthentication yes' \
      'KbdInteractiveAuthentication no' \
      'UsePAM yes' \
      > /etc/ssh/sshd_config.d/00-rayzhost.conf \
    && locale-gen en_US.UTF-8

RUN set -eux; \
    curl -fsSL https://deb.nodesource.com/setup_lts.x | bash -; \
    apt-get install -y --no-install-recommends nodejs; \
    npm install -g pm2; \
    apt-get clean; \
    rm -rf /var/lib/apt/lists/* /tmp/* /var/tmp/*; \
    node -v && npm -v && pm2 -v

COPY health-server.js /usr/local/bin/health-server.js
COPY rayz-welcome.sh /etc/profile.d/rayz-welcome.sh
COPY entrypoint.sh /usr/local/bin/entrypoint.sh

RUN chmod 644 /etc/profile.d/rayz-welcome.sh \
    && chmod 755 /usr/local/bin/entrypoint.sh \
    && chmod 644 /usr/local/bin/health-server.js

EXPOSE 22 8080

CMD ["/usr/local/bin/entrypoint.sh"]
