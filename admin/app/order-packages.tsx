'use client';
import {useEffect,useState} from 'react';
import type {SupabaseClient} from '@supabase/supabase-js';

type Package = {id:string;store_name:string;seller_id:string|null;stage:string};
export default function OrderPackages({client,orderId,onChanged}:{client:SupabaseClient|null;orderId:string;onChanged:()=>void}){
  const [rows,setRows]=useState<Package[]>([]);
  const [error,setError]=useState('');
  const [busy,setBusy]=useState(false);
  const [revision,refresh]=useState(0);
  useEffect(()=>{
    if(!client)return;
    let active=true;
    void client.from('order_packages').select('id,store_name,seller_id,stage').eq('order_id',orderId).order('store_name').then(({data,error})=>{
      if(active){setRows(data??[]);setError(error?.message??'');}
    });
    return ()=>{active=false;};
  },[client,orderId,revision]);
  async function advance(row:Package,stage:string){
    if(!client||busy)return;
    if(stage==='delivered'&&!confirm('Confirm the customer received this package? This starts its 24-hour return period.'))return;
    setBusy(true);
    try {
      const {error}=await client.rpc('admin_package_stage',{p_package:row.id,p_stage:stage});
      if(error)throw error;
      refresh(n=>n+1);onChanged();
    } catch(e){setError((e as Error).message);}finally{setBusy(false);}
  }
  if(error)return <p role="alert">{error}</p>;
  if(rows.length<2)return null;
  return <section><h3>Packages ({rows.length})</h3>{rows.map(row=>{
    const actions=row.stage==='out_for_delivery'?['delivered','failed_delivery']:
      ['shipped','failed_delivery'].includes(row.stage)?['out_for_delivery']:
      !row.seller_id&&row.stage==='placed'?['shipped']:[];
    return <article className="address-card" key={row.id}><strong>{row.store_name}</strong><span>{row.stage.replaceAll('_',' ')}</span>
      {actions.map(stage=><button type="button" className="secondary" disabled={busy} key={stage} onClick={()=>void advance(row,stage)}>Mark {stage.replaceAll('_',' ')}</button>)}</article>;
  })}</section>;
}
