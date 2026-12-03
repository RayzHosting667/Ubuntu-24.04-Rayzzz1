# RayzHost — Ubuntu 24.04 SSH

Ubuntu 24.04 with OpenSSH, Node.js LTS, npm, PM2 and a small HTTP health endpoint for Railway.

Telegram: [@RayzGembel](https://t.me/RayzGembel)

## Features

- Fixed Linux hostname: `Rayzvps-nat`.
- SSH access through Railway TCP Proxy (container listens on port `22`).
- HTTP health endpoint at `/health` (container listens on Railway's `PORT`, default `8080`).
- Node.js LTS, npm and PM2.
- `/root/bots` directory for bot projects.
- Automatically generated passwords use the format `ByRayz-` plus 24 random hexadecimal characters.
- Root password is generated automatically if `ROOT_PASSWORD` is left empty.
- If `SSH_USERNAME` is configured, it uses exactly the same password as root.
- SSH host keys are generated when the container starts.

## Railway variables

| Variable | Required | Description |
|---|---:|---|
| `ROOT_PASSWORD` | No | Optional root SSH password. Leave empty for an automatically generated `ByRayz-...` password. |
| `SSH_USERNAME` | No | Optional secondary user; must not be `root`. |
| `AUTHORIZED_KEYS` | No | Optional root SSH public key(s), one per line. |

Generated passwords are printed in the Railway deployment logs. Treat those logs as secrets: do not share them publicly. If you provide passwords through Railway Variables, the values are not printed by the startup script.

The generated credentials are saved in `/root/bots/.rayzhost-credentials` with root-only permissions. Add a Railway Volume mounted at `/root/bots` to preserve them across replacement deployments. Without that volume, a newly created container may generate new passwords.

For better account security, use a strong unique password or SSH public-key authentication where possible. Never share private keys.

## Deploy on Railway

1. Create a Railway project from this GitHub repository: `iyanmmk/Ubuntu-24.04-Rayz`.
2. Optionally set `ROOT_PASSWORD` in the service Variables. Leave it empty for automatic generation.
3. Optionally set `SSH_USERNAME` to create a secondary SSH account. It shares the root password automatically.
4. Add a Railway Volume mounted at `/root/bots` if you want generated credentials and bot files to persist.
5. Confirm the service builds with the repository's `Dockerfile`.
6. In Settings → Networking, create a TCP Proxy for **container port 22**.
7. Use the TCP proxy hostname and assigned public port when connecting with SSH.
8. If you also want the HTTP health endpoint publicly reachable, generate an HTTP domain. The health endpoint is `/health` and listens on Railway's `PORT`.

SSH connection format:

```bash
ssh root@TCP_PROXY_HOST -p TCP_PROXY_PORT
```

Replace `TCP_PROXY_HOST` and `TCP_PROXY_PORT` with the values Railway displays. The public TCP port is not necessarily `22`.

## Persistent bot files

Railway container filesystems are ephemeral. To keep bot files and generated credentials between replacement deployments, add a Railway Volume and mount it at:

```text
/root/bots
```

Only files stored under the mounted path are covered by that volume.

## Run a bot after connecting

```bash
mkdir -p /root/bots/my-bot
cd /root/bots/my-bot
# Upload or download your bot project here
npm install
pm2 start npm --name my-bot -- start
pm2 logs my-bot
```

PM2 process metadata outside the mounted `/root/bots` directory may not persist after a replacement deployment. Start the bot again after redeployment if needed.

## Files

- `Dockerfile` — Ubuntu image and required packages.
- `entrypoint.sh` — configures credentials, sets the fixed hostname, and starts HTTP health and SSH.
- `health-server.js` — Railway HTTP health endpoint.
- `rayz-welcome.sh` — interactive SSH login banner.
- `railway.json` — Railway build and deployment settings.
- `railway-template.json` — template metadata and service variables.

## License

MIT — RayzHost.
