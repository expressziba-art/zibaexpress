'use client';
import {AdminText} from './admin-language';

import {useEffect,useState} from 'react';
import type {SupabaseClient} from '@supabase/supabase-js';
type Settlement={order_id:string;seller_id:string;number:number;total:number;store_name:string;gross:number;discount:number;commission:number;shipping:number;net:number;cod_received:boolean;release_after:string|null;return_hold:boolean};
type Withdrawal={id:string;seller_id:string;amount:number;destination:string;status:string;reference:string;note:string;created_at:string;seller_applications?:{store_name:string}};
const money=(n:number)=>`${n.toLocaleString()} IQD`;
export default function SellerWallet({client}:{client:SupabaseClient|null}){
 const [queue,setQueue]=useState<Settlement[]>([]),[withdrawals,setWithdrawals]=useState<Withdrawal[]>([]),[commission,setCommission]=useState('0'),[shipping,setShipping]=useState('0');
 const [loading,setLoading]=useState(true),[busy,setBusy]=useState(false),[error,setError]=useState(''),[message,setMessage]=useState('');
 async function load(settings=false){
  if(!client){setLoading(false);return;}
  try{
   const [q,w,s]=await Promise.all([client.rpc('admin_wallet_queue'),client.from('seller_withdrawals').select('*,seller_applications(store_name)').order('created_at',{ascending:false}).limit(200),settings?client.from('seller_wallet_settings').select('*').single():Promise.resolve(null)]);
   if(q.error||w.error||s?.error)throw q.error||w.error||s?.error;
   setQueue(q.data??[]);setWithdrawals((w.data??[]) as Withdrawal[]);
   if(s?.data){setCommission(String(s.data.commission_bps/100));setShipping(String(s.data.shipping_fee));}
   setError('');
  }catch(e){setError((e as Error).message??'Could not load wallet records. Retry.');}finally{setLoading(false);}
 }
 useEffect(()=>{void load(true);const timer=setInterval(()=>void load(),20000);return()=>clearInterval(timer);},[client]);
 async function act(name:string,params:Record<string,unknown>,success:string){
  if(!client||busy)return;setBusy(true);setError('');setMessage('');
  try{const r=await client.rpc(name,params);if(r.error)throw r.error;setMessage(success);await load();}catch(e){setError((e as Error).message??'Action failed. Refresh before retrying.');}finally{setBusy(false);}
 }
 return <>
  <section className="panel"><div className="toolbar"><h2>Seller earnings & wallets</h2><button className="secondary" disabled={busy} onClick={()=>void load(true)}>Refresh</button></div>
   <p className="muted">COD reconciliation → end of 24-hour return window → settlement → withdrawal. Recording a payout does not transfer money.</p>
   {loading&&<p>Loading financial records…</p>}{error&&<p role="alert" style={{color:'#b42318'}}>{error}</p>}{message&&<p role="status">{message}</p>}
   <form onSubmit={e=>{e.preventDefault();const bps=Math.round(Number(commission)*100),fee=Number(shipping);if(!Number.isFinite(bps)||bps<0||bps>10000||!Number.isSafeInteger(fee)||fee<0){setError('Enter a commission from 0–100% and a whole IQD shipping charge.');return;}if(confirm('Apply these seller charges to new orders? Existing orders keep their original rates.'))void act('admin_wallet_settings',{p_commission_bps:bps,p_shipping:fee},'Seller charges saved for new orders.');}}>
    <h3>Seller charge settings</h3><div style={{display:'flex',gap:16,flexWrap:'wrap'}}><label>Commission (%)<input type="number" min="0" max="100" step="0.01" required value={commission} onChange={e=>setCommission(e.target.value)}/></label><label>Seller shipping charge per order (IQD)<input type="number" min="0" max="100000000" step="1" required value={shipping} onChange={e=>setShipping(e.target.value)}/></label><button className="primary" disabled={busy||loading}>Save charges</button></div>
    <p className="muted">Both start at zero. Commission is calculated after the allocated coupon discount. Shipping is charged once per seller per order, separately from customer delivery fees. Existing orders start with zero seller charges. Returned orders reverse their settlement and its deductions.</p>
   </form>
  </section>
  <section className="panel"><h3>Pending settlements</h3><p className="muted">Delivered orders only. COD amount must match the entire customer order total, including delivery. Never record collection before receiving the funds.</p>
   {!loading&&!queue.length&&<p>No delivered orders awaiting settlement.</p>}
   {queue.map(r=><SettlementCard key={`${r.order_id}-${r.seller_id}`} row={r} busy={busy} act={act}/>)}</section>
  <section className="panel"><h3>Withdrawals & payout history</h3><p className="muted">Latest 200 requests. Requested funds are reserved immediately. Record a payment only after paying the seller externally.</p>
   {!loading&&!withdrawals.length&&<p>No withdrawal requests yet.</p>}
   {withdrawals.map(r=><WithdrawalCard key={r.id} row={r} busy={busy} act={act}/>)}
  </section>
 </>;
}
type Act=(name:string,params:Record<string,unknown>,success:string)=>Promise<void>;
function SettlementCard({row:r,busy,act}:{row:Settlement;busy:boolean;act:Act}){
 const [received,setReceived]=useState(''),[reference,setReference]=useState('');
 const ready=r.cod_received&&!r.return_hold&&r.release_after&&Date.parse(r.release_after)<=Date.now();
 return <article style={{borderTop:'1px solid var(--border)',padding:'18px 0'}}><h4>#{r.number} · {r.store_name}</h4>
  <p>Gross {money(r.gross)} − discount {money(r.discount)} − commission {money(r.commission)} − seller shipping {money(r.shipping)} = <strong>{money(r.net)}</strong></p>
  <p>{r.return_hold?'Return under review — settlement blocked':r.release_after?`Return window ends ${new Date(r.release_after).toLocaleString()}`:'Delivery timestamp missing'}</p>
  {!r.cod_received?<form onSubmit={e=>{e.preventDefault();if(confirm(`Confirm ${money(Number(received))} was physically collected for the entire order #${r.number}?`))void act('admin_reconcile_cod',{p_order:r.order_id,p_amount:Number(received),p_reference:reference},'COD receipt recorded.');}}>
   <p>Customer total to reconcile: <strong>{money(r.total)}</strong></p><div style={{display:'flex',gap:8,flexWrap:'wrap'}}><input aria-label="Amount collected" placeholder="Collected IQD" required type="number" min="0" step="1" value={received} onChange={e=>setReceived(e.target.value)}/><input aria-label="Collection receipt reference" placeholder="Receipt / collection reference" required minLength={3} maxLength={200} value={reference} onChange={e=>setReference(e.target.value)}/><button className="secondary" disabled={busy}>Record COD collection</button></div>
  </form>:<p>✓ COD collection reconciled</p>}
  <button style={{marginTop:12}} className="primary" disabled={busy||!ready} onClick={()=>{if(confirm(`Post ${money(r.net)} to ${r.store_name}'s wallet?`))void act('admin_settle_seller',{p_order:r.order_id,p_seller:r.seller_id},'Settlement posted.');}}>Release seller settlement</button>
 </article>;
}
function WithdrawalCard({row:r,busy,act}:{row:Withdrawal;busy:boolean;act:Act}){
 const [reference,setReference]=useState(''),[note,setNote]=useState('');
 return <article style={{padding:'16px 0',borderTop:'1px solid var(--border)'}}><h4>{r.seller_applications?.store_name??r.seller_id} · {money(r.amount)} · {r.status}</h4><small>{new Date(r.created_at).toLocaleString()} · {r.id}</small><p style={{whiteSpace:'pre-wrap'}}>{r.destination}</p>
  {r.status==='requested'?<div style={{display:'flex',gap:8,flexWrap:'wrap'}}><input aria-label="Payout reference" placeholder="Payment reference (required to mark paid)" maxLength={200} value={reference} onChange={e=>setReference(e.target.value)}/><input aria-label="Payout note" placeholder="Note / rejection reason" maxLength={500} value={note} onChange={e=>setNote(e.target.value)}/><button className="primary" disabled={busy||reference.trim().length<3} onClick={()=>{if(confirm(`Confirm ${money(r.amount)} has actually been paid to this seller? This does not initiate a transfer.`))void act('admin_resolve_withdrawal',{p_id:r.id,p_action:'paid',p_reference:reference,p_note:note},'Payout recorded.');}}>Record payment</button><button className="secondary" disabled={busy||note.trim().length<3} onClick={()=>{if(confirm('Reject this withdrawal and release its reserved funds?'))void act('admin_resolve_withdrawal',{p_id:r.id,p_action:'rejected',p_reference:'',p_note:note},'Withdrawal rejected; funds released.');}}>Reject request</button></div>:<p>{r.reference} {r.note}</p>}
 </article>;
}
