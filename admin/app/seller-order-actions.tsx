'use client';
import {useState} from 'react';
import type {SupabaseClient} from '@supabase/supabase-js';
export type SellerOrderProgress={seller_id:string;accepted_at?:string|null;preparing_at?:string|null;ready_at?:string|null;cancellation_decision?:string|null;cancellation_reason?:string;admin_note?:string;seller_applications?:{store_name:string}|null};
export default function SellerOrderActions({client,orderId,rows,onChanged}:{client:SupabaseClient|null;orderId:string;rows:SellerOrderProgress[];onChanged:()=>void}){
 const [busy,setBusy]=useState(false),[error,setError]=useState('');
 async function decide(row:SellerOrderProgress,approve:boolean){
  if(!client)return;
  const note=window.prompt(approve?'Note to seller. Approving cancels this order and restores stock. Orders containing other sellers must be reviewed separately.':'Reason for declining the cancellation request:',row.admin_note??'');
  if(note===null)return;
  if(approve&&!window.confirm('Cancel this order? The customer will be notified.'))return;
  setBusy(true);setError('');
  try{const {error}=await client.rpc('admin_seller_cancellation',{p_order:orderId,p_seller:row.seller_id,p_approve:approve,p_note:note});if(error)throw error;onChanged();}catch(e){setError(e instanceof Error?e.message:(e as {message?:string}).message??'Could not update the request.');}finally{setBusy(false);}
 }
 if(!rows.length)return null;
 return <section><h3>Seller preparation</h3>{error&&<p role="alert" className="message">{error}</p>}{rows.map(row=><article className="address-card" key={row.seller_id}><strong>{row.seller_applications?.store_name??row.seller_id}</strong><p>{row.ready_at?'Ready for pickup':row.preparing_at?'Preparing':row.accepted_at?'Accepted by seller':'Awaiting seller acceptance'}</p>{row.cancellation_reason&&<p style={{color:'#b42318'}}>Cancellation: {row.cancellation_reason} · {row.cancellation_decision}</p>}{row.admin_note&&<p>{row.admin_note}</p>}{row.cancellation_decision==='requested'&&<div className="toolbar"><button disabled={busy} className="secondary" onClick={()=>void decide(row,true)}>Approve cancellation</button><button disabled={busy} className="secondary" onClick={()=>void decide(row,false)}>Decline request</button></div>}</article>)}</section>;
}
