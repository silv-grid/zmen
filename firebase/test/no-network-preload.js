// Preloaded into the seed script by seed.test.js: any attempt to open a
// connection or resolve a name prints a marker and aborts.
'use strict';
const dns = require('node:dns');
const net = require('node:net');

function trip(what) {
  process.stderr.write(`NETWORK-ATTEMPT ${what}\n`);
  process.exit(99);
}
globalThis.fetch = (url) => trip(`fetch ${url}`);
dns.lookup = (host) => trip(`dns ${host}`);
net.Socket.prototype.connect = function () {
  trip('socket');
};
