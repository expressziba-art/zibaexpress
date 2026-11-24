'use client';
import {useState} from 'react';
import {bannerStyles,bannerBackground} from './banner-styles';
type Row=Record<string,unknown>;
type Language='en'|'ar'|'ckb';
const languages={en:'English',ar:'العربية',ckb:'کوردی'};
const defaults={en:{badge:'ADVERTISEMENT',button:'Shop now'},ar:{badge:'إعلان',button:'تسوق الآن'},ckb:{badge:'ڕیکلام',button:'ئێستا بکڕە'}};
function text(value:unknown,language:Language){const map=value as Record<string,string>|undefined;return map?.[language]?.trim()||map?.en?.trim()||'';}
function localDate(value:unknown){const date=new Date(String(value));return Number.isNaN(date.getTime())?'':new Date(date.getTime()-date.getTimezoneOffset()*60000).toISOString().slice(0,16);}

export function BannerPreview({value,language='en',device='phone'}:{value:Row;language?:Language;device?:'phone'|'wide'}){
 const photo=String(value.image_url||''),background=value.layout==='background';
 return <div className={`ad-preview ${device} ${photo?'has-photo':''} ${background?'art-background':''}`} style={{background:bannerBackground(value.gradient)}} aria-label={`${languages[language]} ${device} banner preview`}>
  {photo&&<div className="ad-art"><img alt="Campaign artwork" src={photo} style={{objectFit:value.image_fit==='contain'?'contain':'cover',objectPosition:`${value.image_position_x??50}% ${value.image_position_y??50}%`}}/></div>}
  {photo&&background&&<div className="ad-shade"/>}
  <div className="ad-copy" dir={language==='en'?'ltr':'rtl'}>
    <small>{text(value.eyebrow,language)||defaults[language].badge}</small>
    <strong>{text(value.title,language)||({en:'Your next great find',ar:'اكتشف ما تحب',ckb:'دڵخوازەکەت بدۆزەرەوە'}[language])}</strong>
    {text(value.subtitle,language)&&<span>{text(value.subtitle,language)}</span>}
    <b>{text(value.cta_label,language)||defaults[language].button} <i aria-hidden="true">{language==='en'?'→':'←'}</i></b>
  </div>
 </div>;
}

const starters=[
 {name:'New arrivals',gradient:'ocean',copy:{en:['JUST LANDED','Find your next favorite','Fresh picks, ready to discover'],ar:['وصل حديثاً','اكتشف مفضلاتك الجديدة','اختيارات جديدة بانتظارك'],ckb:['تازە گەیشتووە','دڵخوازە نوێکانت بدۆزەرەوە','هەڵبژاردەی نوێ چاوەڕێتە'] }},
 {name:'Product spotlight',gradient:'midnight',copy:{en:['IN THE SPOTLIGHT','A closer look at something special','Explore the collection'],ar:['تحت الأضواء','اختيارات تستحق اهتمامك','اكتشف المجموعة'],ckb:['هەڵبژاردەی تایبەت','کاڵایەکی تایبەت بدۆزەرەوە','کۆمەڵەکە ببینە'] }},
 {name:'Special offer',gradient:'sunset',copy:{en:['SPECIAL PICKS','A great find starts here','Discover this week’s selection'],ar:['اختيارات خاصة','اكتشف عروضنا المميزة','تصفح اختيارات هذا الأسبوع'],ckb:['هەڵبژاردەی تایبەت','دۆزینەوەی باش لێرە دەست پێ دەکات','هەڵبژاردەکانی ئەم هەفتەیە ببینە'] }},
] as const;

export default function BannerEditor({value,onChange,categories,onUpload,busy}:{value:Row;onChange:(v:Row)=>void;categories:{id:string;name:Record<string,string>;active:boolean}[];onUpload:(file:File|undefined)=>void;busy:boolean}){
 const [language,setLanguage]=useState<Language>('en'),[device,setDevice]=useState<'phone'|'wide'>('phone');
 const set=(key:string,next:unknown)=>onChange({...value,[key]:next});
 const localized=(key:string,next:string)=>set(key,{...value[key] as Row,[language]:next});
 const current=(key:string)=>String((value[key] as Row)?.[language]??'');
 const fields=[['eyebrow','Small label',24,'NEW ARRIVALS'],['title','Headline',60,'One clear message'],['subtitle','Supporting text',90,'What makes this worth a tap?'],['cta_label','Button label',22,'Shop now']] as const;
 const status=!value.active?'Draft':Date.now()>Date.parse(String(value.ends_at))?'Expired':Date.now()<Date.parse(String(value.starts_at))?'Scheduled':'Live';
 return <div className="banner-studio">
  <div className="studio-controls">
   <section className="studio-section"><div className="studio-section-title"><span>01</span><h3>Start with an idea</h3></div><p className="muted">Starter copy replaces the text in the selected language. Customize it for your campaign.</p><div className="studio-starters">{starters.map(p=><button type="button" className="secondary" key={p.name} disabled={busy} onClick={()=>{const copy=p.copy[language];onChange({...value,gradient:p.gradient,eyebrow:{...value.eyebrow as Row,[language]:copy[0]},title:{...value.title as Row,[language]:copy[1]},subtitle:{...value.subtitle as Row,[language]:copy[2]}});}}>{p.name} <span aria-hidden="true">↗</span></button>)}</div></section>
   <section className="studio-section"><div className="studio-section-title"><span>02</span><h3>Write your message</h3></div><div className="studio-tabs" aria-label="Content language">{Object.entries(languages).map(([id,name])=><button type="button" aria-pressed={language===id} key={id} onClick={()=>setLanguage(id as Language)}>{name}</button>)}</div>
    {language!=='en'&&<p className="muted">Empty translations use the English copy in the app.</p>}
    {fields.map(([key,label,max,placeholder])=><label key={key}>{label}<input dir={language==='en'?'ltr':'rtl'} aria-label={`${label} (${languages[language]})`} maxLength={max} value={current(key)} placeholder={placeholder} onChange={e=>localized(key,e.target.value)} disabled={busy}/><small className="studio-counter">{current(key).length}/{max}{key==='title'&&current(key).length>35?' · Check the phone preview for cropped text':''}</small></label>)}
   </section>
   <section className="studio-section"><div className="studio-section-title"><span>03</span><h3>Design the banner</h3></div><label>Layout<select value={String(value.layout??'split')} disabled={busy} onChange={e=>set('layout',e.target.value)}><option value="split">Text + right-side image</option><option value="background">Full image with text overlay</option></select></label><div className="studio-palettes">{Object.entries(bannerStyles).map(([id,p])=><button type="button" key={id} disabled={busy} aria-pressed={value.gradient===id} onClick={()=>set('gradient',id)} style={{background:bannerBackground(id)}}>{p.label}{value.gradient===id?' ✓':''}</button>)}</div>
    <label className="studio-upload">{busy?'Uploading / saving…':'↑ Upload campaign image'}<small>JPEG, PNG or WebP · up to 5 MB</small><input aria-label="Campaign image" type="file" accept="image/jpeg,image/png,image/webp" disabled={busy} onChange={e=>onUpload(e.target.files?.[0])}/></label>
    <label>Or paste an image URL<input type="url" value={String(value.image_url??'')} disabled={busy} placeholder="https://…" onChange={e=>set('image_url',e.target.value||null)}/></label>
    {Boolean(value.image_url)&&<><div className="studio-image-actions"><label>Image fit<select disabled={busy} value={String(value.image_fit??'cover')} onChange={e=>set('image_fit',e.target.value)}><option value="cover">Fill and crop</option><option value="contain">Show entire image</option></select></label><button type="button" className="secondary" disabled={busy} onClick={()=>set('image_url',null)}>Remove image</button></div><p className="muted">Position your subject for both phone and wide screens. Cropping changes with the screen width.</p>{[['image_position_x','Horizontal focus'],['image_position_y','Vertical focus']].map(([key,label])=><label key={key}>{label} · {String(value[key]??50)}%<input type="range" min="0" max="100" step="1" value={Number(value[key]??50)} disabled={busy} onChange={e=>set(key,Number(e.target.value))}/></label>)}<button type="button" className="secondary" disabled={busy} onClick={()=>onChange({...value,image_position_x:50,image_position_y:50})}>Center image</button></>}
   </section>
   <section className="studio-section"><div className="studio-section-title"><span>04</span><h3>Choose where and when</h3></div><label>Banner placement<select disabled={busy} value={String(value.placement??'home')} onChange={e=>set('placement',e.target.value)}><option value="home">Home</option><option value="empty_cart">Empty cart</option><option value="empty_search">No search results</option><option value="empty_orders">No active orders</option><option value="sellers">Sellers app</option></select></label>{value.placement==='sellers'?<p className="muted">Shown only in the Sellers app. Tapping opens the full announcement.</p>:<label>When customers tap the banner<select value={value.destination==='offers'?'__offers__':String(value.category_id??'')} disabled={busy} onChange={e=>onChange({...value,destination:e.target.value==='__offers__'?'offers':'catalog',category_id:e.target.value==='__offers__'?null:e.target.value||null})}><option value="">Open all products</option><option value="__offers__">Open Gifts &amp; Offers</option>{categories.map(c=><option key={c.id} value={c.id}>{c.name.en}{c.active?'':' (hidden)'}</option>)}</select></label>}<div className="studio-dates">{['starts_at','ends_at'].map(key=><label key={key}>{key==='starts_at'?'Starts':'Ends'} · local time<input type="datetime-local" required disabled={busy} value={localDate(value[key])} onChange={e=>set(key,e.target.value?new Date(e.target.value).toISOString():'')}/></label>)}</div><label className="studio-publish"><input type="checkbox" disabled={busy} checked={Boolean(value.active)} onChange={e=>set('active',e.target.checked)}/><span>Publish this banner<small>It appears only during the dates above.</small></span></label></section>
  </div>
  <aside className="studio-preview"><div className="studio-preview-heading"><div><p className="eyebrow">LIVE PREVIEW</p><h3>Your campaign, in the app</h3></div><span className="status">{status}</span></div><div className="studio-tabs" aria-label="Preview screen size"><button type="button" aria-pressed={device==='phone'} onClick={()=>setDevice('phone')}>Phone</button><button type="button" aria-pressed={device==='wide'} onClick={()=>setDevice('wide')}>Wide screen</button></div><div className="studio-preview-stage"><BannerPreview value={value} language={language} device={device}/></div>{device==='wide'&&<p className="muted">760 px canvas · Scroll sideways to inspect the complete banner.</p>}<div className="studio-checklist"><strong>Before publishing</strong><p>✓ Keep one clear message and one action.</p><p>✓ Check the photo crop and translations.</p><p>✓ Match any advertised discount to a valid code.</p></div></aside>
 </div>;
}

