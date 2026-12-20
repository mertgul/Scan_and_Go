'use strict';

const http = require('http');
const fs = require('fs');
const path = require('path');
const os = require('os');
const { exec } = require('child_process');

const DEFAULT_SWARM_ID = 'd109eddc-cf62-475b-bab3-158b5981f6f4';
const BRAIN_DIR = path.join(os.homedir(), '.gemini', 'antigravity', 'brain');
const HTML_PATH = path.join(__dirname, 'index.html');

function parseArgs(argv) {
  const opts = {
    port: Number(process.env.PORT) || 4173,
    swarmId: process.env.SWARM_ID || '',
    openBrowser: false,
  };
  for (let i = 0; i < argv.length; i += 1) {
    const arg = argv[i];
    if (arg === '--port' && argv[i + 1]) {
      opts.port = Number(argv[i + 1]) || opts.port;
      i += 1;
    } else if (arg === '--swarm' && argv[i + 1]) {
      opts.swarmId = argv[i + 1].trim();
      i += 1;
    } else if (arg === '--open') {
      opts.openBrowser = true;
    }
  }
  return opts;
}

function safeReadJson(filePath, fallback) {
  try {
    if (!fs.existsSync(filePath)) return fallback;
    const raw = fs.readFileSync(filePath, 'utf8').trim();
    if (!raw) return fallback;
    return JSON.parse(raw);
  } catch {
    return fallback;
  }
}

function safeReadBoard(filePath, limit = 100) {
  try {
    if (!fs.existsSync(filePath)) return [];
    const raw = fs.readFileSync(filePath, 'utf8');
    const lines = raw.split(/\r?\n/).filter((line) => line.trim().length > 0);
    const parsed = [];
    for (const line of lines) {
      try {
        parsed.push(JSON.parse(line));
      } catch {
        // Ignore partial line while another process appends.
      }
    }
    return parsed.slice(-limit);
  } catch {
    return [];
  }
}

function discoverSwarms() {
  const swarms = [];
  if (!fs.existsSync(BRAIN_DIR)) return swarms;
  let entries = [];
  try {
    entries = fs.readdirSync(BRAIN_DIR, { withFileTypes: true });
  } catch {
    return swarms;
  }

  for (const entry of entries) {
    if (!entry.isDirectory()) continue;
    const swarmDir = path.join(BRAIN_DIR, entry.name, '.system_generated', 'swarm');
    const membersFile = path.join(swarmDir, 'members.json');
    if (!fs.existsSync(membersFile)) continue;

    let mtimeMs = 0;
    try {
      const boardFile = path.join(swarmDir, 'board.jsonl');
      const targetStat = fs.existsSync(boardFile) ? fs.statSync(boardFile) : fs.statSync(membersFile);
      mtimeMs = targetStat.mtimeMs;
    } catch {
      mtimeMs = 0;
    }

    const membersData = safeReadJson(membersFile, {});
    const memberCount = membersData && membersData.members ? Object.keys(membersData.members).length : 0;
    swarms.push({
      id: entry.name,
      title: (membersData && membersData.title) || entry.name,
      swarmDir,
      memberCount,
      mtimeMs,
    });
  }

  swarms.sort((a, b) => b.mtimeMs - a.mtimeMs);
  return swarms;
}

function resolveSwarmDir(requestedId) {
  const swarms = discoverSwarms();
  if (requestedId) {
    const exact = swarms.find((s) => s.id === requestedId);
    if (exact) return { active: exact, swarms };
  }
  const preferred = swarms.find((s) => s.id === DEFAULT_SWARM_ID);
  if (preferred) return { active: preferred, swarms };
  if (swarms.length > 0) return { active: swarms[0], swarms };
  return {
    active: {
      id: requestedId || DEFAULT_SWARM_ID,
      title: 'Swarm Bulunamadi',
      swarmDir: path.join(BRAIN_DIR, requestedId || DEFAULT_SWARM_ID, '.system_generated', 'swarm'),
      memberCount: 0,
      mtimeMs: 0,
    },
    swarms,
  };
}

function deriveMemberState(member) {
  if (!member || typeof member !== 'object') return 'stopped';
  if (member.killed) return 'killed';
  if (member.phase !== 'RUNNING') return 'stopped';
  if (member.wake_mode === 'working') return 'working';
  return 'waiting';
}

function buildStateSnapshot(requestedSwarmId) {
  const { active, swarms } = resolveSwarmDir(requestedSwarmId);
  const membersDoc = safeReadJson(path.join(active.swarmDir, 'members.json'), { title: active.title, members: {} });
  const planDoc = safeReadJson(path.join(active.swarmDir, 'plan.json'), null);
  const swarmMeta = safeReadJson(path.join(active.swarmDir, 'swarm.json'), null);
  const board = safeReadBoard(path.join(active.swarmDir, 'board.jsonl'), 120);

  const rawMembers = (membersDoc && membersDoc.members) || {};
  const members = Object.entries(rawMembers).map(([name, info]) => {
    const status = deriveMemberState(info);
    const taskText = planDoc && planDoc.tasks && planDoc.tasks[name] ? planDoc.tasks[name] : null;
    let lastMessage = null;
    for (let i = board.length - 1; i >= 0; i -= 1) {
      if (board[i].agent === name) {
        lastMessage = board[i];
        break;
      }
    }
    return {
      name,
      role: info.role || 'worker',
      status,
      wakeMode: info.wake_mode || 'mentions',
      phase: info.phase || 'UNKNOWN',
      model: info.applied_model || info.model || 'inherit',
      workspaceMode: info.workspace_mode || 'inherit',
      waitSince: info.wait_since || 0,
      lastReadSeq: info.last_read_seq || 0,
      conversationId: info.conversation_id || '',
      task: taskText,
      lastMessage,
    };
  });

  // Sort coordinator first, then alphabetical workers.
  members.sort((a, b) => {
    if (a.role === 'coordinator' && b.role !== 'coordinator') return -1;
    if (b.role === 'coordinator' && a.role !== 'coordinator') return 1;
    return a.name.localeCompare(b.name);
  });

  return {
    timestamp: new Date().toISOString(),
    activeSwarmId: active.id,
    swarmDir: active.swarmDir,
    title: (membersDoc && membersDoc.title) || active.title || 'Antigravity Swarm',
    meta: swarmMeta,
    plan: planDoc,
    members,
    board,
    availableSwarms: swarms.map((s) => ({
      id: s.id,
      title: s.title,
      memberCount: s.memberCount,
    })),
  };
}

function startServer(options) {
  const sseClients = new Set();
  const watchers = new Map();
  let lastPayloadBySwarm = new Map();

  function getCachedSnapshot(swarmId) {
    return JSON.stringify(buildStateSnapshot(swarmId));
  }

  function ensureWatching(swarmDir) {
    if (!swarmDir || watchers.has(swarmDir) || !fs.existsSync(swarmDir)) return;
    try {
      const watcher = fs.watch(swarmDir, { persistent: false }, () => {
        broadcastUpdates();
      });
      watchers.set(swarmDir, watcher);
    } catch {
      // Polling fallback below handles changes if fs.watch fails.
    }
  }

  function broadcastUpdates() {
    for (const client of sseClients) {
      const swarmId = client.swarmId || options.swarmId;
      const payload = getCachedSnapshot(swarmId);
      const prev = lastPayloadBySwarm.get(client.id);
      if (payload !== prev) {
        lastPayloadBySwarm.set(client.id, payload);
        try {
          client.res.write(`data: ${payload}\n\n`);
        } catch {
          sseClients.delete(client);
          lastPayloadBySwarm.delete(client.id);
        }
      }
    }
  }

  const pollTimer = setInterval(() => {
    const resolved = resolveSwarmDir(options.swarmId);
    ensureWatching(resolved.active.swarmDir);
    broadcastUpdates();
  }, 1000);
  pollTimer.unref();

  let clientCounter = 0;

  const server = http.createServer((req, res) => {
    const urlObj = new URL(req.url || '/', 'http://127.0.0.1');
    const requestedSwarmId = urlObj.searchParams.get('swarm') || options.swarmId;

    if (urlObj.pathname === '/api/health') {
      res.writeHead(200, { 'Content-Type': 'application/json; charset=utf-8' });
      res.end(JSON.stringify({ ok: true, brainDir: BRAIN_DIR }));
      return;
    }

    if (urlObj.pathname === '/api/state') {
      const snapshot = buildStateSnapshot(requestedSwarmId);
      ensureWatching(snapshot.swarmDir);
      res.writeHead(200, {
        'Content-Type': 'application/json; charset=utf-8',
        'Cache-Control': 'no-store',
      });
      res.end(JSON.stringify(snapshot));
      return;
    }

    if (urlObj.pathname === '/events') {
      res.writeHead(200, {
        'Content-Type': 'text/event-stream; charset=utf-8',
        'Cache-Control': 'no-cache, no-transform',
        Connection: 'keep-alive',
      });
      res.write('retry: 2000\n\n');

      clientCounter += 1;
      const client = { id: clientCounter, res, swarmId: requestedSwarmId };
      sseClients.add(client);

      const initial = getCachedSnapshot(requestedSwarmId);
      lastPayloadBySwarm.set(client.id, initial);
      res.write(`data: ${initial}\n\n`);

      const snapshot = JSON.parse(initial);
      ensureWatching(snapshot.swarmDir);

      req.on('close', () => {
        sseClients.delete(client);
        lastPayloadBySwarm.delete(client.id);
      });
      return;
    }

    if (urlObj.pathname === '/' || urlObj.pathname === '/index.html') {
      fs.readFile(HTML_PATH, 'utf8', (err, html) => {
        if (err) {
          res.writeHead(500, { 'Content-Type': 'text/plain; charset=utf-8' });
          res.end('index.html okunamadi: ' + err.message);
          return;
        }
        res.writeHead(200, {
          'Content-Type': 'text/html; charset=utf-8',
          'Cache-Control': 'no-store',
        });
        res.end(html);
      });
      return;
    }

    res.writeHead(404, { 'Content-Type': 'text/plain; charset=utf-8' });
    res.end('Not found');
  });

  function listenWithFallback(port, retriesLeft) {
    server.once('error', (err) => {
      if (err && err.code === 'EADDRINUSE' && retriesLeft > 0) {
        listenWithFallback(port + 1, retriesLeft - 1);
        return;
      }
      console.error('Sunucu baslatilamadi:', err);
      process.exit(1);
    });

    server.listen(port, '127.0.0.1', () => {
      const addr = server.address();
      const boundPort = typeof addr === 'object' && addr ? addr.port : port;
      const appUrl = `http://127.0.0.1:${boundPort}`;
      const resolved = resolveSwarmDir(options.swarmId);
      ensureWatching(resolved.active.swarmDir);
      console.log(`Sims Office canli izleyici calisiyor: ${appUrl}`);
      console.log(`Izlenen Swarm: ${resolved.active.title} (${resolved.active.id})`);
      if (options.openBrowser && process.platform === 'win32') {
        exec(`start "" "${appUrl}"`);
      }
    });
  }

  listenWithFallback(options.port, 10);
}

if (require.main === module) {
  startServer(parseArgs(process.argv.slice(2)));
}

module.exports = { buildStateSnapshot, discoverSwarms, deriveMemberState };
