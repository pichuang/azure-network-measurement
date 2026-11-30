# ifconfig.io

## Set deployment values

- Set `HOSTNAME` in [`.env`](.env) to your own service hostname if needed.
- `HOST_PORT` defaults to `80`. Choose a different host port if SmokePing or another service already uses port 80.

## Start ifconfig.io

On a host with Docker Compose, run these commands from the repository root to publish ifconfig.io on port 8081 and check the response:

```bash
cd ifconfig-io
HOST_PORT=8081 docker compose up -d
curl -fsS http://localhost:8081/
```

If Docker needs `sudo`, use `sudo HOST_PORT=8081 docker compose up -d` for the start command. Omit the `HOST_PORT` assignment to use port 80 and change the URL to `http://localhost/`.
