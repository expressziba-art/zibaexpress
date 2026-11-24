'use client';
import type {SupabaseClient} from '@supabase/supabase-js';
type Row=Record<string,unknown>;
export default function SellerProductReview({row,client}:{row:Row;client:SupabaseClient|null}){
 const media=(row.media??[]) as {kind:string;path:string}[],variants=(row.variants??[]) as {sku:string;price:number;original_price?:number;stock:number;attributes:Row}[];
 return <details><summary>Full product details · {media.length} media · {variants.length} variants</summary>
 {row.original_price!=null&&<p>Earlier price: <s>{Number(row.original_price).toLocaleString()} IQD</s> → {Number(row.price).toLocaleString()} IQD</p>}
 <dl>{Object.entries((row.details??{}) as Row).map(([key,value])=><div key={key}><dt>{key.replaceAll('_',' ')}</dt><dd>{String(value)}</dd></div>)}</dl>
 <div style={{display:'flex',flexWrap:'wrap',gap:8}}>{client&&media.map(m=>{const url=client.storage.from(m.kind==='video'?'seller-product-videos':'seller-product-photos').getPublicUrl(m.path).data.publicUrl;return m.kind==='video'?<video key={m.path} src={url} controls preload="metadata" style={{width:220,maxWidth:'100%'}}/>:<a key={m.path} href={url} target="_blank" rel="noreferrer"><img src={url} alt="Product photo" width={100} height={100} style={{objectFit:'cover'}}/></a>;})}</div>
 {variants.length>0&&<div style={{overflowX:'auto'}}><table><thead><tr><th>SKU</th><th>Options</th><th>Price</th><th>Earlier price</th><th>Stock</th></tr></thead><tbody>{variants.map(v=><tr key={v.sku}><td>{v.sku}</td><td>{Object.entries(v.attributes??{}).map(([k,x])=>`${k}: ${x}`).join(' · ')}</td><td>{v.price.toLocaleString()} IQD</td><td>{v.original_price?.toLocaleString()??'—'}</td><td>{v.stock}</td></tr>)}</tbody></table></div>}
 </details>;
}
