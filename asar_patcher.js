'use strict';

// Ensure Node inside Electron (ELECTRON_RUN_AS_NODE=1) treats .asar as a normal binary file.
process.noAsar = true;

const fs = require('fs');
const path = require('path');
const crypto = require('crypto');

const BLOCK_SIZE = 4194304; // 4 MiB, matching @electron/asar integrity blockSize
const BANNER = '\r\n\r\n/* AGY Meme Composer Injector */\r\n';
const BANNER_MARKER = '/* AGY Meme Composer Injector */';
const TARGET_REL = 'dist/preload.js';

function readAsar(asarPath) {
  const fd = fs.openSync(asarPath, 'r');
  try {
    const hdr = Buffer.alloc(16);
    if (fs.readSync(fd, hdr, 0, 16, 0) !== 16 || hdr.readUInt32LE(0) !== 4) {
      throw new Error('无效的 ASAR 文件头: ' + asarPath);
    }
    const p1 = hdr.readUInt32LE(4);
    const jsonLen = hdr.readUInt32LE(12);
    const dataStart = 8 + p1;
    const rawJson = Buffer.alloc(jsonLen);
    if (fs.readSync(fd, rawJson, 0, jsonLen, 16) !== jsonLen) {
      throw new Error('ASAR 元数据头不完整: ' + asarPath);
    }
    const header = JSON.parse(rawJson.toString('utf8'));
    return { header, dataStart };
  } finally {
    fs.closeSync(fd);
  }
}

function getEntry(header, relPath) {
  const parts = relPath.split('/').filter(Boolean);
  let cur = header;
  for (const part of parts) {
    if (!cur || !cur.files || !Object.prototype.hasOwnProperty.call(cur.files, part)) {
      return null;
    }
    cur = cur.files[part];
  }
  return cur;
}

function readEntryBuffer(asarPath, parsed, relPath) {
  const entry = getEntry(parsed.header, relPath);
  if (!entry || entry.files || entry.unpacked || entry.offset === undefined) {
    return null;
  }
  const buf = Buffer.alloc(entry.size);
  const fd = fs.openSync(asarPath, 'r');
  try {
    const n = fs.readSync(fd, buf, 0, entry.size, parsed.dataStart + Number(entry.offset));
    if (n !== entry.size) {
      throw new Error('读取 ASAR 内部文件不完整: ' + relPath);
    }
  } finally {
    fs.closeSync(fd);
  }
  return buf;
}

function computeIntegrity(buf) {
  const hash = crypto.createHash('sha256').update(buf).digest('hex');
  const blocks = [];
  if (buf.length === 0) {
    blocks.push(hash);
  } else {
    for (let off = 0; off < buf.length; off += BLOCK_SIZE) {
      const end = Math.min(buf.length, off + BLOCK_SIZE);
      blocks.push(crypto.createHash('sha256').update(buf.subarray(off, end)).digest('hex'));
    }
  }
  return { algorithm: 'SHA256', hash, blockSize: BLOCK_SIZE, blocks };
}

function stripBanner(text) {
  const exact = text.indexOf(BANNER);
  if (exact !== -1) return text.slice(0, exact);
  return text.replace(/(?:\r?\n\r?\n)?\/\* AGY Meme Composer Injector \*\/[\s\S]*$/, '');
}

function getAsarAppVersion(asarPath, parsed) {
  try {
    const pkgBuf = readEntryBuffer(asarPath, parsed, 'package.json');
    if (!pkgBuf) return null;
    return JSON.parse(pkgBuf.toString('utf8')).version || null;
  } catch {
    return null;
  }
}

function collectPackedEntries(node, prefix, out) {
  if (!node) return;
  if (node.files) {
    for (const [k, v] of Object.entries(node.files)) {
      collectPackedEntries(v, prefix ? prefix + '/' + k : k, out);
    }
  } else if (!node.unpacked && node.offset !== undefined) {
    out.push({ path: prefix, node, oldOffset: Number(node.offset), oldSize: node.size });
  }
}

function repackAsar(srcAsarPath, parsed, targetRelPath, newTargetBuf, outPath) {
  const newHeader = JSON.parse(JSON.stringify(parsed.header));
  const packed = [];
  collectPackedEntries(newHeader, '', packed);
  packed.sort((a, b) => a.oldOffset - b.oldOffset);

  let foundTarget = false;
  let cursor = 0;
  for (const item of packed) {
    if (item.path === targetRelPath) {
      foundTarget = true;
      item.node.size = newTargetBuf.length;
      item.node.offset = String(cursor);
      item.node.integrity = computeIntegrity(newTargetBuf);
      cursor += newTargetBuf.length;
    } else {
      item.node.offset = String(cursor);
      cursor += item.oldSize;
    }
  }
  if (!foundTarget) {
    throw new Error('ASAR 中未找到目标文件: ' + targetRelPath);
  }

  const jsonBuf = Buffer.from(JSON.stringify(newHeader), 'utf8');
  const padLen = (4 - (jsonBuf.length % 4)) % 4;
  const alignedLen = jsonBuf.length + padLen;
  const hdrBuf = Buffer.alloc(16);
  hdrBuf.writeUInt32LE(4, 0);
  hdrBuf.writeUInt32LE(alignedLen + 8, 4);
  hdrBuf.writeUInt32LE(alignedLen + 4, 8);
  hdrBuf.writeUInt32LE(jsonBuf.length, 12);
  const padBuf = Buffer.alloc(padLen, 0);

  const srcFd = fs.openSync(srcAsarPath, 'r');
  const dstFd = fs.openSync(outPath, 'w');
  try {
    fs.writeSync(dstFd, hdrBuf);
    fs.writeSync(dstFd, jsonBuf);
    if (padLen > 0) fs.writeSync(dstFd, padBuf);

    const copyBuf = Buffer.allocUnsafe(1048576);
    for (const item of packed) {
      if (item.path === targetRelPath) {
        fs.writeSync(dstFd, newTargetBuf);
      } else {
        let remaining = item.oldSize;
        let readPos = parsed.dataStart + item.oldOffset;
        while (remaining > 0) {
          const chunk = Math.min(remaining, copyBuf.length);
          const n = fs.readSync(srcFd, copyBuf, 0, chunk, readPos);
          if (n !== chunk) throw new Error('复制 ASAR 文件失败: ' + item.path);
          fs.writeSync(dstFd, copyBuf, 0, n);
          readPos += n;
          remaining -= n;
        }
      }
    }
  } finally {
    fs.closeSync(srcFd);
    fs.closeSync(dstFd);
  }
  return { expectedTotalSize: 16 + alignedLen + cursor, packedCount: packed.length };
}

function verifyAsarArchive(asarPath, expectPatched) {
  const parsed = readAsar(asarPath);
  const packed = [];
  collectPackedEntries(parsed.header, '', packed);
  packed.sort((a, b) => a.oldOffset - b.oldOffset);

  let cursor = 0;
  for (const item of packed) {
    if (item.oldOffset !== cursor) {
      throw new Error(`ASAR 偏移连续性校验失败 (${item.path}: expected ${cursor}, got ${item.oldOffset})`);
    }
    cursor += item.oldSize;
  }

  const stat = fs.statSync(asarPath);
  if (stat.size !== parsed.dataStart + cursor) {
    throw new Error(`ASAR 文件总长度校验失败 (expected ${parsed.dataStart + cursor}, got ${stat.size})`);
  }

  for (const checkPath of ['package.json', 'dist/main.js', TARGET_REL]) {
    const entry = getEntry(parsed.header, checkPath);
    if (!entry) continue;
    const buf = readEntryBuffer(asarPath, parsed, checkPath);
    if (entry.integrity && entry.integrity.hash) {
      const actual = crypto.createHash('sha256').update(buf).digest('hex');
      if (actual !== entry.integrity.hash) {
        throw new Error(`ASAR SHA-256 校验失败: ${checkPath}`);
      }
    }
    if (checkPath === TARGET_REL && expectPatched !== null) {
      const hasBanner = buf.toString('utf8').includes(BANNER_MARKER);
      if (Boolean(expectPatched) !== hasBanner) {
        throw new Error(`dist/preload.js 注入状态校验失败 (expected=${expectPatched}, actual=${hasBanner})`);
      }
    }
  }

  return { packedCount: packed.length, totalBytes: stat.size };
}

function atomicReplace(tmpPath, targetPath) {
  try {
    fs.renameSync(tmpPath, targetPath);
  } catch (err) {
    try { if (fs.existsSync(tmpPath)) fs.unlinkSync(tmpPath); } catch {}
    if (err && (err.code === 'EPERM' || err.code === 'EBUSY' || err.code === 'EACCES')) {
      throw new Error(`无法替换 ${targetPath} (${err.code})，可能被正在运行的 Antigravity 或安全软件占用。请先完全退出 Antigravity 后重试。`);
    }
    throw err;
  }
}

function runPatch(asarPath, backupPath, injectorPath) {
  const currentParsed = readAsar(asarPath);
  const currentPreloadBuf = readEntryBuffer(asarPath, currentParsed, TARGET_REL);
  if (!currentPreloadBuf) {
    throw new Error('app.asar 中缺少 dist/preload.js');
  }
  const currentPreloadText = currentPreloadBuf.toString('utf8');
  const currentMainText = readEntryBuffer(asarPath, currentParsed, 'dist/main.js')?.toString('utf8') || '';
  const hasSiblingPatch = currentPreloadText.includes('/* === BEGIN AGY_') || currentMainText.includes('/* === BEGIN AGY_');
  const currentVer = getAsarAppVersion(asarPath, currentParsed);
  const injectorText = fs.readFileSync(injectorPath, 'utf8');

  let cleanPreloadText = null;
  let backupAction = '保留已有干净备份';

  if (!currentPreloadText.includes(BANNER_MARKER)) {
    if (!hasSiblingPatch) {
      // Current app.asar is unpatched (fresh install or newly auto-updated by AGY): refresh backup.
      fs.copyFileSync(asarPath, backupPath);
      backupAction = '已创建/刷新原版备份';
    } else {
      backupAction = '检测到其他插件补丁，保留共存并直接追加';
    }
    cleanPreloadText = currentPreloadText;
  } else {
    // Already patched: prefer clean backup only when its version matches and no sibling patch is active.
    if (!hasSiblingPatch && fs.existsSync(backupPath)) {
      try {
        const bakParsed = readAsar(backupPath);
        const bakVer = getAsarAppVersion(backupPath, bakParsed);
        const bakPreload = readEntryBuffer(backupPath, bakParsed, TARGET_REL)?.toString('utf8') || '';
        if (bakVer === currentVer && bakPreload && !bakPreload.includes(BANNER_MARKER)) {
          cleanPreloadText = bakPreload;
        }
      } catch {}
    }
    if (cleanPreloadText === null) {
      cleanPreloadText = stripBanner(currentPreloadText);
      backupAction = hasSiblingPatch
        ? '保留其他插件补丁并刷新 AGY Meme 区块'
        : '从当前 preload 剥离旧补丁并重打';
    }
  }

  const patchedBuf = Buffer.from(cleanPreloadText + BANNER + injectorText, 'utf8');
  const tmpPath = asarPath + '.agymeme_tmp.' + process.pid;
  repackAsar(asarPath, currentParsed, TARGET_REL, patchedBuf, tmpPath);
  const verified = verifyAsarArchive(tmpPath, true);
  atomicReplace(tmpPath, asarPath);

  console.log(JSON.stringify({
    action: 'patch',
    version: currentVer || 'unknown',
    backupAction,
    cleanPreloadBytes: Buffer.byteLength(cleanPreloadText, 'utf8'),
    patchedPreloadBytes: patchedBuf.length,
    packedCount: verified.packedCount,
    asarTotalBytes: verified.totalBytes
  }));
}

function runUnpatch(asarPath, backupPath) {
  const currentParsed = readAsar(asarPath);
  const currentPreloadBuf = readEntryBuffer(asarPath, currentParsed, TARGET_REL);
  if (!currentPreloadBuf) {
    throw new Error('app.asar 中缺少 dist/preload.js');
  }
  const currentPreloadText = currentPreloadBuf.toString('utf8');
  const currentMainText = readEntryBuffer(asarPath, currentParsed, 'dist/main.js')?.toString('utf8') || '';
  const hasSiblingPatch = currentPreloadText.includes('/* === BEGIN AGY_') || currentMainText.includes('/* === BEGIN AGY_');
  const currentVer = getAsarAppVersion(asarPath, currentParsed);

  if (!currentPreloadText.includes(BANNER_MARKER)) {
    console.log(JSON.stringify({ action: 'unpatch', status: 'already_clean', version: currentVer || 'unknown' }));
    return;
  }

  const tmpPath = asarPath + '.agymeme_tmp.' + process.pid;
  let method = 'strip_banner';

  if (!hasSiblingPatch && fs.existsSync(backupPath)) {
    try {
      const bakParsed = readAsar(backupPath);
      const bakVer = getAsarAppVersion(backupPath, bakParsed);
      const bakPreload = readEntryBuffer(backupPath, bakParsed, TARGET_REL)?.toString('utf8') || '';
      if (bakVer === currentVer && bakPreload && !bakPreload.includes(BANNER_MARKER)) {
        fs.copyFileSync(backupPath, tmpPath);
        verifyAsarArchive(tmpPath, false);
        method = 'restored_backup';
      }
    } catch {}
  }

  if (method === 'strip_banner') {
    const cleanBuf = Buffer.from(stripBanner(currentPreloadText), 'utf8');
    repackAsar(asarPath, currentParsed, TARGET_REL, cleanBuf, tmpPath);
    verifyAsarArchive(tmpPath, false);
  }

  atomicReplace(tmpPath, asarPath);
  console.log(JSON.stringify({ action: 'unpatch', status: method, version: currentVer || 'unknown' }));
}

function main() {
  const mode = process.env.AGYM_MODE || process.argv[2];
  const asarPath = process.env.AGYM_ASAR || process.argv[3];
  const backupPath = process.env.AGYM_BACKUP || process.argv[4];
  const injectorPath = process.env.AGYM_INJECTOR || process.argv[5];

  if (mode === 'patch') {
    runPatch(asarPath, backupPath, injectorPath);
  } else if (mode === 'unpatch') {
    runUnpatch(asarPath, backupPath);
  } else if (mode === 'verify') {
    const expect = process.env.AGYM_EXPECT === '1' ? true : process.env.AGYM_EXPECT === '0' ? false : null;
    console.log(JSON.stringify(verifyAsarArchive(asarPath, expect)));
  } else {
    throw new Error('未知操作模式: ' + mode);
  }
}

try {
  main();
} catch (err) {
  console.error(err && err.message ? err.message : String(err));
  process.exit(1);
}
