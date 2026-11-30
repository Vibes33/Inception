# User documentation

## What the stack provides

| Service     | Role                                                    | Reachable from          |
|-------------|---------------------------------------------------------|-------------------------|
| `nginx`     | HTTPS entry point (TLSv1.2/1.3), serves the website     | `https://rydelepi.42.fr` (port 443) |
| `wordpress` | WordPress site, PHP executed by php-fpm                 | only through nginx      |
| `mariadb`   | Database holding all WordPress content                  | only inside the stack   |

Content (posts, pages, users, uploaded files) is kept in
`/home/rydelepi/data/` on the machine, so it survives restarts.

## Start and stop

Run these from the project folder:

```bash
make
```
Builds (first time) and starts everything. First start takes a minute
(WordPress is downloaded and installed).

```bash
make stop
```
Stops the site; `make start` brings it back.

```bash
make down
```
Removes the containers; your data is kept. `make` recreates them.

> `make fclean` **deletes all website data**. Only use it to start over.

## Access the website

1. Once per machine, make the domain point to this machine:
   ```bash
   make hosts
   ```
2. Open `https://rydelepi.42.fr` in a browser.
   The certificate is self-signed: the browser shows a warning, choose
   *Advanced → Accept the risk / Proceed*.
3. Administration panel: `https://rydelepi.42.fr/wp-admin`
   (or `https://rydelepi.42.fr/wp-login.php`).

`http://` (port 80) is intentionally not available: HTTPS only.

## Credentials

Passwords are generated automatically by `make` on the first run and stored
in the `secrets/` folder at the root of the project (never committed to git):

| File                          | Content                                              |
|-------------------------------|------------------------------------------------------|
| `secrets/credentials.txt`     | `WP_ADMIN_PASSWORD` (user `rydelepi`, administrator) and `WP_USER_PASSWORD` (user `visitor`, author) |
| `secrets/db_password.txt`     | password of the database user `rydelepi_db`          |
| `secrets/db_root_password.txt`| password of the MariaDB `root` user                  |

User names, e-mails and the domain are in `srcs/.env`.

```bash
cat secrets/credentials.txt
```

To change a password: edit the file, then run `make re` (this wipes the
data, because the passwords are applied when the site is first installed).
A WordPress password can also simply be changed from the admin panel
(*Users → Profile*).

## Check that everything works

```bash
make ps
```
All three containers should be `Up`, mariadb `(healthy)`.

```bash
make logs
```
Follows the logs (Ctrl+C to quit). Look for `ready for connections`
(mariadb) and `Success: WordPress installed` (first start).

```bash
curl -k https://rydelepi.42.fr -o /dev/null -w '%{http_code}\n'
```
Should print `200`.

If a container keeps restarting, `docker logs <name>` (`nginx`,
`wordpress`, `mariadb`) shows why.
