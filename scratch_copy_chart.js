const fs = require('fs');
const path = require('path');

const src = `C:\\Users\\Amit_Jha\\.gemini\\antigravity\\brain\\b7e74b1f-98d4-46db-9ed5-74f405420aee\\.system_generated\\steps\\1002\\content.md`;
const content = fs.readFileSync(src, 'utf8');

// Strip the first few lines of markdown metadata
const lines = content.split('\n');
const jsCode = lines.slice(4).join('\n');

const dest = path.join('g:', 'Invixium', 'Invixium-Amitdev', 'force-app', 'main', 'default', 'staticresources', 'chartjs.js');
fs.writeFileSync(dest, jsCode, 'utf8');
console.log('Successfully written chartjs.js!');
