import test from 'node:test';
import assert from 'node:assert/strict';
import {unreadOrders} from '../app/order-notifications.ts';
const rows=[{id:'newer',created_at:'2026-11-02T12:02:00Z'},{id:'older',created_at:'2026-11-02T12:01:00+00:00'},{id:'past',created_at:'2026-11-02T11:59:00Z'}];
test('Reading one order hides it without clearing other unread orders',()=>{
 const seen='2026-11-02T12:00:00Z';
 assert.equal(unreadOrders(rows,seen,[]).length,2);
 assert.deepEqual(unreadOrders(rows,seen,['newer']).map(x=>x.id),['older']);
 assert.equal(unreadOrders(rows,seen,['newer','older']).length,0);
 assert.equal(unreadOrders(rows,'2026-11-02T12:02:00Z',[]).length,0);
});
test('Persisted read IDs survive polling while later orders still appear',()=>{
 const saved=JSON.parse(JSON.stringify(['newer']));
 assert.deepEqual(unreadOrders([...rows,{id:'latest',created_at:'2026-11-02T12:03:00Z'}],'2026-11-02T12:00:00Z',saved).map(x=>x.id),['older','latest']);
});

test('Order and return notifications remain independently readable',()=>{
 const created_at='2026-11-02T12:01:00Z';
 const mixed=[{id:'order-1',created_at,kind:'order'},{id:'return:request-1',created_at,kind:'return'}];
 assert.deepEqual(unreadOrders(mixed,'2026-11-02T12:00:00Z',['order-1']).map(x=>x.kind),['return']);
 assert.deepEqual(unreadOrders(mixed,'2026-11-02T12:00:00Z',['return:request-1']).map(x=>x.kind),['order']);
});

test('Low stock includes five and zero, excludes six and unpublished variants',async()=>{
 const {isLowStock,stockAlertId}=await import('../app/order-notifications.ts');
 assert.equal(isLowStock(5),true);assert.equal(isLowStock(0),true);assert.equal(isLowStock(6),false);
 assert.equal(isLowStock(3,false),false);assert.equal(isLowStock(3,true,false),false);
 assert.equal(isLowStock(-1),false);
 assert.notEqual(stockAlertId('variant',5),stockAlertId('variant',4));
});
