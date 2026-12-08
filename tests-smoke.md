# Smoke tests

Smoke tests for a custom-built Docker Image with Bitcoin Core on board.  

Manual execution.

Supposing you've tagged your Docker image as "bitcoin-custom":
```powershell
$bitcoinDockerImage='bitcoin-custom'
```
___

Check missing runtime dependencies:
```powershell
docker run --rm --entrypoint ldd $bitcoinDockerImage /usr/local/bin/bitcoin
docker run --rm --entrypoint ldd $bitcoinDockerImage /usr/local/bin/bitcoind
docker run --rm --entrypoint ldd $bitcoinDockerImage /usr/local/bin/bitcoin-cli
docker run --rm --entrypoint ldd $bitcoinDockerImage /usr/local/bin/bitcoin-tx
docker run --rm --entrypoint ldd $bitcoinDockerImage /usr/local/bin/bitcoin-util
docker run --rm --entrypoint ldd $bitcoinDockerImage /usr/local/bin/bitcoin-wallet
```
Expected output: no dependencies marked as "not found" for any of these commands
___

Check users and groups (default 101:101):  
1.
```powershell
docker run --rm $bitcoinDockerImage /bin/bash -c "cat /etc/passwd | grep bitcoin"
```
Expected output:
```
bitcoin:x:101:101::/home/bitcoin:/bin/sh
```
2.
```powershell
docker run --rm $bitcoinDockerImage /bin/bash -c "cat /etc/group | grep bitcoin"
```
Expected output:
```
bitcoin:x:101:
```
___

Check user:  
1.
```powershell
docker run --rm $bitcoinDockerImage id
```
Expected output:
```
uid=101(bitcoin) gid=101(bitcoin) groups=101(bitcoin)
```
2.
```powershell
docker run --rm $bitcoinDockerImage whoami
```
Expected output:
```
bitcoin
```
___

Check if main executable is able to start:
```powershell
docker run --rm $bitcoinDockerImage -version
```
Expected output (first two lines must be):
```
Bitcoin Core daemon version v32.1.0 (custom) bitcoind
Copyright (C) 2009-2026 The Bitcoin Core developers
```
___

Check other executables:  
1.
```powershell
docker run --rm $bitcoinDockerImage bitcoin tx -version
```
Expected output (first two lines must be):
```
Bitcoin Core bitcoin-tx utility version v32.1.0 (custom)
Copyright (C) 2009-2026 The Bitcoin Core developers
```
2.
```powershell
docker run --rm $bitcoinDockerImage bitcoin-cli -version
```
Expected output (first two lines must be):
```
Bitcoin Core RPC client version v32.1.0 (custom)
Copyright (C) 2009-2026 The Bitcoin Core developers
```
___

Check if all executables are in place:
```powershell
docker run --rm --user=0 $bitcoinDockerImage find / -type f -name "bitcoin*"
```
Expected output:
```
/usr/local/libexec/bitcoin-node
/usr/local/bin/bitcoin
/usr/local/bin/bitcoind
/usr/local/bin/bitcoin-cli
/usr/local/bin/bitcoin-util
/usr/local/bin/bitcoin-tx
/usr/local/bin/bitcoin-wallet
/usr/local/share/man/man1/bitcoin-cli.1
/usr/local/share/man/man1/bitcoin.1
/usr/local/share/man/man1/bitcoin-tx.1
/usr/local/share/man/man1/bitcoin-util.1
/usr/local/share/man/man1/bitcoind.1
/usr/local/share/man/man1/bitcoin-wallet.1
/usr/local/bitcoin.conf
```
___

Check if default configuration file is included:
```powershell
docker run --rm $bitcoinDockerImage cat /usr/local/bitcoin.conf
```
Expected output:
```
No "No such file or directory" error reported
```
___

Check who owns "/home/bitcoin":
```powershell
docker run --rm $bitcoinDockerImage ls -ld /home/bitcoin
```
Expected output (resulting string must start with something like):
```
drwx------ 3 bitcoin bitcoin
```
___

Start interactive session:
```powershell
docker run --rm -it $bitcoinDockerImage /bin/bash
```
Expected output:
```
You should see the internal command prompt on behalf of "bitcoin" user
```

**Note:** to start a node and make it "hang" (wait for your CLI commands without connecting to other network nodes) run:
```powershell
docker run --rm --name bitcoin --user 0:0 -e UID=1000 -e GID=1000 $bitcoinDockerImage -connect=0
```
after that you may connect to it from other terminal window:
```powershell
docker exec -it bitcoin bash
```
