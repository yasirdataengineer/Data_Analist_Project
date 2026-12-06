#!/usr/bin/env node
// Print the value of KEY from a .env file (empty if missing). Usage: node scripts/get-env.js KEY [file]
const fs = require('fs');

const [key, file = '.env'] = process.argv.slice(2);
if (!fs.existsSync(file)) process.exit(0);
const line = fs.readFileSync(file, 'utf8').split('\n').find((l) => l.startsWith(`${key}=`));
if (line) process.stdout.write(line.slice(key.length + 1));
