'use client';
import ChatReports from './chat-reports';
import {useEffect,useState} from 'react';
import type {SupabaseClient} from '@supabase/supabase-js';
type Question={id:string;subject:string;topic:string;question:string};
export default function BuyerHelp({client}:{client:SupabaseClient|null}){
 const [rows,setRows]=useState<Question[]>([]),[revision,refresh]=useState(0),[error,setError]=useState(''),[busy,setBusy]=useState(false);
 const [draft,setDraft]=useState<Record<string,string>>({});
 useEffect(()=>{
   let current=true;
   if(client)void client.from('buyer_questions').select('id,subject,topic,question').is('seller_id',null).is('answer',null).order('created_at').limit(50).then(({data,error})=>{
     if(current){setRows(data??[]);setError(error?.message??'');}
   });
   return ()=>{current=false;};
 },[client,revision]);
 async function reply(id:string){
   if(!client||busy)return;
   setBusy(true);
   try{
     const {error}=await client.rpc('answer_buyer_question',{p_id:id,p_answer:draft[id].trim()});
     if(error)throw error;
     refresh(n=>n+1);
   }catch(e){setError((e as Error).message);}finally{setBusy(false);}
 }
 return <><ChatReports client={client}/><section className="panel"><div className="toolbar"><h2>Buyer help</h2><button className="secondary" onClick={()=>refresh(n=>n+1)}>Refresh</button></div>
 {error&&<p role="alert">{error}</p>}{!error&&!rows.length&&<p>No questions awaiting a reply.</p>}
 {rows.map(q=><article key={q.id}><strong>{q.subject} · {q.topic}</strong><p>{q.question}</p>
 <label>Reply to buyer<textarea maxLength={2000} value={draft[q.id]??''} onChange={e=>setDraft({...draft,[q.id]:e.target.value})}/></label>
 <button className="primary" disabled={busy||!draft[q.id]?.trim()} onClick={()=>void reply(q.id)}>Send reply</button></article>)}</section></>;
}
