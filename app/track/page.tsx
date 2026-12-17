"use client";
import {useCallback,useEffect,useState} from "react";
import {useSearchParams} from "next/navigation";
import Link from "next/link";
import {CheckCircle2,Clock3,ChefHat,PackageCheck,RefreshCw,Utensils,ShoppingBag} from "lucide-react";
import {createClient} from "@/lib/supabase/client";

type TrackedOrder={
 order_id:string;order_no:number;order_type:"dine_in"|"pickup";table_number:number|null;
 customer_name:string|null;status:"new"|"preparing"|"ready"|"completed"|"cancelled";
 payment_status:"paid"|"unpaid";total:number;created_at:string;
 items:{product_name:string;quantity:number;unit_price:number;line_total:number}[];
};
const stages=[
 {key:"new",title:"Order received",description:"The restaurant has received your order.",icon:ShoppingBag},
 {key:"preparing",title:"Preparing your order",description:"Our kitchen team is preparing your food.",icon:ChefHat},
 {key:"ready",title:"Ready",description:"Your order is ready. Please collect it or wait for service.",icon:PackageCheck},
 {key:"completed",title:"Completed",description:"Your order has been served or handed over. Enjoy!",icon:CheckCircle2}
] as const;
export default function TrackOrderPage(){
 const params=useSearchParams();
 const orderId=params.get("order_id")||"";
 const token=params.get("token")||"";
 const [order,setOrder]=useState<TrackedOrder|null>(null);
 const [error,setError]=useState("");
 const [loading,setLoading]=useState(true);
 const [updated,setUpdated]=useState("");
 const load=useCallback(async()=>{
  if(!orderId||!token){setError("This tracking link is incomplete. Please use the link shown after placing your order.");setLoading(false);return}
  try{
   const {data,error:rpcError}=await createClient().rpc("get_public_order_tracking",{p_order_id:orderId,p_tracking_token:token});
   if(rpcError)throw rpcError;
   if(!data)throw new Error("We could not find this order. Please check that you opened the tracking link from your order confirmation.");
   setOrder(data as TrackedOrder);setError("");setUpdated(new Date().toLocaleTimeString([],{hour:"2-digit",minute:"2-digit"}));
  }catch(e){if(!order)setError(e instanceof Error?e.message:"Order tracking is temporarily unavailable.");}
  finally{setLoading(false)}
 },[orderId,token,order]);
 useEffect(()=>{let alive=true;const run=async()=>{if(alive)await load()};void run();const timer=window.setInterval(()=>void run(),7000);return()=>{alive=false;window.clearInterval(timer)}},[load]);
 const current=order?stages.findIndex(s=>s.key===order.status):-1;
 const money=(n:number)=>new Intl.NumberFormat("en-SA",{minimumFractionDigits:2,maximumFractionDigits:2}).format(Number(n))+" SAR";
 return <main style={{minHeight:"100vh",background:"#f4eee6",padding:"28px 14px 50px",color:"#28221d"}}>
  <div style={{maxWidth:680,margin:"0 auto"}}>
   <header style={{display:"flex",alignItems:"center",justifyContent:"space-between",gap:12,marginBottom:22}}>
    <Link href="/" style={{textDecoration:"none",color:"#8e492d",fontWeight:900,letterSpacing:1}}>TAWOOK BASHA</Link>
    <span style={{fontSize:11,color:"#8a7b6d"}}>LIVE ORDER TRACKING</span>
   </header>
   <section style={{background:"#fffaf4",border:"1px solid #e6d8c9",borderRadius:18,padding:22,boxShadow:"0 12px 35px #38271b0b"}}>
    <div style={{display:"flex",alignItems:"center",gap:10,color:"#a95532"}}><Utensils size={20}/><span style={{fontSize:11,fontWeight:900,letterSpacing:1.5}}>YOUR ORDER</span></div>
    {loading&&!order?<p style={{padding:28,textAlign:"center",color:"#88796d"}}>Loading your order…</p>:error&&!order?<div style={{padding:"25px 5px",textAlign:"center"}}><p style={{color:"#a33d27"}}>{error}</p><button onClick={()=>{setLoading(true);void load()}} style={{padding:"10px 16px",border:0,borderRadius:8,background:"#ad5734",color:"white",fontWeight:800}}>Try again</button></div>:order&&<>
     <div style={{display:"flex",justifyContent:"space-between",alignItems:"flex-start",gap:12,marginTop:12,flexWrap:"wrap"}}>
      <div><div style={{fontSize:12,color:"#8b7c6e"}}>Order number</div><div style={{fontSize:34,fontWeight:900,color:"#a95532"}}>#{order.order_no}</div><div style={{fontSize:12,color:"#827468"}}>{order.order_type==="pickup"?"Pickup order":"Dine in · Table "+order.table_number}</div></div>
      <div style={{textAlign:"right"}}><div style={{fontSize:11,color:"#8b7c6e"}}>Order total</div><b style={{fontSize:20}}>{money(order.total)}</b><div style={{fontSize:11,color:order.payment_status==="paid"?"#27734c":"#9a682a",fontWeight:800,marginTop:5}}>{order.payment_status==="paid"?"PAID":"PAY AT RESTAURANT"}</div></div>
     </div>
     <div style={{marginTop:20,padding:"14px 15px",borderRadius:12,background:"#f4eee6"}}>
      <div style={{fontSize:11,color:"#8b7c6e",fontWeight:800,letterSpacing:1}}>CURRENT STATUS</div>
      <div style={{fontSize:20,fontWeight:900,marginTop:4}}>{order.status==="new"?"Order received":order.status==="preparing"?"Preparing your order":order.status==="ready"?"Ready for service":order.status==="completed"?"Completed":"Cancelled"}</div>
      <div style={{fontSize:11,color:"#8b7c6e",marginTop:5}}>Automatically refreshes · Last updated {updated||"just now"}</div>
     </div>
     {order.status==="cancelled"?<p style={{marginTop:18,color:"#a33d27",fontWeight:700}}>This order has been cancelled. Please speak to the restaurant team.</p>:<div style={{marginTop:22}}>
      {stages.map((stage,index)=>{const Icon=stage.icon;const done=index<=current;const active=index===current;return <div key={stage.key} style={{display:"flex",gap:13,minHeight:76}}>
       <div style={{display:"flex",flexDirection:"column",alignItems:"center",width:36,flex:"0 0 36px"}}><div style={{width:34,height:34,borderRadius:"50%",display:"grid",placeItems:"center",background:done?"#a95532":"#eee5db",color:done?"white":"#a79889",boxShadow:active?"0 0 0 5px #a9553220":"none"}}><Icon size={17}/></div>{index<stages.length-1&&<div style={{width:2,flex:1,minHeight:34,background:index<current?"#bd704e":"#e6d9cb"}}/>}</div>
       <div style={{paddingBottom:17}}><div style={{fontWeight:900,color:done?"#33271f":"#9b8c7e"}}>{stage.title}{active?" · NOW":""}</div><div style={{fontSize:12,color:"#897a6d",marginTop:4,lineHeight:1.5}}>{stage.description}</div></div>
      </div>})}
     </div>}
     <div style={{borderTop:"1px solid #eee3d7",marginTop:8,paddingTop:17}}>
      <h2 style={{fontFamily:"Georgia,serif",fontSize:19,margin:"0 0 10px"}}>Order details</h2>
      {order.items.map((item,i)=><div key={i} style={{display:"flex",justifyContent:"space-between",gap:12,padding:"9px 0",borderBottom:"1px solid #f0e8df",fontSize:13}}><span><b>{item.quantity} ×</b> {item.product_name}</span><b>{money(item.line_total)}</b></div>)}
      <div style={{display:"flex",justifyContent:"space-between",paddingTop:13,fontWeight:900}}><span>Total</span><span>{money(order.total)}</span></div>
     </div>
    </>}
   </section>
   <p style={{textAlign:"center",fontSize:11,color:"#8b7c6e",marginTop:18}}>Keep this private tracking link to check your order status. For help, please ask our restaurant team.</p>
  </div>
 </main>
}
