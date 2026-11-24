export function unreadOrders<T extends {id:string;created_at:string}>(orders:T[],seen:string,readIds:string[]):T[]{
 const cutoff=Date.parse(seen);
 if(!Number.isFinite(cutoff))return [];
 const read=new Set(readIds);
 return orders.filter(order=>Date.parse(order.created_at)>cutoff&&!read.has(order.id));
}
export const LOW_STOCK_THRESHOLD=5;
export function isLowStock(stock:number,active=true,published=true){return active&&published&&Number.isInteger(stock)&&stock>=0&&stock<=LOW_STOCK_THRESHOLD;}
export function stockAlertId(id:string,stock:number){return `stock:${id}:${stock}`;}
