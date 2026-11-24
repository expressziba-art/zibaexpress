'use client';
import {useEffect,useState} from 'react';
import type {SupabaseClient} from '@supabase/supabase-js';
import {AdminText} from './admin-language';
type Counts={total:number;pending:number;confirmed:number;active:number};
export default function SellerOverview({client,revision,demo}:{client:SupabaseClient|null;revision:number;demo:boolean}){
 const [counts,setCounts]=useState<Counts|null>(null),[error,setError]=useState(false),[retry,setRetry]=useState(0);
 useEffect(()=>{let alive=true;setCounts(null);setError(false);
 async function load(){try{
 if(demo){if(alive)setCounts({total:0,pending:0,confirmed:0,active:0});return;}
 if(!client)throw Error('Unavailable');
 const sellers:{user_id:string;status:string}[]=[];const published=new Set<string>();
 for(let start=0;;start+=1000){const {data,error}=await client.from('seller_applications').select('user_id,status').order('user_id').range(start,start+999);if(error)throw error;sellers.push(...(data??[]));if((data?.length??0)<1000)break;}
 for(let start=0;;start+=1000){const {data,error}=await client.from('products').select('id,seller_id').eq('active',true).not('seller_id','is',null).order('id').range(start,start+999);if(error)throw error;for(const p of data??[])published.add(p.seller_id);if((data?.length??0)<1000)break;}
 if(alive)setCounts({total:sellers.length,pending:sellers.filter(s=>s.status==='pending').length,confirmed:sellers.filter(s=>s.status==='approved').length,active:sellers.filter(s=>s.status==='approved'&&published.has(s.user_id)).length});
 }catch{if(alive)setError(true);}}void load();return()=>{alive=false;};},[client,revision,demo,retry]);
 const groups=counts?[{label:'Pending',count:counts.pending,color:'#fbbf24'},{label:'Confirmed',count:counts.confirmed,color:'#a78bfa'},{label:'Active',count:counts.active,color:'#2dd4bf'}]:[];
 // Active is a subset of confirmed: use disjoint segments in the ring.
 const segments=counts?[counts.active,counts.confirmed-counts.active,counts.pending,counts.total-counts.confirmed-counts.pending]:[];
 let angle=0;const gradient=segments.map((n,i)=>{const from=angle;angle+=n/Math.max(counts?.total??0,1)*360;return `${['#2dd4bf','#a78bfa','#fbbf24','#64748b'][i]} ${from}deg ${angle}deg`;}).join(',');
 return <section className="panel order-mix seller-overview"><span className="studio-kicker"><AdminText text="Sellers"/></span><h2><AdminText text="Sellers overview"/></h2>{error?<p role="alert"><AdminText text="Could not load sellers."/> <button className="text-action" onClick={()=>setRetry(n=>n+1)}><AdminText text="Retry"/></button></p>:!counts?<p role="status"><AdminText text="Loading sellers…"/></p>:<><div className="order-donut" style={{background:counts.total?`conic-gradient(${gradient})`:'#334155'}}><div><strong>{counts.total}</strong><span><AdminText text="Registered"/></span></div></div><div className="donut-legend"><div><span><i style={{background:'#94a3b8'}}/><AdminText text="Registered"/></span><b>{counts.total}</b></div>{groups.map(g=><div key={g.label}><span><i style={{background:g.color}}/><AdminText text={g.label}/></span><b>{g.count}</b></div>)}</div><p className="chart-footnote seller-count-note"><AdminText text="Confirmed: approved stores. Active: approved stores with published products. Registered includes all statuses."/></p>{demo&&<p className="chart-footnote"><AdminText text="Preview mode"/></p>}</>}</section>;
}
