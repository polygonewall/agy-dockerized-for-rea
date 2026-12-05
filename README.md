# Antigravity Dockerized for reverse engineering (rea)

Run Google Antigravity IDE and [rea](https://github.com/morluto/rea) inside a Docker container on Linux.

For a basic agy-ide without rea, look [here](https://github.com/polygonewall/agy-dockerized).

## Prerequisites

Before getting started, make sure you have:
- Docker Engine
- Docker Compose v2
- A working Wayland session.

## Installation
### 1. Download Antigravity

Download the Antigravity IDE tarball archive from its official source : https://antigravity.google/download#antigravity-ide

Move the downloaded .tar.gz archive into the project's downloads/ directory.

### 2. Rename the archive

To simplify the Docker build process, rename the archive:
```bash
mv "downloads/Antigravity IDE.tar.gz" downloads/antigravity.tar.gz
```

Important: The Dockerfile expects the archive to be named exactly antigravity.tar.gz.

### 3. Build the Docker image


```bash
cd ~/docker/antigravity
docker compose build
```

The initial build may take some time.

### 4. First-time login

Before launching Antigravity normally, you need to authenticate your Google account.
You only need to perform this step once, unless your authentication expires or you reset your configuration.


Run:

```bash
docker compose -f compose.yaml -f login.yaml run --rm antigravity
```

Complete the login process inside Antigravity.

Once authentication is complete, close Antigravity.

Your authentication credentials should now be persisted in the configured Docker volumes.


### 5. Running Antigravity

Once authentication is complete, start Antigravity with:

```bash
docker compose run --rm antigravity
```

## Updates
To update your Antigravity version you only need to download the tarball from the official Google source and repeat steps 1 to 3.

## Included tools

This build allows you to run Antigravity IDE and reverse engineering tools in a docker container. It includes:
- Antigravity IDE
- Google Chrome
- rea skills
- Hopper 
- Ghidra
- JADX



## Security notes

This build is a more secure way to run Antigravity on your machine. Your agents can only access the specified folder (that you can edit in the .env file). BUT you should not consider it as without risk.

- Chrome currently runs with --no-sandbox for compatibility with the containerized environment. This reduces browser process isolation. Do not treat it as a secure browser.
- Avoid exposing sensitive host directories or credentials to the container.
- Do not use ```privileged: true``` unless absolutely necessary.
- Keep Docker and the container's dependencies updated.


## License
This project is licensed under the MIT License.

Antigravity IDE and other third-party tools remain subject to their respective licenses and terms of use.
