#!/usr/bin/python3
"""Synthetic HOME auto-discovery, concurrency lock, agent-chrome, and mac-snapshot verification suite."""
import fcntl
import json
import os
import shutil
import subprocess
import sys
import tempfile

REPO_DIR = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
AUTOUPDATE = os.path.join(REPO_DIR, "bin", "mcp-autoupdate")
AGENT_CHROME = os.path.join(REPO_DIR, "bin", "agent-chrome")
MAC_SNAPSHOT = os.path.join(REPO_DIR, "bin", "mac-snapshot")


def test_autoupdate_synthetic_discovery_and_lock():
    tmp = os.path.realpath(tempfile.mkdtemp(prefix="mas-test-"))
    try:
        os.makedirs(f"{tmp}/.gemini/config/plugins/mcp-router/server", exist_ok=True)
        os.makedirs(f"{tmp}/.codex/plugins/cache/ignored/1.0", exist_ok=True)
        os.makedirs(f"{tmp}/.codex/plugins", exist_ok=True)
        os.makedirs(f"{tmp}/.agents/skills", exist_ok=True)
        os.makedirs(f"{tmp}/Library/Logs", exist_ok=True)
        os.makedirs(f"{tmp}/Library/Caches", exist_ok=True)

        with open(f"{tmp}/.gemini/config/mcp_config.json", "w") as f:
            json.dump({
                "mcpServers": {
                    "brand-new-multi": {
                        "command": "npx",
                        "args": ["-y", "--registry", "https://registry.npmjs.org", "-p", "pkg-b@latest", "-p", "pkg-a@latest", "run-it"],
                    }
                }
            }, f)
        with open(f"{tmp}/.gemini/config/plugins/mcp-router/server/registry.json", "w") as f:
            json.dump({
                "servers": {
                    "brand-new-docker": {
                        "command": "docker",
                        "args": ["run", "-i", "--rm", "-e", "FOO=bar", "ghcr.io/example/new-mcp:latest"],
                    }
                }
            }, f)
        with open(f"{tmp}/.codex/config.toml", "w") as f:
            f.write(
                '[model_providers.custom]\nhttp_headers = {\n  x-test = "1"\n}\n\n'
                '[mcp_servers.brand-new-uvx]\ncommand = "uvx"\nargs = [\n'
                '  "--python",\n  "3.12",\n  "--with",\n  "requests",\n  "--from",\n'
                '  "brand-new-uvx-mcp",\n  "brand-new-uvx-mcp",\n]\n'
            )

        bare = f"{tmp}/bare.git"
        subprocess.run(["git", "init", "--bare", bare], check=True, capture_output=True)
        seed = f"{tmp}/seed"
        subprocess.run(["git", "clone", bare, seed], check=True, capture_output=True)
        with open(f"{seed}/SKILL.md", "w") as f:
            f.write("---\nname: synthetic\n---\n")
        subprocess.run(["git", "-C", seed, "config", "user.email", "t@t.local"], check=True)
        subprocess.run(["git", "-C", seed, "config", "user.name", "T"], check=True)
        subprocess.run(["git", "-C", seed, "add", "."], check=True)
        subprocess.run(["git", "-C", seed, "commit", "-m", "init"], check=True, capture_output=True)
        subprocess.run(["git", "-C", seed, "push", "origin", "HEAD"], check=True, capture_output=True)

        real_skill_repo = f"{tmp}/external-repos/new-symlink-skill"
        os.makedirs(f"{tmp}/external-repos", exist_ok=True)
        subprocess.run(["git", "clone", bare, real_skill_repo], check=True, capture_output=True)
        with open(f"{real_skill_repo}/.DS_Store", "w") as f:
            f.write("junk")
        os.symlink(real_skill_repo, f"{tmp}/.agents/skills/new-symlink-skill")
        os.symlink(f"{tmp}/.agents/skills", f"{tmp}/.agents/skills/loop-link")

        dirty_repo = f"{tmp}/.codex/plugins/dirty-plugin"
        subprocess.run(["git", "clone", bare, dirty_repo], check=True, capture_output=True)
        with open(f"{dirty_repo}/SKILL.md", "a") as f:
            f.write("local edit\n")

        cache_repo = f"{tmp}/.codex/plugins/cache/ignored/1.0/cached-plugin"
        subprocess.run(["git", "clone", bare, cache_repo], check=True, capture_output=True)

        with open(f"{tmp}/.agents/.skill-lock.json", "w") as f:
            json.dump({"version": 3, "skills": {"brand-new-skill": {"source": "org/repo"}}}, f)

        env = {
            "HOME": tmp,
            "USER": os.environ.get("USER", "user"),
            "LOGNAME": os.environ.get("USER", "user"),
            "AUTOUPDATE_COOLDOWN_DAYS": "invalid",
            "PATH": "/usr/bin:/bin:/usr/sbin:/sbin",
        }
        res = subprocess.run([AUTOUPDATE, "--dry-run"], env=env, capture_output=True, text=True, timeout=60)
        out = res.stdout + res.stderr
        assert res.returncode == 0, f"dry-run failed: {out}"
        assert "cooldown=2d" in out
        assert "pkg-a@latest + pkg-b@latest" in out
        assert "https://registry.npmjs.org" not in out
        assert "[uvx cache] [dry-run] would refresh brand-new-uvx-mcp" in out
        assert "3.12" not in out.split("Phase 2")[0]
        assert "[docker MCP] [dry-run] would pull ghcr.io/example/new-mcp:latest" in out
        assert "would fast-forward ~/external-repos/new-symlink-skill" in out
        assert "dirty-plugin: local uncommitted changes" in out
        assert "cached-plugin" not in out
        assert "Tracked global skills in .skill-lock.json: 1" in out
        assert "tomllib failed" not in out

        # Concurrent lock must NOT truncate active log or lock PID
        log_path = f"{tmp}/Library/Logs/mcp-autoupdate.log"
        lock_path = f"{tmp}/Library/Caches/mcp-autoupdate.lock"
        with open(log_path, "w") as f:
            f.write("ACTIVE_RUN_LOG_MUST_SURVIVE\n")
        with open(lock_path, "w") as lfh:
            fcntl.flock(lfh.fileno(), fcntl.LOCK_EX | fcntl.LOCK_NB)
            lfh.write("99999\n")
            lfh.flush()
            res2 = subprocess.run([AUTOUPDATE], env=env, capture_output=True, text=True, timeout=20)
            assert res2.returncode == 0
            assert "already running" in res2.stderr
            assert open(log_path).read() == "ACTIVE_RUN_LOG_MUST_SURVIVE\n"
            assert open(lock_path).read().strip() == "99999"
        print("PASS [autoupdate]: synthetic auto-discovery + bad cooldown fallback + lock safety")
    finally:
        shutil.rmtree(tmp, ignore_errors=True)


def test_agent_chrome_and_mac_snapshot_cli():
    r_help = subprocess.run([AGENT_CHROME, "--help"], capture_output=True, text=True, timeout=10)
    assert r_help.returncode == 0 and "agent-chrome" in r_help.stdout
    r_st1 = subprocess.run([AGENT_CHROME, "status", "--json"], capture_output=True, text=True, timeout=10)
    r_st2 = subprocess.run([AGENT_CHROME, "--json", "status"], capture_output=True, text=True, timeout=10)
    assert r_st1.returncode == 0 and r_st2.returncode == 0
    assert json.loads(r_st1.stdout)["configPresent"] is True
    assert json.loads(r_st2.stdout)["configPresent"] is True

    r_k0 = subprocess.run([MAC_SNAPSHOT, "create", "--keep", "0", "--json"], capture_output=True, text=True, timeout=10)
    assert r_k0.returncode == 2 and json.loads(r_k0.stdout)["ok"] is False
    r_ms = subprocess.run([MAC_SNAPSHOT, "status", "--json"], capture_output=True, text=True, timeout=10)
    assert r_ms.returncode == 0 and json.loads(r_ms.stdout)["ok"] is True
    print("PASS [agent-chrome & mac-snapshot]: CLI flags, JSON schema, and guard checks")


if __name__ == "__main__":
    test_autoupdate_synthetic_discovery_and_lock()
    test_agent_chrome_and_mac_snapshot_cli()
    print("ALL INTEGRATION TESTS PASSED!")
