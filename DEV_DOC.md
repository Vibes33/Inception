# Developer documentation

## 1. Set up the environment from scratch

### 1.1 The virtual machine

The project must run in a VM. Any Linux works as the VM's OS; the containers
themselves are always `debian:bookworm`.

On an Apple Silicon Mac: [UTM](https://mac.getutm.app/) with the Debian 12
**arm64** netinst ISO. On an Intel PC / school computer: VirtualBox with the
**amd64** ISO.

Suggested VM: 2 CPUs, 4 GB RAM, 20 GB disk. During the Debian install:
- create the user **`rydelepi`** (so `/home/rydelepi` exists);
- in *Software selection* tick a light desktop (Xfce) — useful to open the
  site in Firefox during the evaluation — and *SSH server*.

### 1.2 Prerequisites inside the VM

```bash
su -
apt update && apt install -y sudo make git openssl curl ca-certificates
usermod -aG sudo rydelepi
exit
```
Log out / in so the `sudo` group applies. Then install Docker Engine and the
Compose plugin from Docker's repository:

```bash
sudo install -m 0755 -d /etc/apt/keyrings
sudo curl -fsSL https://download.docker.com/linux/debian/gpg -o /etc/apt/keyrings/docker.asc
echo "deb [arch=$(dpkg --print-architecture) signed-by=/etc/apt/keyrings/docker.asc] https://download.docker.com/linux/debian $(. /etc/os-release && echo $VERSION_CODENAME) stable" | sudo tee /etc/apt/sources.list.d/docker.list
sudo apt update && sudo apt install -y docker-ce docker-ce-cli containerd.io docker-buildx-plugin docker-compose-plugin
sudo usermod -aG docker rydelepi
```
Log out / in again, then check: `docker run --rm debian:bookworm echo ok`.

### 1.3 Get the project

```bash
git clone <your-repo-url> ~/inception
cd ~/inception
```

### 1.4 Configuration files

- `srcs/.env` — non-secret settings, committed:
  `DOMAIN_NAME`, `DATA_PATH` (host folder of the volumes),
  `MYSQL_DATABASE`, `MYSQL_USER`, `WP_TITLE`, `WP_ADMIN_USER`,
  `WP_ADMIN_EMAIL`, `WP_USER`, `WP_USER_EMAIL`, `WP_USER_ROLE`.
  `WP_ADMIN_USER` must not contain `admin` (the wordpress container refuses
  to start otherwise).
- `secrets/` — git-ignored. `make` creates any missing file with random
  values:
  - `db_password.txt` — password of `MYSQL_USER`
  - `db_root_password.txt` — MariaDB root password
  - `credentials.txt` — `WP_ADMIN_PASSWORD=...` and `WP_USER_PASSWORD=...`

  You may write them by hand before the first `make` to choose the values.

## 2. Build and launch

```bash
make hosts   # adds "127.0.0.1 rydelepi.42.fr" to /etc/hosts (sudo)
make         # = dirs + secrets + docker compose up -d --build
```

What `make` does:
1. `mkdir -p /home/rydelepi/data/{mariadb,wordpress}` (backing folders of the volumes);
2. generates missing secrets;
3. `docker compose -f srcs/docker-compose.yml up -d --build`: builds the 3
   images from `srcs/requirements/*/Dockerfile`, creates the `inception`
   network, the 2 volumes, and starts `mariadb` → (healthy) → `wordpress` → `nginx`.

`DATA_PATH` can be overridden for testing: `make DATA_PATH=/tmp/data`.

## 3. Managing containers and volumes

| Goal                         | Command |
|------------------------------|---------|
| status                       | `make ps` or `docker ps` |
| logs of all / one service    | `make logs`, `docker logs -f mariadb` |
| shell in a container         | `docker exec -it wordpress bash` |
| MariaDB console              | `docker exec -it mariadb mariadb -u root -p` (password in `secrets/db_root_password.txt`) |
| list WordPress users         | `docker exec wordpress wp user list --allow-root` |
| rebuild one service          | `docker compose -f srcs/docker-compose.yml up -d --build nginx` |
| stop / start                 | `make stop`, `make start` |
| remove containers + network  | `make down` |
| also remove images + volumes | `make clean` |
| also delete the data on disk | `make fclean` |
| full reset                   | `make re` |
| network details              | `docker network inspect inception` |
| volumes                      | `docker volume ls`, `docker volume inspect mariadb wordpress` |

Useful checks for the evaluation:
```bash
docker exec mariadb cat /proc/1/cmdline | tr '\0' ' '      # mariadbd is PID 1
openssl s_client -connect 127.0.0.1:443 -tls1_1 </dev/null  # refused
openssl s_client -connect 127.0.0.1:443 -tls1_2 </dev/null  # accepted
grep -ri password srcs/requirements/*/Dockerfile           # nothing
```

## 4. Where the data is stored and how it persists

| Volume      | Mounted in container                         | Stored on host                     |
|-------------|----------------------------------------------|------------------------------------|
| `mariadb`   | `/var/lib/mysql` (mariadb)                   | `/home/rydelepi/data/mariadb`      |
| `wordpress` | `/var/www/html` (wordpress and nginx)        | `/home/rydelepi/data/wordpress`    |

They are Docker **named volumes** (`local` driver, `driver_opts`
`type: none / o: bind / device: ...`), visible with `docker volume ls`; the
`device` option only tells Docker where to keep their data.

Persistence:
- `make stop/start`, `make down` + `make`, a VM reboot: data kept.
- `make clean`: Docker volume objects are removed but the folders in
  `/home/rydelepi/data` are kept; the next `make` reuses them.
- `make fclean`: the folders are deleted → fresh install next time.

Initialization runs only on empty volumes: the MariaDB entrypoint checks for
`/var/lib/mysql/mysql`, the WordPress entrypoint checks `wp-config.php` and
`wp core is-installed`. So changing passwords in `secrets/` after the first
install requires `make re`.
