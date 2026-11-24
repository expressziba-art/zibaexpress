'use client';
import {useAdminLanguage,LanguageSettings,AdminText} from './admin-language';
import SellerOrderActions, {type SellerOrderProgress} from './seller-order-actions';
import SellerProductReview from './seller-product-review';
import {useEffect,useRef,useState} from 'react';
import {createClient,type SupabaseClient} from '@supabase/supabase-js';
import {transitions,validateRecord,newProductDraft,newVariantDraft,saveError} from './management';
import {bannerStyles,bannerBackground} from './banner-styles';
import BannerEditor,{BannerPreview} from './banner-editor';
import ReturnsPanel from './returns-panel';
import ProductMedia from './product-media';
import OrderBell from './order-bell';
import BuyerHelp from './buyer-help';
import ReviewQueue from './review-queue';
import OrderPackages from './order-packages';
import DeliveryEditor from './delivery-editor';
import SellerPickups from './seller-pickups';
import SellerWallet from './seller-wallet';
import NotificationSettings from './notification-settings';
import SellerOverview from './seller-overview';
import StudioOverview,{StudioIcon} from './studio-overview';
import {isLowStock} from './order-notifications';

type Row=Record<string,unknown>;
type Order={seller_order_management?:SellerOrderProgress[];seller_order_preparations?:{seller_id:string;ready_at:string}[];id:string;number:number;status:string;total:number;subtotal?:number;discount?:number;delivery_fee?:number;created_at:string;address:Row;delivery_driver_id?:string|null;delivery_details?:{driver_name?:string;driver_phone?:string;courier?:string;tracking_number?:string;estimated_date?:string|null;customer_note?:string};order_items?:{id:string;name:Record<string,string>;quantity:number;unit_price:number;attributes:Row}[];order_status_history?:{id:string;status:string;created_at:string}[]};
type Category={id:string;name:Record<string,string>;active:boolean};
type Product={id:string;slug:string;name:Record<string,string>;category_id?:string|null;image_url?:string|null;active:boolean;featured:boolean;product_variants:{id:string;product_id?:string;sku:string;price:number;original_price?:number|null;stock:number;active?:boolean}[]};
const states=['placed','confirmed','preparing','shipped','out_for_delivery','delivered','cancelled','failed_delivery','returned','refunded'];
const money=(v:number)=>new Intl.NumberFormat('en-IQ',{style:'currency',currency:'IQD',maximumFractionDigits:0}).format(v);
const label=(s:string)=>s.replaceAll('_',' ');
const demoOrders:Order[]=Array.from({length:8},(_,i)=>({id:`demo-${i}`,number:1048-i,status:['placed','preparing','shipped','delivered'][i%4],total:[89000,45000,128000,32000,67000,94500,25000,156000][i],created_at:'2026-10-29T09:00:00Z',address:{full_name:'Sample customer',city:['Erbil','Sulaymaniyah','Duhok'][i%3]}}));
const demoProducts:Product[]=[['Everyday wireless headphones','ZE-AUDIO-01',89000,24],['Soft-touch everyday tote','ZE-BAG-01',45000,8],['Ceramic coffee ritual set','ZE-HOME-01',32000,3]].map((p,i)=>({id:`demo-${i}`,slug:`sample-${i}`,name:{en:String(p[0])},active:true,featured:true,product_variants:[{id:`variant-${i}`,sku:String(p[1]),price:Number(p[2]),stock:Number(p[3])}]}));
let browserClient:SupabaseClient|null=null;
function makeClient():SupabaseClient|null{if(typeof window==='undefined')return null;const url=process.env.NEXT_PUBLIC_SUPABASE_URL,key=process.env.NEXT_PUBLIC_SUPABASE_PUBLISHABLE_KEY;if(url&&key&&!browserClient)browserClient=createClient(url,key,{auth:{storageKey:'zibaexpress-admin-session'}});return browserClient;}
const templates:Record<string,Row>={
 products:{slug:'new-product',category_id:null,name:{en:'New product',ar:'منتج جديد',ckb:'کاڵای نوێ'},description:{en:'Product description',ar:'',ckb:''},keywords:'',active:false,featured:false,image_url:null},
 product_variants:{product_id:'',sku:'ZE-NEW-01',attributes:{color:'Natural'},price:25000,original_price:null,stock:10,active:true},
 categories:{slug:'new-category',name:{en:'New category',ar:'فئة جديدة',ckb:'پۆلی نوێ'},position:10,active:true},
 banners:{title:{en:'A little everyday joy',ar:'سعادة كل يوم',ckb:'خۆشی ڕۆژانە'},subtitle:{en:'Discover something new',ar:'',ckb:''},gradient:'purple',image_url:null,category_id:null,starts_at:'2026-10-29T00:00:00Z',ends_at:'2026-12-31T23:59:59Z',active:true},
 customer_gifts:{title:{en:'',ar:'',ckb:''},description:{en:'',ar:'',ckb:''},image_url:null,starts_at:'2026-11-02T00:00:00Z',ends_at:'2026-12-02T00:00:00Z',active:false},
 coupons:{once_per_customer:true,max_uses:null,show_in_offers:false,code:'WELCOME10',percent:10,minimum:50000,starts_at:'2026-10-29T00:00:00Z',ends_at:'2026-12-31T23:59:59Z',active:true},
 delivery_drivers:{name:'',phone:'',active:true},
 delivery_zones:{governorate:'Erbil',city:'Erbil',fee:5000,eta_min_days:null,eta_max_days:null,active:true},
};
function RecordFields({value,onChange,products,categories,hideActive=false,activeLabel='Active'}:{value:Row;onChange:(v:Row)=>void;products:Product[];categories:Category[];hideActive?:boolean;activeLabel?:string}){
 return <div className="formgrid">{Object.entries(value).filter(([k])=>!['id','created_at'].includes(k)&&!(hideActive&&k==='active')).map(([key,v])=>{
 const set=(next:unknown)=>onChange({...value,[key]:next});
 if(key==='once_per_customer')return <label key={key}>One use per customer<input type="checkbox" checked={Boolean(v)} onChange={e=>set(e.target.checked)}/></label>;
 if(key==='max_uses')return <label key={key}>Maximum total redemptions (optional)<input type="number" min="1" max="1000000000" step="1" placeholder="Unlimited" value={v===null?'':String(v??'')} onChange={e=>set(e.target.value===''?null:Number(e.target.value))}/></label>;
 if(key==='show_in_offers')return <label key={key}>Show in customer Gifts &amp; Offers<input type="checkbox" checked={Boolean(v)} onChange={e=>set(e.target.checked)}/></label>;
 if(key==='code')return <label key={key}>Discount code<input required maxLength={32} value={String(v??'')} onChange={e=>set(e.target.value.toUpperCase().replace(/\s/g,''))} placeholder="SAVE10"/></label>;
 if(['starts_at','ends_at'].includes(key))return <label key={key}>{key==='starts_at'?'Starts':'Ends'} (your local time)<input type="datetime-local" required value={v?new Date(new Date(String(v)).getTime()-new Date(String(v)).getTimezoneOffset()*60000).toISOString().slice(0,16):''} onChange={e=>set(e.target.value?new Date(e.target.value).toISOString():'')}/></label>;
 if(['percent','minimum'].includes(key))return <label key={key}>{key==='percent'?'Discount (%)':'Minimum product subtotal (IQD)'}<input type="number" required min={key==='percent'?1:0} max={key==='percent'?70:1000000000} step="1" value={String(v??'')} onChange={e=>set(e.target.value===''?null:Number(e.target.value))}/></label>;
 if(key==='eta_min_days'||key==='eta_max_days')return <label key={key}>{key==='eta_min_days'?'Earliest arrival':'Latest arrival'} (calendar days from order)<input type="number" step="1" min={key==='eta_max_days'?Number(value.eta_min_days??0):0} max="365" placeholder="No estimate" required={value[key==='eta_min_days'?'eta_max_days':'eta_min_days']!=null} value={String(v??'')} onChange={e=>set(e.target.value===''?null:Number(e.target.value))}/></label>;
 if(key==='condition')return <label key={key}>Product condition<select value={String(v??'unspecified')} onChange={e=>set(e.target.value)}><option value="unspecified">Not specified</option><option value="new">New</option><option value="used">Second hand</option><option value="refurbished">Refurbished</option></select></label>;
 if(key==='brand')return <label key={key}>Brand (searchable)<input maxLength={100} value={String(v??'')} onChange={e=>set(e.target.value)}/></label>;
 if(key==='gradient')return <fieldset className="gradient-picker" key={key}><legend>Banner gradient</legend><div>{Object.entries(bannerStyles).map(([id,style])=><button type="button" key={id} aria-pressed={v===id} aria-label={style.label} title={style.label} onClick={()=>set(id)} style={{background:bannerBackground(id)}}><span>{style.label}{v===id?' ✓':''}</span></button>)}</div></fieldset>;
 if(key==='category_id')return <label key={key}>Category<select value={String(v??'')} onChange={e=>set(e.target.value||null)}><option value="">Uncategorized</option>{categories.map(c=><option key={c.id} value={c.id}>{c.name.en}{c.active?'':' (archived)'}</option>)}</select></label>;
 if(['price','original_price','stock'].includes(key))return <label key={key}>{key==='price'?'Current price (IQD)':key==='original_price'?'Earlier price (IQD, optional)':'Available stock'}<input type="number" required={key!=='original_price'} min={key==='price'?1:0} max={key==='stock'?2147483647:1000000000} step="1" value={v===null?'':String(v??'')} onChange={e=>set(e.target.value===''?null:Number(e.target.value))}/></label>;
 if(key==='product_id')return <label key={key}>Product<select required value={String(v??'')} onChange={e=>set(e.target.value)}><option value="">Choose a product</option>{products.map(p=><option key={p.id} value={p.id}>{p.name.en}</option>)}</select></label>;
 if(typeof v==='boolean')return <label key={key}>{key==='active'?activeLabel:label(key)}<input type="checkbox" checked={v} onChange={e=>set(e.target.checked)}/></label>;
 if(v!==null&&typeof v==='object'&&!Array.isArray(v))return <fieldset key={key} style={{gridColumn:'1/-1',border:'1px solid var(--border)',borderRadius:12,padding:12}}><legend>{label(key)}</legend><RecordFields value={v as Row} onChange={set} products={products} categories={categories}/></fieldset>;
 return <label key={key}>{label(key)}{key==='description'||key==='keywords'?<textarea value={String(v??'')} onChange={e=>set(e.target.value)}/>:<input type={typeof v==='number'?'number':'text'} step={typeof v==='number'?'1':undefined} min={typeof v==='number'?0:undefined} value={String(v??'')} onChange={e=>set(typeof v==='number'?Number(e.target.value):e.target.value===''&&['original_price','category_id','image_url'].includes(key)?null:e.target.value)}/>}</label>;
 })}</div>;
}
export default function Dashboard(){
 const {t}=useAdminLanguage();
 const [client]=useState(makeClient),[demo,setDemo]=useState(false),[ready,setReady]=useState(false),[allowed,setAllowed]=useState(false),[section,setSection]=useState('Overview'),[message,setMessage]=useState(''),[busy,setBusy]=useState(false);
 const [email,setEmail]=useState(''),[password,setPassword]=useState(''),[orders,setOrders]=useState<Order[]>([]),[products,setProducts]=useState<Product[]>([]),[rows,setRows]=useState<Row[]>([]),[resource,setResource]=useState('categories'),[status,setStatus]=useState('all'),[search,setSearch]=useState(''),[since,setSince]=useState('2026-10-01');
 const [categories,setCategories]=useState<Category[]>([]),[revision,setRevision]=useState(0),[productQuery,setProductQuery]=useState(''),[visibility,setVisibility]=useState('all'),[selectedOrder,setSelectedOrder]=useState<string|null>(null),[editorError,setEditorError]=useState('');
 const orderDialog=useRef<HTMLDialogElement>(null);
 const [mediaProduct,setMediaProduct]=useState<Product|null>(null);
 const [returnSearch,setReturnSearch]=useState('');
 const [campaignTrash,setCampaignTrash]=useState(false);
 const [campaignToDelete,setCampaignToDelete]=useState<Row|null>(null),[campaignDeleteError,setCampaignDeleteError]=useState('');
 const campaignDeleteDialog=useRef<HTMLDialogElement>(null);
 const [editing,setEditing]=useState<Row|null>(null),[editTable,setEditTable]=useState('products'),[json,setJson]=useState('');const dialog=useRef<HTMLDialogElement>(null);
 useEffect(()=>{
  const isDemo=new URLSearchParams(window.location.search).get('demo')==='1';setDemo(isDemo);
  if(isDemo){setOrders(demoOrders);setProducts(demoProducts);setCategories([{id:'sample-category',name:{en:'Electronics'},active:true}]);setReady(true);setAllowed(true);return;}
  if(!client){setReady(true);return;}
  let alive=true, generation=0;
  const check=async()=>{
   const request=++generation;
   let timeout:ReturnType<typeof setTimeout>|undefined;
   try{
    const result=await Promise.race([
     (async()=>{const {data:{user},error}=await client.auth.getUser();if(error)throw error;
      const role=user?await client.from('user_roles').select('role').eq('user_id',user.id).maybeSingle():{data:null,error:null};
      if(role.error)throw role.error;return {user,data:role.data};})(),
     new Promise<never>((_,reject)=>{timeout=setTimeout(()=>reject(new Error('Sign-in check timed out')),12000);})
    ]);
    if(!alive||request!==generation)return;
    setAllowed(result.data?.role==='admin');
    if(result.data?.role!=='admin'){setOrders([]);setProducts([]);setRows([]);setCategories([]);setSelectedOrder(null);setMediaProduct(null);dialog.current?.close();orderDialog.current?.close();}
    if(result.user&&result.data?.role!=='admin')setMessage('Your account does not have administrator access.');
   }catch{
    if(alive&&request===generation){setAllowed(false);setMessage('Could not verify your session. Please sign in again or reload the page.');}
   }finally{clearTimeout(timeout);if(alive&&request===generation)setReady(true);}
  };
  void check();const {data:{subscription}}=client.auth.onAuthStateChange(()=>{setTimeout(()=>{if(alive)void check();},0);});return()=>{alive=false;subscription.unsubscribe();};
 },[client]);
 useEffect(()=>{if(!allowed||demo||!client)return;let alive=true;
  const load=async()=>{setBusy(true);let recordQuery=client.from(resource==='coupons'?'coupon_usage':resource).select('*');if(['coupons','banners'].includes(resource))recordQuery=campaignTrash?recordQuery.not('deleted_at','is',null):recordQuery.is('deleted_at',null);const [o,p,r,c]=await Promise.all([client.from('orders').select('*,order_items(*),order_status_history(*),seller_order_preparations(*),seller_order_management(*,seller_applications(store_name))').gte('created_at',`${since}T00:00:00Z`).order('created_at',{ascending:false}).limit(200),client.from('products').select('*,product_variants(*)').order('created_at',{ascending:false}).limit(200),recordQuery.limit(100),client.from('categories').select('id,name,active').order('position').limit(500)]);
  if(alive){if(o.error||p.error||r.error||c.error)setMessage('Could not load data. Check your connection and permissions.');else{setOrders((o.data??[]) as Order[]);setProducts((p.data??[]) as Product[]);setRows((r.data??[]) as Row[]);setCategories((c.data??[]) as Category[]);}setBusy(false);}};void load();return()=>{alive=false;};
 },[allowed,demo,client,since,resource,revision,campaignTrash]);
 async function signIn(e:React.FormEvent){e.preventDefault();if(!client)return;setBusy(true);setMessage('');const {error}=await client.auth.signInWithPassword({email,password});if(error)setMessage('Sign in failed. Check your email and password.');setBusy(false);}
 async function updateStatus(id:string,value:string){
  const order=orders.find(o=>o.id===id);if(!order||!(transitions[order.status]??[]).includes(value))return;
  if(demo){setMessage('Preview mode uses sample data. Connect Supabase to manage real orders.');return;}
  if(!client||!window.confirm(`Change #ZE-${order.number} from ${label(order.status)} to ${label(value)}? Customers with updates enabled will be notified.${value==='delivered'?' This starts the 24-hour return period; use only after the customer receives the order.':''}${['cancelled','returned'].includes(value)?' Inventory will be restored.':''}`))return;
  setBusy(true);try{const {error}=await client.rpc('set_order_status',{p_id:id,p_status:value});if(error)throw error;setMessage('Order status saved. Customer notifications follow their preferences.');setRevision(n=>n+1);}catch(error){setMessage(error instanceof Error?error.message:'Could not update this order. Refresh and try again.');}finally{setBusy(false);}
 }
 async function deleteCampaign(row:Row,restore=false){
  if(busy)return;
  if(demo){setMessage('Preview only. Sign in as an administrator to manage campaigns.');return;}
  if(!client||!['coupons','banners'].includes(resource))return;

  setBusy(true);
  try{
    const {error}=await client.rpc('set_campaign_deleted',{p_type:resource,p_key:String(resource==='coupons'?row.code:row.id),p_deleted:!restore});
    if(error)throw error;
    setMessage(restore?'Campaign restored as inactive. Edit it and enable Active when ready to publish again.':'Campaign deleted. You can restore it from Deleted records.');
    if(!restore){campaignDeleteDialog.current?.close();setCampaignToDelete(null);}
    setRevision(n=>n+1);
  }catch(error){const text=error instanceof Error?error.message:'Could not update this campaign. Refresh and try again.';if(restore)setMessage(text);else setCampaignDeleteError(text);}
  finally{setBusy(false);}
 }
 function changeResource(value:string){setRows([]);setResource(value);setCampaignTrash(false);}
 function openEditor(table:string,row:Row|null,productId?:string){
  setEditorError('');setEditing(row);setEditTable(table);
  const token=crypto.randomUUID().replaceAll('-','');
  const value=structuredClone(row??(table==='products'?newProductDraft(token):table==='product_variants'?newVariantDraft(productId??'',token):templates[table]));delete value.product_variants;delete value.created_at;delete value.id;delete value.seller_id;delete value.deleted_at;
  if(table==='banners'){value.eyebrow??={};value.cta_label??={};value.layout??='split';value.destination??='catalog';value.image_fit??='cover';value.image_position_x??=50;value.image_position_y??=50;value.gradient??='purple';value.image_url??=null;value.category_id??=null;value.title={en:'',ar:'',ckb:'',...value.title as Row};value.subtitle={en:'',ar:'',ckb:'',...value.subtitle as Row};if(!row){value.active=false;value.title={en:'',ar:'',ckb:''};value.subtitle={en:'',ar:'',ckb:''};value.starts_at=new Date().toISOString();value.ends_at=new Date(Date.now()+30*86400000).toISOString();}}
  if(table==='coupons'){
    value.show_in_offers??=false;value.once_per_customer??=false;value.max_uses??=null;
    for(const field of ['used_total','used_customers','last_used_at','uses_remaining'])delete value[field];
  }
  if(table==='customer_gifts'&&!row){value.starts_at=new Date().toISOString();value.ends_at=new Date(Date.now()+30*86400000).toISOString();}
  if(table==='coupons'&&!row){value.code='';value.starts_at=new Date().toISOString();value.ends_at=new Date(Date.now()+30*86400000).toISOString();}
  if(table==='product_variants'){value.original_price??=null;value.attributes??={};if(productId)value.product_id=productId;}
  if(table==='products'){value.brand??='';value.condition??='unspecified';value.name={en:'',ar:'',ckb:'',...value.name as Row};value.description={en:'',ar:'',ckb:'',...value.description as Row};value.category_id??=null;value.image_url??=null;}
  setJson(JSON.stringify(value,null,2));if(!dialog.current?.open)dialog.current?.showModal();
 }
 async function save(e:React.FormEvent){
  e.preventDefault();setEditorError('');if(demo){setEditorError('Preview only. Sign in as an administrator to save changes.');return;}if(!client)return;
  setBusy(true);try{const value=JSON.parse(json) as Row;if(editTable==='coupons')value.code=String(value.code??'').trim().toUpperCase();const invalid=validateRecord(editTable,value);if(invalid)throw Error(invalid);
   if(editTable==='banners'&&value.active&&value.category_id&&categories.find(c=>c.id===value.category_id)?.active===false)throw Error('Choose an active destination category or all products.');
   if(editTable==='products'&&value.active){const variants=products.find(p=>p.id===editing?.id)?.product_variants??[];if(!variants.some(v=>v.active!==false&&v.price>0))throw Error('Save as a draft, then add an active variant with a price before publishing.');}
   if(editTable==='products'&&!editing){
    const result=await client.from('products').insert({...value,active:false}).select('*').single();if(result.error)throw Error(saveError(result.error));
    const created={...result.data,product_variants:[]} as Product;setProducts(prev=>[created,...prev]);setMessage('Draft saved. Set its price and stock below, then publish from Edit product.');openEditor('product_variants',null,created.id);return;
   }
   const key=editTable==='coupons'?'code':'id';const result=editing?await client.from(editTable).update(value).eq(key,editing[key]):await client.from(editTable).insert(value);if(result.error)throw Error(saveError(result.error));setMessage(editTable==='product_variants'?'Price and stock saved. For a new draft, choose Edit product and enable Published to show it in the customer app.':'Changes saved.');dialog.current?.close();setRevision(n=>n+1);
  }catch(error){setEditorError(error instanceof Error?error.message:'Could not save this record. Check your connection and try again.');}finally{setBusy(false);}
 }
 async function upload(file:File|undefined){if(!file||!client||demo)return;if(!['image/jpeg','image/png','image/webp'].includes(file.type)||file.size>5*1024*1024){setEditorError('Choose a JPEG, PNG or WebP up to 5 MB.');return;}setBusy(true);const ext=file.type.split('/')[1];const path=`${crypto.randomUUID()}.${ext}`;const {error}=await client.storage.from('products').upload(path,file,{contentType:file.type,upsert:false});if(error)setEditorError(error.message);else{const {data}=client.storage.from('products').getPublicUrl(path);try{const v=JSON.parse(json) as Row;v.image_url=data.publicUrl;setJson(JSON.stringify(v,null,2));}catch{setMessage(`Uploaded image URL: ${data.publicUrl}`);}}setBusy(false);}
 if(!ready)return <div className="auth" role="status">Opening ZibaExpress Studio…</div>;
 if(!allowed)return <form className="auth" onSubmit={signIn}><div className="brand" aria-label="ZibaExpress"><b>ziba</b><span>Express</span></div><p className="eyebrow"><AdminText text="Commerce studio"/></p><h1>Welcome back.</h1><p className="muted">Sign in with an authorized administrator account.</p>{!client&&<p className="message">Set the two public Supabase environment variables to connect the store.</p>}{message&&<p role="alert" className="message">{message}</p>}<label>Email<input type="email" required autoComplete="username" value={email} onChange={e=>setEmail(e.target.value)}/></label><label>Password<input type="password" required autoComplete="current-password" value={password} onChange={e=>setPassword(e.target.value)}/></label><button className="primary" disabled={busy||!client}>Sign in</button><p><a href="?demo=1">Explore the sample dashboard →</a></p></form>;
 const visibleProducts=products.filter(p=>(visibility==='all'||(visibility==='published'?p.active:!p.active))&&`${Object.values(p.name).join(' ')} ${p.product_variants.map(v=>v.sku).join(' ')}`.toLowerCase().includes(productQuery.toLowerCase()));
 const order=orders.find(o=>o.id===selectedOrder);
 const filtered=orders.filter(o=>(status==='all'||o.status===status)&&(`#ZE-${o.number} ${String(o.address.full_name)}`).toLowerCase().includes(search.toLowerCase()));
 const sales=orders.filter(o=>o.status==='delivered').reduce((a,o)=>a+o.total,0),pending=orders.filter(o=>!['delivered','cancelled','returned','refunded'].includes(o.status)).length;
 return <div className="shell"><aside className="sidebar"><div className="brand" aria-label="ZibaExpress"><b>ziba</b><span>Express</span></div><span className="eyebrow"><AdminText text="Commerce studio"/></span><nav aria-label="Administration">{['Overview','Orders','Returns','Products','Marketing','Delivery','Categories','Sellers','Wallets','Settings'].map((s,i)=><button className={section===s?'active':''} key={s} onClick={()=>{setSection(s);if(s==='Returns')setReturnSearch('');if(s==='Delivery')changeResource('delivery_zones');if(s==='Categories')changeResource('categories');if(s==='Sellers')changeResource('seller_applications');if(s==='Marketing')changeResource('banners');}}><StudioIcon name={s}/>{t(s)}</button>)}</nav><div style={{marginTop:'auto',paddingTop:60}}><p className="muted"><AdminText text="ZibaExpress administration"/></p><button className="secondary" onClick={async()=>{if(demo)window.location.href='/';else await client?.auth.signOut();}}> {t(demo?'Exit preview':'Sign out')}</button></div></aside><main>
 <header><div><p className="eyebrow"><AdminText text="YOUR STORE, AT A GLANCE"/></p><h1>{t(section==='Overview'?'Dashboard overview':section)}</h1><p className="muted">{demo?'Sample data · explore the ZibaExpress experience':t('Welcome to your ZibaExpress commerce studio.')}</p></div><div className="header-actions"><OrderBell client={client} demo={demo} onOpenStock={variant=>{setSection('Products');openEditor('product_variants',variant,String(variant.product_id));}} onOpenReturn={number=>{setReturnSearch(`#ZE-${number}`);setSection('Returns');setRevision(n=>n+1);}} onOpen={number=>{setSection('Orders');setSearch(`#ZE-${number}`);setStatus('all');setRevision(n=>n+1);}}/><button className="secondary" disabled={busy} onClick={()=>setRevision(n=>n+1)}>{t(busy?'Refreshing…':'↻ Refresh')}</button><span className="pill">●　{demo?'Design preview':'Connected store'}　·　IQD</span></div></header>
 {busy&&<div className="loading-line" role="status">Loading store records…</div>}
 {message&&<div role="status" className="message">{message} <button className="secondary" onClick={()=>setMessage('')}>Dismiss</button></div>}
 {section==='Overview'&&<><div className="toolbar overview-period" style={{marginTop:20}}><label><AdminText text="Orders since"/><input type="date" value={since} onChange={e=>{if(e.target.value)setSince(e.target.value);}}/></label><span className="muted"><AdminText text="Latest 200 orders in this period"/></span></div><section className="metrics">{[['Delivered sales',money(sales),'COD completed orders'],['Total orders',String(orders.length),'Within the selected period'],['In progress',String(pending),'Awaiting the next step'],['Low stock',String(products.filter(p=>p.active).flatMap(p=>p.product_variants).filter(v=>isLowStock(v.stock,v.active!==false)).length),'Variants with 5 or fewer units']].map(m=><article className="metric" key={m[0]}><span>{t(m[0])}</span><strong>{m[1]}</strong><span>{t(m[2])}</span></article>)}</section><StudioOverview sellerOverview={<SellerOverview client={client} revision={revision} demo={demo}/>} orders={orders} onNavigate={setSection}/></>}
 {['Overview','Orders'].includes(section)&&<section className="panel"><div className="toolbar"><h2>{t(section==='Overview'?'Recent orders':'Order management')}</h2><div><input aria-label="Search orders" placeholder="Search order or customer" value={search} onChange={e=>setSearch(e.target.value)}/><select aria-label="Order status" value={status} onChange={e=>setStatus(e.target.value)}><option value="all"><AdminText text="All statuses"/></option>{states.map(s=><option key={s} value={s}>{t(label(s))}</option>)}</select></div></div><div className="tablewrap"><table><thead><tr><th><AdminText text="Order"/></th><th><AdminText text="Customer"/></th><th><AdminText text="Destination"/></th><th><AdminText text="Total"/></th><th><AdminText text="Status"/></th><th><AdminText text="Next step"/></th></tr></thead><tbody>{(section==='Overview'?filtered.slice(0,6):filtered).map(o=><tr key={o.id}><td><button className="order-link" onClick={()=>{setSelectedOrder(o.id);orderDialog.current?.showModal();}}>#ZE-{o.number}</button><small className="block muted">{new Date(o.created_at).toLocaleDateString()}</small></td><td>{String(o.address.full_name)}</td><td>{String(o.address.city)}</td><td>{money(o.total)}</td><td><span className={`status status-${o.status}`}>{t(label(o.status))}</span></td><td><select aria-label={`Update order ${o.number}`} value="" disabled={busy} onChange={e=>void updateStatus(o.id,e.target.value)}><option value="">{t(transitions[o.status]?.length?'Update status':'No further action')}</option>{(transitions[o.status]??[]).map(s=><option key={s} value={s}>{label(s)}</option>)}</select><details><summary><AdminText text="Delivery details"/></summary><p>{Object.entries(o.address).filter(([k])=>!['id','zone_id'].includes(k)).map(([k,v])=><span style={{display:'block'}} key={k}>{label(k)}: {String(v)}</span>)}</p></details></td></tr>)}</tbody></table>{!filtered.length&&<p className="empty">{busy?'Loading orders…':'No orders match this view.'}</p>}</div></section>}
 {section==='Returns'&&<ReturnsPanel client={client} demo={demo} revision={revision} initialQuery={returnSearch} onChange={()=>setRevision(n=>n+1)}/>} 
 {section==='Orders'&&!demo&&<BuyerHelp client={client}/>}
 {section==='Products'&&!demo&&<ReviewQueue client={client}/>} 
 {section==='Products'&&<section className="panel"><div className="toolbar"><div><h2>Product catalogue</h2><span className="muted">{visibleProducts.length} of {products.length} loaded products</span></div><button className="primary" onClick={()=>openEditor('products',null)}>+ Add product</button></div><div className="toolbar filters"><input aria-label="Search products" placeholder="Search name or SKU" value={productQuery} onChange={e=>setProductQuery(e.target.value)}/><select aria-label="Product visibility" value={visibility} onChange={e=>setVisibility(e.target.value)}><option value="all">All products</option><option value="published">Published</option><option value="draft">Drafts / archived</option></select></div><p className="muted">Save a draft → add a priced variant and stock → publish. Prices are whole Iraqi dinars.</p><div className="tablewrap"><table><thead><tr><th>Product</th><th>Visibility</th><th>Price & inventory</th><th>Actions</th></tr></thead><tbody>{visibleProducts.map(p=><tr key={p.id}><td><div className="product-cell">{p.image_url?<img src={p.image_url} alt="" className="product-thumb"/>:<div className="product-thumb placeholder" aria-hidden="true">◇</div>}<div><strong>{p.name.en}</strong><small className="block muted">{categories.find(c=>c.id===p.category_id)?.name.en??'Uncategorized'}</small><small className="block muted">{p.slug}</small></div></div></td><td><span className={`status ${p.active?'status-delivered':''}`}>{p.active?'Published':'Draft'}</span>{p.featured&&<small className="block muted">Featured</small>}</td><td>{p.product_variants.length?p.product_variants.map(v=><button key={v.id} className="variant-row" onClick={()=>openEditor('product_variants',v,p.id)}><span>{v.sku}{v.active===false?' · inactive':''}</span><strong>{money(v.price)} {v.original_price&&v.original_price>v.price?<del>{money(v.original_price)}</del>:null}</strong><span className={v.stock<=5?'low-stock':'muted'}>{v.stock===0?'Out of stock':`${v.stock} in stock`}</span></button>):<span className="low-stock">No variants — add a price and stock</span>}</td><td><div className="row-actions"><button className="secondary" onClick={()=>openEditor('products',p as unknown as Row)}>Edit product</button><button className="secondary" onClick={()=>openEditor('product_variants',null,p.id)}>+ Variant</button><button className="secondary" onClick={()=>setMediaProduct(p)}>Photos & preview</button></div></td></tr>)}</tbody></table>{!visibleProducts.length&&<p className="empty">{busy?'Loading products…':'No products match this view. Add a product or clear your filters.'}</p>}</div></section>}
 {section==='Sellers'&&<section className="panel">
  <div className="toolbar"><h2>{resource==='seller_product_submissions'?'Product review':'Seller applications'}</h2>
    <select aria-label="Seller review queue" value={resource} onChange={e=>changeResource(e.target.value)}>
      <option value="seller_applications">Store applications</option>
      <option value="seller_product_submissions">Product submissions</option>
    </select>
  </div>
  {resource==='seller_product_submissions' ? (rows.length===0 ? <p>No product submissions yet.</p> : rows.map(row=><article className="toolbar" key={String(row.id)}>
    <div>
      {client&&<img width={88} height={88} style={{objectFit:'cover'}} alt="Submitted product" src={client.storage.from('seller-product-photos').getPublicUrl(String(row.photo_path)).data.publicUrl}/>}
      <strong>{String(row.name)}</strong><p>{String(row.description)}</p>
      <p>{money(Number(row.price))} · {String(row.stock)} in stock · {categories.find(c=>c.id===row.category_id)?.name.en ?? 'Category unavailable'}</p>
      <small>{String(row.status)}</small><SellerProductReview row={row} client={client}/>
    </div>
    {row.status==='pending'&&[true,false].map(approve=><button key={String(approve)} type="button" disabled={busy} className="secondary" onClick={async()=>{
      if(!client||demo)return;
      setBusy(true);
      try {
        const {error}=await client.rpc('review_seller_product',{p_id:row.id,p_approve:approve});
        setMessage(error?.message ?? (approve?'Product published.':'Product declined.'));
        setRevision(n=>n+1);
      } catch {setMessage('Could not review the product. Try again.');}
      finally {setBusy(false);}
    }}>{approve?'Approve and publish':'Decline'}</button>)}
  </article>)) :
  demo?<p>Sign in as an administrator to review applications.</p>:rows.length===0?<p>No seller applications yet.</p>:rows.map(row=><article className="toolbar" key={String(row.user_id)}>
    <div><strong>{String(row.store_name)}</strong><p>{String(row.contact_name)} · {String(row.phone)} · {String(row.city)}</p><small>{String(row.status)}</small><SellerProductReview row={row} client={client}/></div>
    <div>{['approved','rejected','suspended'].filter(status=>status!==row.status).map(status=><button type="button" className="secondary" disabled={busy} key={status} onClick={async()=>{
      if(!client)return;
      setBusy(true);
      try {
        const result=await client.from('seller_applications').update({status}).eq('user_id',row.user_id).eq('status',row.status).select('user_id').single();
        setMessage(result.error?'Could not update the application. Reload and try again.':'Seller status updated.');
        setRevision(n=>n+1);
      } finally {setBusy(false);}
    }}>{status==='approved'?'Approve':status==='rejected'?'Decline':'Suspend'}</button>)}</div>
  </article>)}
</section>}
{section==='Settings'&&<><LanguageSettings/><NotificationSettings client={client} demo={demo}/></>} {section==='Wallets'&&(demo?<section className="panel">Sign in to manage real seller wallets.</section>:<SellerWallet client={client}/>)}{section==='Delivery'&&!demo&&<SellerPickups client={client}/>} {['Marketing','Delivery','Categories'].includes(section)&&<section className="panel"><div className="toolbar"><h2>{label(resource)}</h2><div>{section==='Delivery'&&<select aria-label="Delivery records" value={resource} onChange={e=>changeResource(e.target.value)}><option value="delivery_zones">Delivery zones</option><option value="delivery_drivers">Drivers</option></select>}{section==='Marketing'&&<select value={resource} onChange={e=>changeResource(e.target.value)}><option value="banners">Banners</option><option value="coupons">Discount codes</option><option value="customer_gifts">Gifts</option></select>}{['coupons','banners'].includes(resource)&&<select aria-label="Campaign records" value={campaignTrash?'deleted':'current'} onChange={e=>{setRows([]);setCampaignTrash(e.target.value==='deleted');}}><option value="current">Current records</option><option value="deleted">Deleted records</option></select>}{!campaignTrash&&<button className="primary" onClick={()=>openEditor(resource,null)}>+ Add record</button>}</div></div><p className="muted">{resource==='delivery_drivers'?'Driver names and phone numbers are shared with customers when assigned to an order. Disable a driver to stop new assignments.':resource==='customer_gifts'?'Publish gift details and conditions here, including how customers can receive the gift. Enable Active when ready; only current, active gifts appear in the app.':resource==='coupons'?'Codes apply to the product subtotal; delivery is not discounted. Customers enter a code at checkout, then Review order to see the saving. Enable Show in customer Gifts & Offers to advertise a code. Disable a code to stop new uses. Usage counts placed orders, including cancelled/refunded orders; reviewing checkout does not reserve a use.':'Localized names use en, ar and ckb. Set active to false to archive a record.'}</p>{demo?<p className="empty">Connect Supabase to manage campaigns and delivery areas.</p>:rows.length===0?<p className="empty">{campaignTrash?'No deleted records.':'No records yet.'}</p>:rows.map((row,i)=><div key={String(row.id??row.code??i)} className="toolbar" style={{padding:16,borderBottom:'1px solid var(--border)'}}>{resource==='banners'?<div className="banner-list-item"><BannerPreview value={row}/><small className="muted">{row.deleted_at?'Deleted':row.active?'Enabled':'Hidden'} · {String(row.starts_at)} → {String(row.ends_at)}</small></div>:resource==='coupons'?<div className="coupon-summary"><strong>{String(row.code)}</strong><span>Redemptions: {String(row.used_total??0)} · Customers: {String(row.used_customers??0)}{row.max_uses!==null&&row.max_uses!==undefined?` · ${String(row.uses_remaining??0)} of ${String(row.max_uses)} uses left`:' · Unlimited total uses'}{row.once_per_customer?' · Once per customer':''}</span><small className="muted">{row.deleted_at?'Hidden from customers':row.show_in_offers?'Visible in customer offers while active':'Not listed in customer offers'}</small><span>{String(row.percent)}% off products · Minimum {money(Number(row.minimum))}</span><span className="status">{row.deleted_at?'Deleted':!row.active?'Disabled':Date.now()<Date.parse(String(row.starts_at))?'Scheduled':Date.now()>Date.parse(String(row.ends_at))?'Expired':'Active'}</span><small className="muted">{new Date(String(row.starts_at)).toLocaleString()} → {new Date(String(row.ends_at)).toLocaleString()}</small></div>:resource==='customer_gifts'?<div><strong>{String((row.title as Row)?.en??'Gift')}</strong><p className="muted">{String((row.description as Row)?.en??'')}</p><small>{row.active?'Enabled':'Hidden'} · {new Date(String(row.ends_at)).toLocaleString()}</small></div>:resource==='delivery_drivers'?<div><strong>{String(row.name)}</strong><span className="muted">{String(row.phone||'No phone')} · {row.active?'Active':'Inactive'}</span></div>:<code>{JSON.stringify(row)}</code>}{campaignTrash?<button className="secondary" disabled={busy} onClick={()=>void deleteCampaign(row,true)}>Restore</button>:<div style={{display:'flex',gap:8}}><button className="secondary" disabled={busy} onClick={()=>openEditor(resource,row)}><AdminText text="Edit"/></button>{['coupons','banners'].includes(resource)&&<button className="secondary" style={{color:'#b42318'}} disabled={busy} onClick={()=>{setCampaignToDelete(row);setCampaignDeleteError('');campaignDeleteDialog.current?.showModal();}}><AdminText text="Delete"/></button>}</div>}</div>)}</section>}
 <dialog ref={dialog} className={editTable==='banners'?'banner-studio-dialog':undefined} aria-label="Record editor" onCancel={e=>{if(busy)e.preventDefault();}}><form onSubmit={save}><h2>{editTable==='banners'?'Banner studio':`${editing?'Edit':'Create'} ${label(editTable)}`}</h2>{editTable==='product_variants'&&<p className="message">Price & stock · Enter whole IQD. Earlier price is optional and must exceed the current price. Stock 0 shows out of stock.</p>}{editTable==='products'&&editing&&<p className="muted">Status: <span className="status">{JSON.parse(json||'{}').active?'Published':'Draft'}</span> · Manage gallery photos from Photos & preview in the catalogue.</p>}{editTable==='products'&&!editing&&<p className="muted">Step 1 of 2: product details. Next, set the selling price and stock. New items stay as drafts until you publish them.</p>}<p className="muted">Translations: en · English, ar · Arabic, ckb · Kurdish Sorani. Dates use ISO format with a timezone.</p>{editorError&&<p className="message" role="alert">{editorError}</p>}{editTable==='banners'?<BannerEditor key={String(editing?.id??'new-banner')} value={JSON.parse(json||'{}') as Row} onChange={v=>setJson(JSON.stringify(v))} categories={categories} onUpload={file=>void upload(file)} busy={busy}/>:<><fieldset disabled={busy} className="editor-fields"><RecordFields value={JSON.parse(json||'{}') as Row} onChange={v=>setJson(JSON.stringify(v))} products={products} categories={categories} hideActive={editTable==='products'&&!editing} activeLabel={editTable==='products'?'Published':'Active'}/></fieldset>{['products','customer_gifts'].includes(editTable)&&<label>{editTable==='customer_gifts'?'Gift photograph':'Product photograph'} · JPEG, PNG, WebP ≤ 5 MB<input disabled={busy} type="file" accept="image/jpeg,image/png,image/webp" onChange={e=>void upload(e.target.files?.[0])}/></label>}</>}<div className="toolbar"><button type="button" className="secondary" disabled={busy} onClick={()=>dialog.current?.close()}><AdminText text="Cancel"/></button><button disabled={busy} className="primary">{busy?'Saving…':editTable==='banners'?(JSON.parse(json||'{}').active?'Save campaign':'Save draft'):editTable==='products'&&!editing?'Save draft & set price':'Save changes'}</button></div></form></dialog>
 <dialog ref={campaignDeleteDialog} aria-label="Delete campaign" onCancel={e=>{if(busy)e.preventDefault();else setCampaignToDelete(null);}}><h2>Delete {resource==='coupons'?'discount code':'banner'}?</h2><p><strong>{String(resource==='coupons'?campaignToDelete?.code:(campaignToDelete?.title as Row)?.en??'')}</strong> will be removed from the app. Order and redemption history will be kept.</p><p className="muted">You can restore it from Deleted records. Restored campaigns stay inactive until you publish them again.</p>{campaignDeleteError&&<p className="message" role="alert">{campaignDeleteError}</p>}<div className="toolbar"><button type="button" className="secondary" autoFocus disabled={busy} onClick={()=>{campaignDeleteDialog.current?.close();setCampaignToDelete(null);}}><AdminText text="Cancel"/></button><button type="button" className="primary" style={{background:'#b42318'}} disabled={busy||!campaignToDelete} onClick={()=>{if(campaignToDelete)void deleteCampaign(campaignToDelete);}}>{busy?'Deleting…':'Delete'}</button></div></dialog>
 <dialog ref={orderDialog} aria-label="Order details"><div className="toolbar"><h2>{order?`Order #ZE-${order.number}`:'Order details'}</h2><button className="secondary" onClick={()=>orderDialog.current?.close()}><AdminText text="Close"/></button></div>{order&&<><span className={`status status-${order.status}`}>{label(order.status)}</span><p className="muted">{new Date(order.created_at).toLocaleString()} · Cash on delivery</p>{Boolean(order.seller_order_preparations?.length)&&<p className="message">{order.seller_order_preparations?.length} seller(s) ready for pickup. {order.seller_order_preparations?.map(p=>`${p.seller_id}: ${new Date(p.ready_at).toLocaleString()}`).join(' · ')}</p>}<SellerOrderActions client={client} orderId={order.id} rows={order.seller_order_management??[]} onChanged={()=>setRevision(n=>n+1)}/><SellerPickups client={client} orderId={order.id}/><h3>Delivery address</h3><div className="address-card">{Object.entries(order.address).filter(([k])=>!['id','zone_id','user_id'].includes(k)).map(([k,v])=><div key={k}><span className="muted">{label(k)}</span><strong>{String(v||'—')}</strong></div>)}</div><OrderPackages key={order.id} client={client} orderId={order.id} onChanged={()=>setRevision(n=>n+1)}/><DeliveryEditor key={order.id} client={client} demo={demo} order={order} onSaved={()=>setRevision(n=>n+1)}/><h3><AdminText text="Items"/></h3>{order.order_items?.length?order.order_items.map(item=><div className="detail-line" key={item.id}><div><strong>{item.name.en}</strong><small className="block muted">{Object.values(item.attributes).map(String).join(' · ')} · Quantity {item.quantity}</small></div><span>{money(item.unit_price*item.quantity)}</span></div>):<p className="muted">{demo?'Sample order — item details are available for connected orders.':'No item details available.'}</p>}<div className="totals">{[['Subtotal',order.subtotal],['Discount',order.discount],['Delivery',order.delivery_fee],['Total',order.total]].map(([name,value])=>value!==undefined&&<div className="detail-line" key={String(name)}><span>{name}</span><strong>{money(Number(value))}</strong></div>)}</div><h3><AdminText text="Status history"/></h3><ol className="timeline">{[...(order.order_status_history??[])].sort((a,b)=>a.created_at.localeCompare(b.created_at)).map(h=><li key={h.id}><strong>{label(h.status)}</strong><small>{new Date(h.created_at).toLocaleString()}</small></li>)}</ol><p className="muted">Delivery starts the customer’s 24-hour return period. Update the status from the orders table after confirming the actual delivery.</p></>}</dialog>
 {mediaProduct&&<ProductMedia product={mediaProduct} client={client} demo={demo} onClose={()=>setMediaProduct(null)} onChange={()=>setRevision(n=>n+1)}/>}
 </main></div>;
}








