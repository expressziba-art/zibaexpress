'use client';
import {useEffect,useState} from 'react';
import type {SupabaseClient} from '@supabase/supabase-js';
type Report={id:string;reason:string;body:string;subject:string;created_at:string;image:string|null;bucket:string};
export default function ChatReports({client}:{client:SupabaseClient|null}){
 const [rows,setRows]=useState<Report[]>([]),[revision,refresh]=useState(0),[error,setError]=useState(''),[busy,setBusy]=useState(false),[loading,setLoading]=useState(true);
 useEffect(()=>{let active=true;if(!client){setLoading(false);return;}setLoading(true);
 void client.rpc('admin_chat_reports').then(({data,error})=>{if(active){setRows(data??[]);setError(error?.message??'');setLoading(false);}});
 return()=>{active=false;};},[client,revision]);
 async function resolve(id:string){if(!client||busy)return;setBusy(true);try{const {error}=await client.rpc('resolve_chat_report',{p_id:id});if(error)throw error;refresh(v=>v+1);}catch(e){setError((e as Error).message);}finally{setBusy(false);}}
 return <section className="panel"><div className="toolbar"><h2>Reported messages</h2><button className="secondary" onClick={()=>refresh(v=>v+1)}>Refresh</button></div>
 {error&&<p role="alert">{error}</p>}{loading?<p>Loading reports…</p>:!error&&!rows.length&&<p>No messages awaiting review.</p>}
 {rows.map(r=><article key={r.id}><strong>{r.subject}</strong><p>{r.reason}</p><blockquote>{r.body||'Photo message'}</blockquote>{r.image&&client&&<ReportPhoto client={client} path={r.image} bucket={r.bucket}/>}<small>{new Date(r.created_at).toLocaleString()}</small><div><button className="secondary" disabled={busy} onClick={()=>void resolve(r.id)}>Mark reviewed</button></div></article>)}</section>;
}

function ReportPhoto({client,path,bucket}:{client:SupabaseClient;path:string;bucket:string}){
 const [url,setUrl]=useState(''),[failed,setFailed]=useState(false),[revision,retry]=useState(0);
 useEffect(()=>{let active=true;void client.storage.from(bucket).createSignedUrl(path,300).then(({data,error})=>{if(active){setUrl(data?.signedUrl??'');setFailed(!!error);}});return()=>{active=false;};},[client,path,bucket,revision]);
 return failed?<button onClick={()=>retry(n=>n+1)}>Retry photo</button>:url?<img src={url} alt="Reported message attachment" style={{maxWidth:320,maxHeight:240,objectFit:'contain'}} onError={()=>setFailed(true)}/>:<p>Loading photo…</p>;
}
