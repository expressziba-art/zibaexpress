'use client';
import {useEffect,useState} from 'react';
import type {SupabaseClient} from '@supabase/supabase-js';

type Review={id:string;rating:number;body:string;products:{name:{en?:string}}|null};
export default function ReviewQueue({client}:{client:SupabaseClient|null}){
 const [rows,setRows]=useState<Review[]>([]),[error,setError]=useState(''),[busy,setBusy]=useState(false),[revision,reload]=useState(0);
 useEffect(()=>{
   if(!client)return;
   let active=true;
   void client.from('reviews').select('id,rating,body,products(name)').not('order_item_id','is',null).eq('approved',false).order('submitted_at').limit(25).then(({data,error})=>{
     if(active){setError(error?.message??'');setRows((data??[]) as unknown as Review[]);}
   });
   return ()=>{active=false;};
 },[client,revision]);
 async function approve(id:string){
   if(!client||busy)return;
   setBusy(true);
   try{
     const {error}=await client.from('reviews').update({approved:true}).eq('id',id).eq('approved',false);
     if(error)throw error;
     reload(n=>n+1);
   }catch(e){setError((e as Error).message);}finally{setBusy(false);}
 }
 return <section className="panel"><div className="toolbar"><h2>Product reviews awaiting approval</h2><button className="secondary" onClick={()=>reload(n=>n+1)}>Refresh</button></div>
 {error?<p role="alert">{error}</p>:!rows.length?<p>No pending reviews.</p>:rows.map(row=><article key={row.id}><strong>{row.products?.name.en} · {row.rating}/5</strong><p>{row.body}</p><button className="secondary" disabled={busy} onClick={()=>void approve(row.id)}>Approve review</button></article>)}</section>;
}
