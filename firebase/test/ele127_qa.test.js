// QA2 for ELE-127: runs the real indexes.test.js against crafted indexes files
// in a temporary folder, so the check is proven to reject a one-field
// composite index. Needs no emulator.
'use strict';

const { describe, it, after } = require('node:test');
const assert = require('node:assert');
const fs = require('node:fs');
const os = require('node:os');
const path = require('node:path');
const { spawnSync } = require('node:child_process');

const realTest = path.join(__dirname, 'indexes.test.js');
const dirs = [];

/** Runs indexes.test.js next to an indexes file holding [content]. */
function runIndexesTest(content) {
  const dir = fs.mkdtempSync(path.join(os.tmpdir(), 'ele127-'));
  dirs.push(dir);
  fs.mkdirSync(path.join(dir, 'test'));
  fs.copyFileSync(realTest, path.join(dir, 'test', 'indexes.test.js'));
  fs.writeFileSync(
    path.join(dir, 'firestore.indexes.json'),
    JSON.stringify(content),
  );
  // Without NODE_TEST_CONTEXT the child runs as its own test runner and its
  // exit code reflects its result, instead of reporting to this one.
  const env = { ...process.env };
  delete env.NODE_TEST_CONTEXT;
  return spawnSync(process.execPath, ['--test', 'test/indexes.test.js'], {
    cwd: dir,
    encoding: 'utf8',
    env,
  });
}

const field = (fieldPath, order = 'DESCENDING') => ({ fieldPath, order });

describe('ELE-127 indexes check (QA2)', () => {
  after(() => {
    for (const dir of dirs) fs.rmSync(dir, { recursive: true, force: true });
  });

  it('the committed file declares no composite indexes', () => {
    const indexes = require('../firestore.indexes.json');
    assert.deepStrictEqual(indexes.indexes, []);
    assert.deepStrictEqual(indexes.fieldOverrides, []);
  });

  it('rejects the one-field history index that a real deploy refuses', () => {
    const result = runIndexesTest({
      indexes: [
        {
          collectionGroup: 'history',
          queryScope: 'COLLECTION',
          fields: [field('createdAt')],
        },
      ],
      fieldOverrides: [],
    });
    assert.notStrictEqual(result.status, 0, result.stdout);
    assert.match(result.stdout, /history index on createdAt has fewer than 2 fields/);
  });

  it('rejects a one-field index even when a valid one comes first', () => {
    const result = runIndexesTest({
      indexes: [
        {
          collectionGroup: 'history',
          queryScope: 'COLLECTION',
          fields: [field('resultBadge', 'ASCENDING'), field('createdAt')],
        },
        { collectionGroup: 'tests', queryScope: 'COLLECTION', fields: [field('score')] },
      ],
      fieldOverrides: [],
    });
    assert.notStrictEqual(result.status, 0, result.stdout);
    assert.match(result.stdout, /tests index on score/);
  });

  it('rejects an index with no fields', () => {
    const result = runIndexesTest({
      indexes: [{ collectionGroup: 'history', queryScope: 'COLLECTION', fields: [] }],
      fieldOverrides: [],
    });
    assert.notStrictEqual(result.status, 0, result.stdout);
  });

  it('accepts an empty list and a real two-field composite index', () => {
    assert.strictEqual(runIndexesTest({ indexes: [], fieldOverrides: [] }).status, 0);
    const result = runIndexesTest({
      indexes: [
        {
          collectionGroup: 'history',
          queryScope: 'COLLECTION',
          fields: [field('resultBadge', 'ASCENDING'), field('createdAt')],
        },
      ],
      fieldOverrides: [],
    });
    assert.strictEqual(result.status, 0, result.stdout);
  });

  it('the history query needs only the automatic single-field index', () => {
    const repo = fs.readFileSync(
      path.join(
        __dirname,
        '../../apps/mobile/lib/data/repositories/pro_assessment_repository.dart',
      ),
      'utf8',
    );
    // One orderBy and no where(): Firestore serves it from the automatic
    // single-field index on createdAt, so no composite index is needed.
    assert.strictEqual((repo.match(/\.orderBy\(/g) || []).length, 1);
    assert.match(repo, /\.orderBy\('createdAt', descending: true\)/);
    assert.doesNotMatch(repo, /\.where\(/);
  });
});
