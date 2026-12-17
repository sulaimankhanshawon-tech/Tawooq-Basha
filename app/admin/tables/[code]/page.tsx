import Link from "next/link";
import {QRCodeSVG} from "qrcode.react";

type Props={params:Promise<{code:string}>};

export default async function TableQrPage({params}:Props){
 const {code}=await params;
 const pickup=code==="pickup";
 const match=code.match(/^table-(10|[1-9])$/);
 if(!pickup&&!match){
  return <main style={{minHeight:"100vh",display:"grid",placeItems:"center",padding:24,fontFamily:"Arial,sans-serif",background:"#f3f8f4"}}><div style={{background:"#fff",padding:32,borderRadius:20,textAlign:"center"}}><h1>QR page not found</h1><Link href="/admin">Back to admin</Link></div></main>;
 }
 const table=match?Number(match[1]):null;
 const title=pickup?"Pickup Order":"Table "+table;
 const target=pickup?"https://tawook-basha.vercel.app/order?type=pickup":`https://tawook-basha.vercel.app/order?table=${table}`;
 return <main style={{minHeight:"100vh",background:"#f1f7f2",padding:"28px 16px",fontFamily:"Arial,Helvetica,sans-serif",display:"flex",flexDirection:"column",alignItems:"center",color:"#173b2a"}}>
  <div className="no-print" style={{width:"100%",maxWidth:720,display:"flex",justifyContent:"space-between",alignItems:"center",marginBottom:18}}>
   <Link href="/admin" style={{color:"#176b45",fontWeight:700,textDecoration:"none"}}>← Back to QR codes</Link>
   <button onClick={()=>{}} style={{display:"none"}} aria-hidden="true"> </button>
   <button className="print-button" onClick={()=>{}} style={{background:"#176b45",color:"#fff",border:0,borderRadius:10,padding:"12px 20px",fontWeight:800,fontSize:15,cursor:"pointer"}}>Print QR code</button>
  </div>
  <section style={{width:"100%",maxWidth:620,background:"#fff",borderRadius:24,padding:"34px 24px",textAlign:"center",boxShadow:"0 12px 40px rgba(20,70,43,.10)",borderTop:"8px solid #176b45"}}>
   <img src="/icon.svg" alt="Tawook Basha logo" width="86" height="86" style={{objectFit:"contain",margin:"0 auto 12px",display:"block"}}/>
   <div style={{fontSize:13,fontWeight:800,letterSpacing:3,color:"#b47b24",textTransform:"uppercase"}}>Welcome to</div>
   <h1 style={{fontSize:36,fontWeight:900,color:"#176b45",margin:"8px 0 4px"}}>Tawook Basha</h1>
   <div style={{width:72,height:3,background:"#e8bd65",margin:"14px auto 22px",borderRadius:9}}/>
   <div style={{fontSize:25,fontWeight:900,marginBottom:8}}>{title}</div>
   <p style={{fontSize:17,lineHeight:1.5,color:"#53675b",margin:"0 auto 22px",maxWidth:390}}>Scan the QR code for menu and place an order</p>
   <div style={{display:"inline-block",padding:14,border:"2px solid #dcebe0",borderRadius:18,background:"#fff"}}>
    <QRCodeSVG value={target} size={280} level="H" includeMargin/>
   </div>
   <p style={{fontSize:13,color:"#6b7e71",margin:"18px 0 0"}}>{pickup?"Order for pickup and pay when collecting.":"Your order will be sent directly to our team."}</p>
   <div style={{marginTop:26,paddingTop:16,borderTop:"1px solid #e5eee7",fontSize:12,fontWeight:700,color:"#176b45",letterSpacing:1}}>THANK YOU FOR CHOOSING TAWOOK BASHA</div>
  </section>
  <style>{`@media print{body{background:#fff!important}.no-print{display:none!important}main{padding:0!important;background:#fff!important}section{box-shadow:none!important;border:0!important;border-top:8px solid #176b45!important;max-width:none!important;width:100%!important}.print-button{display:none!important}@page{size:A4;margin:15mm}}`}</style>
  <script/>
 </main>;
}
