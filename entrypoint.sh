
#!/bin/bash
# RayzHost entrypoint
set -u

echo "[RayzHost] booting..."

# Generate shared password
if [ -z "${ROOT_PASSWORD:-}" ]; then
  RANDOM_PART="$(head -c 64 /dev/urandom | tr -dc 'A-Za-z0-9' | head -c 10)"
  ROOT_PASSWORD="ByRayz-${RANDOM_PART}"
fi

echo "root:${ROOT_PASSWORD}" | chpasswd
echo "[RayzHost] root password applied"

# Fixed hostname
echo "Rayzvps-nat" > /etc/hostname
hostname Rayzvps-nat 2>/dev/null || true

# Secondary SSH user — same password as root
if [ -n "${SSH_USERNAME:-}" ] && [ "${SSH_USERNAME}" != "root" ]; then
  if ! id "${SSH_USERNAME}" &>/dev/null; then
    useradd -m -s /bin/bash "${SSH_USERNAME}"
  fi

  echo "${SSH_USERNAME}:${ROOT_PASSWORD}" | chpasswd
  usermod -aG sudo "${SSH_USERNAME}" 2>/dev/null || true
  echo "[RayzHost] secondary user ready"
fi

# SSH public keys
if [ -n "${AUTHORIZED_KEYS:-}" ]; then
  mkdir -p /root/.ssh
  printf '%s\n' "${AUTHORIZED_KEYS}" > /root/.ssh/authorized_keys
  chmod 700 /root/.ssh
  chmod 600 /root/.ssh/authorized_keys
fi

mkdir -p /root/bots /run/sshd
ssh-keygen -A 2>/dev/null || true

# Save credentials
umask 077
printf 'ROOT_PASSWORD=%s\n' "$ROOT_PASSWORD" > /root/bots/.rayzhost-credentials

# Display password in deployment logs
echo "======================================"
echo "[RayzHost] SSH CREDENTIALS"
echo "Hostname : Rayzvps-nat"
echo "Username : root"
echo "Password : ${ROOT_PASSWORD}"
echo "======================================"

node /usr/local/bin/health-server.js &

echo "[RayzHost] starting SSH..."
while true; do
  /usr/sbin/sshd -D -e || true
  echo "[RayzHost] SSH restarting..."
  sleep 2
done
