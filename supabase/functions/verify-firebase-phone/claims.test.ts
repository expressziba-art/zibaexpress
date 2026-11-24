import {test} from 'node:test';
import assert from 'node:assert/strict';
import {verifiedPhone} from './claims.ts';
const now = 1800000000;
const valid = {sub:'test-user', firebase:{sign_in_provider:'phone'}, auth_time:now, phone_number:'+12025550123'};
test('recent phone ownership proof is accepted', () => assert.equal(verifiedPhone(valid, now), valid.phone_number));
for (const [name, changes] of Object.entries({
  'email sign-in': {firebase:{sign_in_provider:'password'}},
  'stale proof': {auth_time:now-301},
  'future proof': {auth_time:now+31},
  'missing timestamp': {auth_time:undefined},
  'missing identity': {sub:''},
  'invalid number': {phone_number:'07701234567'},
  'missing number': {phone_number:undefined},
})) test('rejects '+name, () => assert.equal(verifiedPhone({...valid,...changes},now),null));
