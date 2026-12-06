#!/usr/bin/env node
// Set or replace KEY=VALUE in a .env file, keeping every other line as it is.
// Usage: node scripts/set-env.js KEY VALUE [path/to/.env]
// (Used by the Mac scripts instead of sed, whose -i flag differs between macOS and Linux.)
const fs = require('fs');

const [key, value, file = '.env'] = process.argv.slice(2);
if (!/^[A-Z][A-Z0-9_]*$/.test(key || '') || value === undefined) {
  console.error('Usage: node scripts/set-env.js KEY VALUE [file]');
  process.exit(1);
}
if (/[\r\n]/.test(value)) {
  console.error(`${key}: value must be a single line`);
  process.exit(1);
}

const lines = fs.existsSync(file) ? fs.readFileSync(file, 'utf8').split('\n') : [];
const line = `${key}=${value}`;
const i = lines.findIndex((l) => l.startsWith(`${key}=`));
if (i >= 0) lines[i] = line;
else {
  if (lines.length && lines[lines.length - 1] === '') lines.pop();
  lines.push(line, '');
}
fs.writeFileSync(file, lines.join('\n'), { mode: 0o600 });
