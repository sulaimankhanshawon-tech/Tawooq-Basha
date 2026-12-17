import Link from "next/link";
import { ArrowRight, ChefHat, Clock3, MapPin, ShoppingBag, Utensils } from "lucide-react";
import { restaurant } from "@/lib/config";
export default function Home() {
 return <main className="container" style={{paddingTop:28,paddingBottom:50}}>
  <header style={{display:"flex",alignItems:"center",justifyContent:"space-between",marginBottom:28}}>
   <div style={{display:"flex",alignItems:"center",gap:10}}><div style={{background:"var(--green)",color:"white",borderRadius:13,padding:11}}><ChefHat/></div><div><b style={{fontSize:19}}>Tawook Basha</b><div className="muted" style={{fontSize:12}}>Restaurant ordering</div></div></div>
   <span className="muted" style={{fontSize:12}}>Staff: scan your private QR</span>
  </header>
  <section className="hero"><div style={{maxWidth:560}}><span className="pill" style={{background:"#ffffff25",color:"white"}}>WELCOME TO TAWOOK BASHA</span><h1 style={{fontSize:"clamp(34px,6vw,56px)",lineHeight:1.04,letterSpacing:-1.5,margin:"18px 0"}}>Good food.<br/>Easy ordering.</h1><p style={{color:"#d9eee1",lineHeight:1.7}}>Scan the QR code at your table or order for pickup. Choose your favourites and we’ll prepare them fresh.</p><div style={{display:"flex",gap:10,flexWrap:"wrap",marginTop:24}}><Link href="/order?type=pickup" className="btn" style={{background:"#fff",color:"var(--green)"}}>Order pickup <ShoppingBag size={17}/></Link><Link href="/order?type=dine_in&table=1" className="btn" style={{background:"#ffffff20",border:"1px solid #ffffff55"}}>View menu <ArrowRight size={17}/></Link></div></div></section>
  <section style={{display:"grid",gridTemplateColumns:"repeat(auto-fit,minmax(220px,1fr))",gap:14,marginTop:22}}>
   <div className="card" style={{padding:20}}><Utensils color="var(--green)"/><h3>Scan & dine in</h3><p className="muted" style={{fontSize:14,lineHeight:1.6}}>Each table has its own QR code. Your order goes straight to the cashier with your table number.</p></div>
   <div className="card" style={{padding:20}}><ShoppingBag color="var(--green)"/><h3>Pickup orders</h3><p className="muted" style={{fontSize:14,lineHeight:1.6}}>Order ahead and collect when it’s ready. Pickup orders are clearly separated.</p></div>
   <div className="card" style={{padding:20}}><Clock3 color="var(--green)"/><h3>Pay at the restaurant</h3><p className="muted" style={{fontSize:14,lineHeight:1.6}}>No online payment. Pay the cashier after your meal or when collecting.</p></div>
  </section>
  <footer style={{marginTop:28,display:"flex",gap:18,flexWrap:"wrap",fontSize:14}}><a href={restaurant.map} target="_blank" rel="noreferrer"><MapPin size={15} style={{display:"inline",verticalAlign:"middle"}}/> Location & directions</a><a href={restaurant.instagram} target="_blank" rel="noreferrer">Instagram</a></footer>
 </main>;
}
