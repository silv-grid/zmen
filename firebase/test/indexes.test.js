// Firestore indexes file (ELE-127). Needs no emulator: it only reads the JSON.
'use strict';

const { describe, it } = require('node:test');
const assert = require('node:assert');
const indexes = require('../firestore.indexes.json');

describe('firestore.indexes.json', () => {
  it('has only composite indexes with at least 2 fields', () => {
    // A real deploy rejects a one-field composite index with HTTP 400 ("this
    // index is not necessary"); single-field indexes are automatic and are
    // configured through fieldOverrides instead.
    for (const index of indexes.indexes) {
      assert.ok(
        index.fields.length >= 2,
        `${index.collectionGroup} index on ${index.fields.map((f) => f.fieldPath).join(', ')} has fewer than 2 fields`,
      );
    }
  });
});
