export type Row = Record<string, unknown>;
export function newProductDraft(token: string): Row {
  return {slug:`product-${token}`,category_id:null,name:{en:'',ar:'',ckb:''},description:{en:'',ar:'',ckb:''},keywords:'',active:false,featured:false,image_url:null};
}
export function newVariantDraft(productId: string, token: string): Row {
  return {product_id:productId,sku:`ZE-${token.toUpperCase()}`,attributes:{color:''},price:null,original_price:null,stock:0,active:true};
}
export function saveError(error: {code?:string;message:string}): string {
  if(error.code==='23503'&&error.message.includes('coupon_redemptions'))return 'This code has recorded redemptions. Keep its code and disable it, or create a new campaign.';
  if(error.code==='23505'&&error.message.includes('coupons'))return 'That discount code already exists. Choose another code.';
  if(error.code==='23505')return error.message.includes('sku')?'That SKU already exists. Enter a different SKU.':'That product link already exists. Change the product link and save again.';
  return error.message;
}
export const transitions: Record<string, string[]> = {
  placed: ['confirmed', 'cancelled'], confirmed: ['preparing', 'cancelled'],
  preparing: ['shipped', 'cancelled'], shipped: ['out_for_delivery'],
  out_for_delivery: ['delivered', 'failed_delivery'], failed_delivery: ['out_for_delivery', 'returned'],
  delivered: ['returned'], returned: ['refunded'],
};
export function validateRecord(table: string, value: Row): string | null {
  if(table==='customer_gifts'){
    const title=String((value.title as Row)?.en??'').trim(),details=String((value.description as Row)?.en??'').trim();
    if(!title||title.length>150)return 'Enter an English gift title of up to 150 characters.';
    if(!details||details.length>3000)return 'Enter gift details and how to receive it (up to 3,000 characters).';
    const start=Date.parse(String(value.starts_at)),end=Date.parse(String(value.ends_at));
    if(!Number.isFinite(start)||!Number.isFinite(end)||end<=start)return 'Set valid gift dates, with the end after the start.';
  }
  if(table==='delivery_drivers'){
    if(String(value.name??'').trim().length<2||String(value.name??'').trim().length>100)return 'Enter a driver name from 2 to 100 characters.';
    if(value.phone&&!/^\+?[0-9]{10,15}$/.test(String(value.phone)))return 'Use a phone number with 10–15 digits and optional leading +, or leave blank.';
  }
  if(table==='coupons'){
    if(value.max_uses!==null&&value.max_uses!==undefined&&(!Number.isSafeInteger(value.max_uses)||Number(value.max_uses)<1||Number(value.max_uses)>1000000000))return 'Maximum redemptions must be a whole number from 1 to 1,000,000,000, or blank for unlimited.';
    if(!/^[A-Z0-9][A-Z0-9_-]{1,31}$/.test(String(value.code??'')))return 'Use 2–32 uppercase letters, numbers, hyphens or underscores for the code.';
    if(!Number.isInteger(value.percent)||Number(value.percent)<1||Number(value.percent)>70)return 'Discount must be a whole percentage from 1 to 70.';
    if(!Number.isSafeInteger(value.minimum)||Number(value.minimum)<0||Number(value.minimum)>1000000000)return 'Minimum order must be a whole IQD amount from 0 to 1,000,000,000.';
    const start=Date.parse(String(value.starts_at)),end=Date.parse(String(value.ends_at));
    if(!Number.isFinite(start)||!Number.isFinite(end)||end<=start)return 'Set valid start and end dates, with the end after the start.';
  }
  if(table==='banners'){
    if(!String((value.title as Row)?.en??'').trim())return 'Enter an English banner title.';
    for(const [key,max] of [['title',60],['subtitle',90],['eyebrow',24],['cta_label',22]] as const){
      if(value[key]&&Object.values(value[key] as Row).some(v=>typeof v!=='string'||v.length>max))return `Keep each ${key.replaceAll('_',' ')} translation within ${max} characters.`;
    }
    if(value.layout&&!['split','background'].includes(String(value.layout)))return 'Choose a supported banner layout.';
    if(value.destination&&!['catalog','offers'].includes(String(value.destination)))return 'Choose a supported banner destination.';
    if(value.image_fit&&!['cover','contain'].includes(String(value.image_fit)))return 'Choose how the image fits.';
    for(const key of ['image_position_x','image_position_y'])if(value[key]!==undefined&&(!Number.isInteger(value[key])||Number(value[key])<0||Number(value[key])>100))return 'Image focus must be a whole percentage from 0 to 100.';
    if(!['purple','sunset','ocean','emerald','midnight','rose'].includes(String(value.gradient)))return 'Choose a banner gradient.';
    const start=Date.parse(String(value.starts_at)),end=Date.parse(String(value.ends_at));
    if(!Number.isFinite(start)||!Number.isFinite(end)||end<=start)return 'Enter valid start and end dates, with the end after the start.';
  }
  if (['products','banners','customer_gifts'].includes(table)&&value.image_url) {
    try { if (!['https:', 'http:'].includes(new URL(String(value.image_url)).protocol)) return 'Enter an HTTP or HTTPS image URL.'; }
    catch { return 'Enter a valid image URL.'; }
  }
  if (table === 'products') {
    if(value.brand&&String(value.brand).length>100)return 'Brand must be at most 100 characters.';
    if(value.condition&&!['unspecified','new','used','refurbished'].includes(String(value.condition)))return 'Choose a product condition.';
    if (!String((value.name as Row)?.en ?? '').trim()) return 'Enter an English product name.';
    if (!/^[a-z0-9]+(?:-[a-z0-9]+)*$/.test(String(value.slug ?? ''))) return 'Use lowercase words separated by hyphens for the slug.';
  }
  if (table === 'product_variants') {
    if (!String(value.product_id ?? '').trim()) return 'Choose a product.';
    if (!String(value.sku ?? '').trim()) return 'Enter a unique SKU.';
    if (!Number.isSafeInteger(value.price) || Number(value.price) <= 0 || Number(value.price) > 1000000000) return 'Price must be a positive whole IQD amount, up to 1,000,000,000.';
    if (!Number.isSafeInteger(value.stock) || Number(value.stock) < 0) return 'Stock must be a nonnegative whole number.';
    if (value.original_price !== null && value.original_price !== undefined && (!Number.isSafeInteger(value.original_price) || Number(value.original_price) < Number(value.price))) return 'Earlier price must be at least the current price, or left blank.';
  }
  return null;
}
