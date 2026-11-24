import test from 'node:test';
import assert from 'node:assert/strict';
import {validateRecord,transitions,newProductDraft,newVariantDraft,saveError} from '../app/management.ts';
const variant={product_id:'product',sku:'ZE-01',price:200000,stock:12,original_price:null};
test('Banner studio bounds copy, layouts and focal points',()=>{
 const banner={title:{en:'Fresh finds'},gradient:'ocean',starts_at:'2026-11-03T00:00:00Z',ends_at:'2026-12-03T00:00:00Z',layout:'background',destination:'offers',image_fit:'contain',image_position_x:70,image_position_y:25};
 assert.equal(validateRecord('banners',banner),null);
 for(const invalid of [{title:{en:'x'.repeat(61)}},{cta_label:{en:'x'.repeat(23)}},{image_position_x:101},{image_position_y:1.5},{layout:'other'},{destination:'external'},{image_fit:'stretch'}])assert.ok(validateRecord('banners',{...banner,...invalid}));
});
test('Coupon usage caps accept unlimited or positive whole counts',()=>{
 const code={code:'LIMIT10',percent:10,minimum:0,starts_at:'2026-11-02T00:00:00Z',ends_at:'2026-11-03T00:00:00Z'};
 for(const max_uses of [null,1,100])assert.equal(validateRecord('coupons',{...code,max_uses}),null);
 for(const max_uses of [0,-1,1.5,1000000001])assert.match(validateRecord('coupons',{...code,max_uses}),/Maximum redemptions/);
});
test('Gift campaigns require a title, claim details and a valid availability period',()=>{
 const gift={title:{en:'Gift'},description:{en:'Visit our store to receive it'},starts_at:'2026-11-02T00:00:00Z',ends_at:'2026-11-03T00:00:00Z'};
 assert.equal(validateRecord('customer_gifts',gift),null);
 assert.match(validateRecord('customer_gifts',{...gift,description:{en:''}}),/details/);
 assert.match(validateRecord('customer_gifts',{...gift,ends_at:gift.starts_at}),/dates/);
 assert.match(validateRecord('customer_gifts',{...gift,image_url:'javascript:alert(1)'}),/HTTP/);
});
test('Search metadata accepts supported conditions and bounds brand length',()=>{
 const product={slug:'test',name:{en:'Test'},brand:'Gainward',condition:'used'};
 assert.equal(validateRecord('products',product),null);
 assert.match(validateRecord('products',{...product,condition:'broken'}),/condition/);
 assert.match(validateRecord('products',{...product,brand:'x'.repeat(101)}),/Brand/);
});
test('successive creation forms do not reuse slugs or SKUs',()=>{
 const first=newProductDraft('first'),second=newProductDraft('second');
 assert.notEqual(first.slug,second.slug);assert.equal(first.active,false);
 assert.notEqual(newVariantDraft('product','first').sku,newVariantDraft('product','second').sku);
 assert.equal(newVariantDraft('product','first').price,null);
 assert.equal(newVariantDraft('product','first').product_id,'product');
});
test('duplicate constraints become actionable messages',()=>{
 assert.match(saveError({code:'23505',message:'products_slug_key'}),/product link/);
 assert.match(saveError({code:'23505',message:'product_variants_sku_key'}),/SKU/);
});
test('whole dinar pricing and stock reject unsafe values',()=>{
 for(const price of [-1,0,1.5,NaN,1000000001])assert.ok(validateRecord('product_variants',{...variant,price}));
 for(const stock of [-1,0.5,NaN])assert.ok(validateRecord('product_variants',{...variant,stock}));
 assert.equal(validateRecord('product_variants',variant),null);
});
test('earlier price remains optional and cannot undercut current price',()=>{
 assert.equal(validateRecord('product_variants',{...variant,original_price:250000}),null);
 assert.ok(validateRecord('product_variants',{...variant,original_price:150000}));
});
test('new variants need a product and SKU',()=>{
 assert.ok(validateRecord('product_variants',{...variant,product_id:''}));
 assert.ok(validateRecord('product_variants',{...variant,sku:' '}));
});
test('product name, slug and image URLs are validated',()=>{
 const p={name:{en:'Graphics card'},slug:'graphics-card',image_url:'https://example.com/card.jpg'};
 assert.equal(validateRecord('products',p),null);
 assert.ok(validateRecord('products',{...p,name:{ar:'بطاقة'}}));
 assert.ok(validateRecord('products',{...p,slug:'bad slug'}));
 assert.ok(validateRecord('products',{...p,image_url:'javascript:alert(1)'}));
});
test('order actions follow fulfillment sequence and terminal states',()=>{
 assert.deepEqual(transitions.placed,['confirmed','cancelled']);
 assert.ok(!transitions.placed.includes('delivered'));
 assert.deepEqual(transitions.delivered,['returned']);
 assert.equal(transitions.refunded,undefined);
});

test('Banner dates, gradient and artwork URL are validated',()=>{
 const b={title:{en:'Campaign'},gradient:'ocean',starts_at:'2026-11-01T00:00:00Z',ends_at:'2026-12-01T00:00:00Z',image_url:null};
 assert.equal(validateRecord('banners',b),null);
 assert.ok(validateRecord('banners',{...b,gradient:'invalid'}));
 assert.ok(validateRecord('banners',{...b,ends_at:b.starts_at}));
 assert.ok(validateRecord('banners',{...b,image_url:'javascript:alert(1)'}));
});

test('Discount code editor validates percentages, minimums and dates',()=>{
 const code={code:'SAVE10',percent:10,minimum:25000,starts_at:'2026-11-01T00:00:00Z',ends_at:'2026-12-01T00:00:00Z',active:true};
 assert.equal(validateRecord('coupons',code),null);
 for(const percent of [0,71,2.5,null])assert.match(validateRecord('coupons',{...code,percent}),/percentage/);
 for(const minimum of [-1,1.5,null])assert.match(validateRecord('coupons',{...code,minimum}),/Minimum/);
 assert.match(validateRecord('coupons',{...code,code:'bad code'}),/uppercase/);
 assert.match(validateRecord('coupons',{...code,ends_at:code.starts_at}),/dates/);
 assert.match(saveError({code:'23505',message:'coupons_pkey'}),/discount code/);
});

test('Driver editor rejects missing names and invalid contact numbers',()=>{
 assert.equal(validateRecord('delivery_drivers',{name:'Test Driver',phone:'07501234567'}),null);
 assert.match(validateRecord('delivery_drivers',{name:'',phone:''}),/driver name/);
 assert.match(validateRecord('delivery_drivers',{name:'Driver',phone:'123'}),/phone/);
});
