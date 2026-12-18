"""Resolve native Yazi SFTP tabs, with a temporary session for unregistered hosts."""
import base64
import fcntl
import getpass
import hashlib
import ipaddress
import json
import os
from pathlib import Path
import re
import subprocess
import sys
import tempfile
import tomllib

SSH = Path.home() / ".ssh"


def parse(value):
    m = re.fullmatch(r"(?:(?P<user>[\w.-]+)@)?(?P<host>[a-zA-Z0-9][a-zA-Z0-9.-]*|\[[0-9a-fA-F:]+\])(?::(?P<port>[0-9]{1,5}))?/?", value)
    if not m:
        raise ValueError
    host = m["host"].lower()
    if host.startswith("["):
        host = str(ipaddress.IPv6Address(host[1:-1]))
    port = int(m["port"] or 22)
    if not 1 <= port <= 65535:
        raise ValueError
    return m["user"] or getpass.getuser(), host, port


def endpoint(value):
    user, host, port = parse(value)
    if ":" in host:
        host = f"[{host}]"
    return f"{user}@{host}:{port}"


def identity(user):
    key = os.getenv("YAZI_SFTP_KEY")
    if not key and user == "phone" and (SSH / "pocketsftp").is_file():
        key = str(SSH / "pocketsftp")
    if not key and not os.getenv("SSH_AUTH_SOCK"):
        key = next((str(SSH / name) for name in ("id_ed25519", "id_rsa")
                    if (SSH / name).is_file()), None)
    return os.path.expanduser(key) if key else None


def service(value):
    user, host, port = parse(value)
    alias = "gs-" + hashlib.sha256(f"{user}@{host}:{port}".encode()).hexdigest()[:12]
    key = identity(user)
    section = f"[sftp.{alias}]\nhost = {json.dumps(host)}\nport = {port}\nuser = {json.dumps(user)}\n"
    if key:
        section += f"key_file = {json.dumps(key)}\n"
    return alias, section


def matches_endpoint(config, value):
    user, host, port = parse(value)
    return (isinstance(config, dict) and config.get("user") == user
            and str(config.get("host", "")).lower() == host and config.get("port", 22) == port)


def sync_services(entries):
    # Only replace our own unchanged section. Never rewrite manual TOML,
    # follow symlinks, or persist passwords / key contents.
    home = Path(os.getenv("XDG_CONFIG_HOME") or Path.home() / ".config")
    root = Path(os.getenv("YAZI_SFTP_BASE") or os.getenv("YAZI_CONFIG_HOME") or home / "yazi")
    path = root / "vfs.toml"
    if path.is_symlink():
        return
    original = path.read_bytes() if path.exists() else b""
    text = original.decode()
    marker = "# BEGIN sftp.yazi recent "
    end = "# END sftp.yazi recent"
    if marker in text:
        block = re.search(r"(?ms)^# BEGIN sftp[.]yazi recent ([a-f0-9]{64})\n(.*?)^# END sftp[.]yazi recent$(?:\n)?", text)
        if not block or hashlib.sha256(block[2].encode()).hexdigest() != block[1]:
            raise ValueError("recent section has been edited")
        text = text[:block.start()] + text[block.end():]
    manual = tomllib.loads(text).get("sftp", {})
    sections = []
    for value in sorted(entries):
        alias, section = service(value)
        if alias not in manual and not any(matches_endpoint(c, value) for c in manual.values()):
            sections.append(section)
    if sections:
        body = "\n".join(sections)
        if text and not text.endswith("\n"):
            text += "\n"
        text += f"{marker}{hashlib.sha256(body.encode()).hexdigest()}\n{body}{end}\n"
    if text.encode() == original:
        return
    tomllib.loads(text)
    root.mkdir(mode=0o700, parents=True, exist_ok=True)
    with tempfile.NamedTemporaryFile(dir=root, delete=False) as tmp:
        tmp.write(text.encode())
    try:
        if path.is_symlink() or (path.read_bytes() if path.exists() else b"") != original:
            raise ValueError("vfs.toml changed during update")
        os.replace(tmp.name, path)
    finally:
        Path(tmp.name).unlink(missing_ok=True)


def history(action, value=None, previous=None):
    state = Path(os.getenv("XDG_STATE_HOME") or Path.home() / ".local/state") / "yazi"
    state.mkdir(mode=0o700, parents=True, exist_ok=True)
    path = state / "sftp-recent"
    with open(path, "a+", encoding="utf-8", opener=lambda p, flags: os.open(p, flags, 0o600)) as f:
        fcntl.flock(f, fcntl.LOCK_EX)
        f.seek(0)
        entries = []
        for line in f:
            try:
                address = endpoint(line.strip())
            except ValueError:
                continue
            if address not in entries:
                entries.append(address)
            if len(entries) == 9:
                break
        if action == "--list":
            print("\n".join(entries))
            return
        if action == "--sync":
            sync_services(entries)
            return
        address = endpoint(value)
        entries = [item for item in entries if item not in (address, previous)]
        if action == "--remember":
            entries.insert(0, address)
        f.seek(0)
        f.truncate()
        f.writelines(item + "\n" for item in entries[:9])
        f.flush()
        sync_services(entries[:9])


def fingerprint(blob):
    digest = hashlib.sha256(base64.b64decode(blob)).digest()
    return "SHA256:" + base64.b64encode(digest).decode().rstrip("=")


def check_host(host, port, *, interactive=True):
    # Yazi 26.9.1 does not verify host keys. This separate probe can detect
    # changes, but cannot bind the subsequent Yazi connection to this key.
    label = host if port == 22 else f"[{host}]:{port}"
    keys = set()
    for file in [SSH / "known_hosts", SSH / "known_hosts.yazi"]:
        if not file.is_file():
            continue
        result = subprocess.run(["ssh-keygen", "-F", label, "-f", file],
                                capture_output=True, text=True)
        for line in result.stdout.splitlines():
            if line.startswith("@revoked "):
                return 4
            if not line.startswith(("#", "@")) and len(line.split()) >= 3:
                keys.add(tuple(line.split()[1:3]))
    scan = subprocess.run(["ssh-keyscan", "-T", "4", "-t", "ed25519,ecdsa,rsa",
                           "-p", str(port), host], capture_output=True, text=True, timeout=12)
    found = [tuple(s.split()[1:3]) for s in scan.stdout.splitlines()
             if not s.startswith("#") and len(s.split()) == 3]
    if not found:
        return 3
    if keys:
        return 0 if keys.intersection(found) else 4
    if not interactive:
        return 6
    kind, blob = next((k for k in found if k[0] == "ssh-ed25519"), found[0])
    print(f"首次连接 {label}  {kind}\n服务器指纹  {fingerprint(blob)}")
    if input("与服务器核对一致后输入 yes 继续，回车取消：").strip() != "yes":
        return 1
    SSH.mkdir(mode=0o700, exist_ok=True)
    with (SSH / "known_hosts.yazi").open("a") as out:
        out.write(f"{label} {kind} {blob}\n")
    return 0


def native(root, value):
    """Return only the alias and endpoint, never credentials from vfs.toml."""
    try:
        address = endpoint(value)
        user, host, port = parse(address)
    except ValueError:
        return 2
    try:
        services = tomllib.loads((root / "vfs.toml").read_text()).get("sftp", {})
    except (OSError, ValueError):
        return 6
    matches = []
    for alias, cfg in services.items():
        if not re.fullmatch(r"[a-z0-9-]{1,20}", alias) or not isinstance(cfg, dict):
            continue
        if not matches_endpoint(cfg, value):
            continue
        if "password" in cfg or cfg.get("kind", "sftp") != "sftp":
            continue
        override = os.getenv("YAZI_SFTP_KEY")
        if override and Path(override).expanduser().resolve() != Path(cfg.get("key_file", "")).expanduser().resolve():
            continue
        matches.append(alias)
    if len(matches) != 1:
        return 6
    try:
        result = check_host(host, port, interactive=False)
    except subprocess.TimeoutExpired:
        return 3
    if not result:
        print(json.dumps({"alias": matches[0], "address": address}))
    return result


def main(root, value, local, previous=""):
    try:
        user, host, port = parse(value)
    except ValueError:
        return 2
    key = identity(user)
    if not key and not os.getenv("SSH_AUTH_SOCK"):
        return 5
    try:
        result = check_host(host, port)
    except subprocess.TimeoutExpired:
        return 3
    if result:
        return 0 if result == 1 else result

    alias, section = service(value)
    runtime = os.getenv("XDG_RUNTIME_DIR") or os.getenv("TMPDIR") or Path.home() / "Desktop/temp"
    if not Path(runtime).is_dir():
        runtime = Path.home() / ".cache"
        runtime.mkdir(exist_ok=True)
    with tempfile.TemporaryDirectory(prefix="yazi-sftp-", dir=runtime) as tmp:
        config = Path(tmp)
        for item in root.iterdir():
            if item.name != "vfs.toml":
                (config / item.name).symlink_to(item)
        original = root / "vfs.toml"
        vfs = original.read_text() if original.exists() else ""
        if alias not in tomllib.loads(vfs).get("sftp", {}):
            vfs += "\n" + section
        (config / "vfs.toml").write_text(vfs)
        # Keep yank, paste and task state inside a single Yazi process.
        if not local.is_absolute() or not local.is_dir():
            local = Path.home()
        env = dict(os.environ, YAZI_CONFIG_HOME=tmp, YAZI_SFTP_LOCAL=str(local),
                   YAZI_SFTP_BASE=os.getenv("YAZI_SFTP_BASE") or str(root),
                   YAZI_SFTP_SESSION=alias, YAZI_SFTP_PREVIOUS=previous, YAZI_SFTP_ENDPOINT=endpoint(value))
        # Our q binding uses --no-cwd-file. A normal close (Ctrl+C on
        # the last tab) writes this file and returns to the parent instead.
        cwd = config / ".session-cwd"
        code = subprocess.call(
            ["yazi", "--cwd-file", str(cwd), str(local), f"sftp://{alias}"], env=env
        )
        if code == 0 and not cwd.exists():
            return 73  # Propagate q through nested SFTP sessions.
        return code


if __name__ == "__main__":
    if sys.argv[1] == "--native":
        sys.exit(native(Path(sys.argv[2]), sys.argv[3]))
    if sys.argv[1] in ("--list", "--remember", "--forget", "--sync"):
        history(*sys.argv[1:])
        sys.exit(0)
    sys.exit(main(Path(sys.argv[1]), sys.argv[2], Path(sys.argv[3]), *sys.argv[4:]))
