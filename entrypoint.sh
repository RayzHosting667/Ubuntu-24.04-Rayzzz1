#!/bin/bash
# RayzHost entrypoint — fixed hostname, SSH + HTTP health
set -Eeuo pipefail
umask 077

log() {
  printf '[RayzHost] %s\n' "$*" >&2
}

CREDENTIAL_FILE="/root/bots/.rayzhost-credentials"
mkdir -p /root/bots
touch "$CREDENTIAL_FILE"
chmod 600 "$CREDENTIAL_FILE"

read_saved_credential() {
  local key="$1"
  awk -F= -v wanted="$key" '$1 == wanted { sub(/^[^=]*=/, ""); value=$0 } END { if (value != "") print value }' "$CREDENTIAL_FILE"
}

save_credential() {
  local key="$1"
  local value="$2"
  local tmp
  tmp="$(mktemp)"
  if [[ -f "$CREDENTIAL_FILE" ]]; then
    grep -v "^${key}=" "$CREDENTIAL_FILE" > "$tmp" || true
  fi
  printf '%s=%s\n' "$key" "$value" >> "$tmp"
  install -m 600 "$tmp" "$CREDENTIAL_FILE"
  rm -f "$tmp"
}

generate_password() {
  # "ByRayz-" plus 24 random hexadecimal characters.
  printf 'ByRayz-%s' "$(od -An -N12 -tx1 /dev/urandom | tr -d ' \n')"
}

resolve_password() {
  local env_value="$1"
  local key="$2"
  local label="$3"
  local value generated="no"

  if [[ -n "$env_value" ]]; then
    value="$env_value"
  else
    value="$(read_saved_credential "$key")"
    if [[ -z "$value" ]]; then
      value="$(generate_password)"
      save_credential "$key" "$value"
      generated="yes"
    fi
  fi

  if [[ "$value" == *$'\n'* || "$value" == *:* ]]; then
    log "ERROR: ${label} must not contain a newline or colon."
    exit 1
  fi

  if [[ "$generated" == "yes" ]]; then
    log "Generated ${label}: ${value}"
  elif [[ -z "$env_value" ]]; then
    log "Loaded saved ${label} from ${CREDENTIAL_FILE}."
  else
    log "${label} supplied through Railway Variables."
  fi

  printf '%s' "$value"
}

log "Starting container..."

# Generate ROOT_PASSWORD automatically when it is not supplied.
ROOT_PASSWORD="$(resolve_password "${ROOT_PASSWORD:-}" "ROOT_PASSWORD" "ROOT_PASSWORD")"
printf 'root:%s\n' "$ROOT_PASSWORD" | chpasswd
log "Root password configured."

# Fixed hostname requested for RayzHost NAT VPS.
CONTAINER_HOSTNAME="Rayzvps-nat"
printf '%s\n' "$CONTAINER_HOSTNAME" > /etc/hostname
hostname "$CONTAINER_HOSTNAME"
log "Hostname: ${CONTAINER_HOSTNAME}"

# Optional secondary SSH user. Its password is generated if omitted.
if [[ -n "${SSH_USERNAME:-}" ]]; then

  if [[ "$SSH_USERNAME" == "root" || ! "$SSH_USERNAME" =~ ^[a-z_][a-z0-9_-]*[$]?$ ]]; then
    log "ERROR: SSH_USERNAME is invalid or reserved."
    exit 1
  fi

  SECONDARY_PASSWORD="$ROOT_PASSWORD"

  if ! id "$SSH_USERNAME" >/dev/null 2>&1; then
    useradd -m -s /bin/bash "$SSH_USERNAME"
  fi

  printf '%s:%s\n' "$SSH_USERNAME" "$SECONDARY_PASSWORD" | chpasswd
  unset SECONDARY_PASSWORD
  usermod -aG sudo "$SSH_USERNAME"
  printf '%s ALL=(ALL) NOPASSWD:ALL\n' "$SSH_USERNAME" > "/etc/sudoers.d/$SSH_USERNAME"
  chmod 440 "/etc/sudoers.d/$SSH_USERNAME"
  log "Secondary user configured: $SSH_USERNAME"
fi
unset ROOT_PASSWORD

if [[ -n "${AUTHORIZED_KEYS:-}" ]]; then
  install -d -m 700 /root/.ssh
  printf '%s\n' "$AUTHORIZED_KEYS" > /root/.ssh/authorized_keys
  chmod 600 /root/.ssh/authorized_keys
  log "Root authorized keys configured."
fi

mkdir -p /root/bots /run/sshd
ssh-keygen -A
/usr/sbin/sshd -t

node /usr/local/bin/health-server.js &
HEALTH_PID=$!

cleanup() {
  log "Stopping services..."
  kill "$HEALTH_PID" 2>/dev/null || true
}
trap cleanup EXIT INT TERM

log "HTTP health server started on port ${PORT:-8080}."
log "Starting SSH server on internal port 22."

while true; do
  /usr/sbin/sshd -D -e &
  SSH_PID=$!
  wait "$SSH_PID" || true
  log "SSH server stopped; restarting in 2 seconds."
  sleep 2
done
