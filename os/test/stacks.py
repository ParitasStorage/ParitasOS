#!/usr/bin/env python3
"""Runs each included stack (Docker > Templates) as the page deploys it, on a started Paritas OS
with internet, and says PROBLEM where something is wrong: not refused without its share, not
started, restarting, unhealthy, or its programs cannot write to the folders they are given.

    stacks.py stacks.json [ID]...

What stacks.mjs writes is read. Shares they need are made, and stay; stacks and images are removed.
A PROBLEM is for someone to look at: a database beside an app rightly has no way into its folder.
"""
import json, os, re, socket, ssl, subprocess, sys, time

def sh(*a, timeout=120):
    r = subprocess.run(a, capture_output=True, text=True, timeout=timeout)
    return r.returncode, (r.stdout + r.stderr).strip()

def shown(name):
    out = sh('paritas', 'docker', 'show')[1].splitlines()
    got = []
    for i, l in enumerate(out):
        if l.startswith(name + ': '):
            rest = out[i + 1:]
            end = next((k for k, x in enumerate(rest) if not x.startswith('  ')), len(rest))
            got = [l] + rest[:end]
            break
    return got

def ask(port, https):
    try:
        s = socket.create_connection(('127.0.0.1', port), 10)
        if https:
            c = ssl.create_default_context(); c.check_hostname = False; c.verify_mode = ssl.CERT_NONE
            s = c.wrap_socket(s)
        s.settimeout(15)
        s.sendall(b'GET / HTTP/1.1\r\nHost: paritas.local\r\nConnection: close\r\nUser-Agent: Mozilla/5.0\r\n\r\n')
        first = s.recv(4000).split(b'\r\n')[0].decode('latin1')
        return first if first.startswith('HTTP') else 'not HTTP'
    except Exception as e:
        return type(e).__name__

only = set(sys.argv[2:])
for st in json.load(open(sys.argv[1])):
    n = st['id']
    if only and n not in only: continue
    print(f'\n=== {n}', flush=True); began = time.time()
    d = f'/tmp/s-{n}'; os.makedirs(d, exist_ok=True)
    open(d + '/c.yaml', 'w').write(st['compose']); open(d + '/env', 'w').write(st['env'])
    args = ['paritas', 'compose', 'set', n, d + '/c.yaml'] + (['--env', d + '/env'] if st['env'] else [])
    shares = sorted({p.split('/')[3] for p in st['paths'] if p.startswith('/mnt/user/')})
    missing = [s for s in shares if not os.path.ismount('/mnt/user/' + s)]
    code, out = sh(*args); print('set:', out)
    if missing:
        time.sleep(3)
        while any('under way' in l for l in shown(n)): time.sleep(1)
        s = ' '.join(shown(n)); print('  without its share:', 'REFUSED as it should' if 'there is no share' in s else 'PROBLEM: not refused: ' + s)
        left = [m for m in missing if os.path.exists('/mnt/user/' + m)]
        if left: print('  PROBLEM: folders in memory:', left)
        for m in missing: print('  share:', sh('paritas', 'share', 'set', m)[1])
        print('  up:', sh('paritas', 'compose', 'up', n)[1])
    seen = []
    while time.time() - began < 1500:
        s = shown(n)
        m = re.search(r'under way(: .*)?', s[0] if s else '')
        if not m: break
        w = re.sub(r'\d+', 'N', m.group(1) or '')
        if w and w not in seen: seen.append(w); print('  progress', m.group(1))
        time.sleep(2)
    took = time.time() - began
    time.sleep(100)
    s = shown(n); print(f'  started in {took:.0f} s;', s[0] if s else 'PROBLEM: not listed')
    for l in s[1:]:
        if 'failed' in l: print('  PROBLEM', l.strip()[:600])
    ids = sh('docker', 'ps', '-aq', '--filter', f'label=com.docker.compose.project={n}')[1].split()
    if not ids: print('  PROBLEM: no containers')
    for i in ids:
        j = json.loads(sh('docker', 'inspect', i)[1])[0]; st_ = j['State']; name = j['Name'][1:]
        bad = st_['Status'] != 'running' or j['RestartCount'] > 0 or st_.get('Health', {}).get('Status') == 'unhealthy'
        print(f"  {'PROBLEM ' if bad else ''}{name}: {st_['Status']}, restarts {j['RestartCount']}, health {st_.get('Health', {}).get('Status', '-')}")
        log = sh('docker', 'logs', '--tail', '400', i)[1]
        hits = [l for l in log.splitlines() if re.search(r'\b(error|fatal|denied|permission|panic|refused|insecure|deprecated|not writable|read-only)\b', l, re.I)]
        for l in (log.splitlines()[-12:] if bad else hits[:5]): print('      ', l[:230])
        ports = {(int(b['HostPort']), p) for p, bs in (j['NetworkSettings']['Ports'] or {}).items() for b in bs or []}
        if j['HostConfig']['NetworkMode'] == 'host': ports = {(8123, 'host')}
        for host, inner in sorted(ports):
            if inner.endswith('/udp'): continue
            print(f'      port {host}->{inner}: http {ask(host, False)}; https {ask(host, True)}')
    root = [p for p in st['paths'] if os.path.isdir(p)]
    who = {}
    for i in ids:
        for l in sh('docker', 'top', i, '-o', 'pid')[1].splitlines()[1:]:
            try: f = dict(x.split(':\t', 1) for x in open(f'/proc/{l.strip()}/status').read().splitlines() if ':\t' in x)
            except OSError: continue
            who[(int(f['Uid'].split()[1]), int(f['Gid'].split()[1]), tuple(map(int, f['Groups'].split())), f['Umask'].strip())] = f['Name']
    for (uid, gid, groups, umask), name in who.items():
        for p in root:
            pid = os.fork()
            if not pid:
                try:
                    os.setgroups(groups); os.setgid(gid); os.setuid(uid); open(p + '/.w', 'w').close(); os.remove(p + '/.w'); os._exit(0)
                except OSError: os._exit(1)
            can = os.waitstatus_to_exitcode(os.waitpid(pid, 0)[1]) == 0
            print(f"  {'' if can else 'PROBLEM '}{name} (uid {uid}, gid {gid}, groups {groups}, umask {umask}) {'can' if can else 'cannot'} write to {p}")
    for p in root: print('  folder', p, oct(os.stat(p).st_mode)[-4:], os.stat(p).st_uid, os.stat(p).st_gid)
    print('  remove:', sh('paritas', 'compose', 'remove', n, timeout=200)[1].splitlines()[-1:])
    sh('docker', 'volume', 'prune', '-af'); print('  ', sh('docker', 'image', 'prune', '-af', timeout=300)[1].splitlines()[-1:])
    sh('fstrim', '/mnt/cache', timeout=300)
print('\nDONE')
