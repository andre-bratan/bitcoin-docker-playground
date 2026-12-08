# Bitcoin Playground Docker Image

> [!IMPORTANT]
> This is **unofficial** Bitcoin Core image, not endorsed or associated with the Bitcoin Core project, provided "as is" with absolutely no warranties. You should audit the code before using it.
>
> When using Bitcoin Core software for non-testing purposes you should **always** ensure that you have either:
> 1) built it from [source](https://github.com/bitcoin/bitcoin) yourself, OR
> 2) verfied your binary download (see [this page](https://bitcoincore.org/en/download/) for more information on how to do this).

This repo aims to help you:
- investigate Bitcoin blockchain "mechanics", code and its compilation process;
- build your own Docker image with [Bitcoin Core](https://github.com/bitcoin/bitcoin) on board;
- have fun with custom-made nodes and Testnet.

Inspired by:
- Will Clark, Rui Marinho
  - [Github, bitcoin-core-docker](https://github.com/willcl-ark/bitcoin-core-docker)
- Michael McKinnon
  - [Github, docker-ubuntubuild](https://github.com/mjmckinnon/docker-ubuntubuild)
  - [Github, docker-bitcoincore](https://github.com/mjmckinnon/docker-bitcoincore)
  
Features (comparing to the mentioned repositories):
- Options to use official pre-built signed executables of Bitcoin Core software **OR** to build it from source.
- Possibility to **apply custom patches** to the source code before building it.
  - DISCLAIMER: It is your responsibility to make sure custom-patched clients are used on private testnets only! Please, never publish resulting images into public Docker repositories.
- Distilled and improved `docker-entrypoint.sh` script that:
  - may run as **non-root** - in this case you are responsible for setting correct filesystem permissions to the data directory (set by `BITCOIN_DATA` environment variable);
  - may run as **root** - taking control over permissions and then switching to a less privileged user `bitcoin` (with UID/GID `101`, though this can be changed as well) before starting the main executable.
- Updated versions of build environment.
- Lots of comments :)

Optimizations:
- Two way `Dockerfile` trying to rebuild as less as possible
- Fast cloning of Bitcoin Core source Git repository

Requirements:
- Windows OS (though this repo can be easily adapted to Linux)
- Docker Desktop

How to build:
- Configure `$IMAGE_REGISTRY`, `$IMAGE_NAME` and `$PATCH` variables inside the `docker_build.ps1` script
- Run the script
- Let Docker build finish its magic:
  - Supposing you use `$IMAGE_REGISTRY=""` (empty value), `$IMAGE_NAME=bitcoin-custom` and `$PATCH=true` you'll get the resulting Docker image tagged as:
    - `bitcoin-custom:32.1-source` (if there were no *patch* files in `patches` directory) **OR**
    - `bitcoin-custom:32.1-source-patched` (if patches to the source code were applied)
  - Supposing you use `$IMAGE_REGISTRY=""` (empty value), `$IMAGE_NAME=bitcoin-custom` and `$PATCH=false` you'll get the resulting Docker image tagged as `bitcoin-custom:32.1-signed` containing **official pre-built signed executables of Bitcoin Core software** (i.e. there will be absolutely no changes to original Bitcoin Core software's code made)

How to use:
- Default executable inside the Docker image is `bitcoind`
- Default user name is "*bitcoin*", user and group ids are `101` (they can be changed using `UID` and `GID` environment variables)
- Default data directory inside the container is `/home/bitcoin/.bitcoin`. It can be changed using the `BITCOIN_DATA` envrionment variable. Note: `BITCOIN_DATA` **must** be declared and you should start the container as "root" user for the "*automatic permissions fix*" feature to work.

Example one-liners:
```powershell
# Get Bitcoin Core doemon's (default executable) version
docker run --rm bitcoin-custom:32.1-signed -version

# Run non-default executable
docker run --rm bitcoin-custom:32.1-signed bitcoin-tx -version

# Open terminal session
docker run --rm -it bitcoin-custom:32.1-signed /bin/bash
## then
## bitcoin-cli -version
## bitcoin-wallet -version
## bitcoin-tx -version
## etc.

# Start a node (no datadir, thus no persistence)
docker run --rm bitcoin-custom:32.1-signed

# Start a node with datadir persisted as a Docker volume (the container starts as "root", makes NO changes to permissions of the data dir, the node will start as UID/GID 101)
docker run --rm --user=0 -v vol_bitcoin_data:/home/bitcoin/.bitcoin bitcoin-custom:32.1-signed

# Start a node with datadir persisted as a Docker volume (the container starts as "root", fixes permissions of the data dir if needed, the node will start as UID/GID 101)
docker run --rm --user=0 -e BITCOIN_DATA=/home/bitcoin/.bitcoin -v vol_bitcoin_data:/home/bitcoin/.bitcoin bitcoin-custom:32.1-signed

# Start a node with datadir persisted as a Docker volume (the container starts as "root", fixes permissions of the data dir if needed, the node will start as UID/GID 1000:100)
docker volume create vol_bitcoin_data
docker run --rm --user=0 -e BITCOIN_DATA=/home/bitcoin/.bitcoin -e UID=1000 -e GID=100 -v vol_bitcoin_data:/home/bitcoin/.bitcoin bitcoin-custom:32.1-signed

# Start a node with datadir persisted as a Docker volume (the container runs entirely as UID/GID 1000:100, NO operations of behalf of "root" will be made)
docker volume create vol_bitcoin_data
docker run --rm --user=1000:100 -e BITCOIN_DATA=/home/bitcoin/.bitcoin -v vol_bitcoin_data:/home/bitcoin/.bitcoin bitcoin-custom:32.1-signed
```

Tested on Bitcoin Core sources:
- `v31.1` (Commit hash: `9be056a8a72b624dae9623b2f7bded92c2a21c91` [link](https://github.com/bitcoin/bitcoin/tree/v31.1)) - 2026.08.12
- `v32.1` (Commit hash: `f0de87f040621468b956f01f526a43a010310501` [link](https://github.com/bitcoin/bitcoin/tree/v32.1)) - 2026.12.08

Kudos to:
- <https://github.com/bitcoin/bitcoin> - *Satoshi Nakamoto*, whole *Bitcoin Core team and community* - for the blockchain masterpiece
- <https://github.com/willcl-ark/bitcoin-core-docker> - *Will Clark*, *Rui Marinho* - for the example of how to use the official pre-built signed binaries of Bitcoin Core, decent Docker "entrypoint" script
- <https://github.com/mjmckinnon/docker-bitcoincore> - *Michael McKinnon* - for the example of how to compile Bitcoin Core from sources using Docker

Address for acknowledgments if any:  
[![Bitcoin Thanks](https://img.shields.io/badge/Bitcoin-1BUBadRerYLqoka4i6pXLkCMQZMhHDCziH-grey?logo=bitcoin&logoColor=white&labelColor=FF9900)](bitcoin:1BUBadRerYLqoka4i6pXLkCMQZMhHDCziH)  
Consultancies are available in regard to starting a Bitcoin node on your infrastructure, boosting the IBD process, data export and snapshots, etc.
