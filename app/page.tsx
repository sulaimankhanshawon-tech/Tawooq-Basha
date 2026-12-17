import Link from "next/link";
import { ArrowRight, ChefHat, Clock3, MapPin, ShoppingBag, Utensils, Instagram } from "lucide-react";
import { restaurant } from "@/lib/config";

export default function Home() {
  return (
    <main className="customer-site" dir="ltr">
      <div className="customer-topline">
        <span>✦ FRESHLY PREPARED</span><span>TAWOOK BASHA · RESTAURANT</span><span>✦ MADE WITH CARE</span>
      </div>
      <header className="customer-header">
        <div className="customer-header-inner">
          <div className="customer-brand"><div className="brand-mark"><ChefHat size={22} /></div><div><b>TAWOOK <i>BASHA</i></b><small>GRILL · FLAVOUR · HOSPITALITY</small></div></div>
          <div className="customer-header-actions"><span className="order-context">WELCOME</span><Link href="/order" className="language-switch">Explore menu <ArrowRight size={15} /></Link></div>
        </div>
      </header>
      <div className="customer-wrap">
        <section className="customer-hero" style={{ minHeight: 370 }}>
          <div className="hero-copy">
            <div className="eyebrow"><span /> WELCOME TO TAWOOK BASHA</div>
            <h1>Great taste.<br />A better way to order.</h1>
            <p>Discover your favourites, order from your table, or choose pickup. Freshly prepared and served with care.</p>
            <div className="hero-meta"><span><Utensils size={15} /> Freshly prepared</span><span><Clock3 size={15} /> Easy ordering</span><span><ShoppingBag size={15} /> Dine-in & pickup</span></div>
            <div style={{ display: "flex", gap: 11, flexWrap: "wrap", marginTop: 28 }}>
              <Link href="/order" className="add-dish" style={{ padding: "14px 19px", background: "#c65c32", borderRadius: 3, fontSize: 12 }}>Explore our menu <ArrowRight size={16} /></Link>
              <Link href="/order?type=pickup" className="visit-actions" style={{ padding: "13px 17px", border: "1px solid #ffffff55", color: "#f3e3d2", borderRadius: 3, fontSize: 12 }}>Order for pickup <ShoppingBag size={15} /></Link>
            </div>
          </div>
          <div className="hero-stamp"><span>TB</span><small>TAWOOK BASHA</small></div><div className="hero-glow" />
        </section>
        <section className="customer-section">
          <div className="customer-section-head"><div><div className="eyebrow dark"><span /> SIMPLE · QUICK · DELICIOUS</div><h2>Your table. Your favourites.</h2></div><span className="section-flourish">✳</span></div>
          <div className="offer-rail">
            <article className="premium-offer"><div className="offer-icon"><Utensils size={20} /></div><div className="offer-copy"><span>DINE IN</span><b>Scan. Choose. Enjoy.</b><small>Scan the QR code at your table to order directly.</small></div><strong>01<small>TABLE</small></strong></article>
            <article className="premium-offer"><div className="offer-icon"><ShoppingBag size={20} /></div><div className="offer-copy"><span>PICKUP</span><b>Order ahead.</b><small>Choose your favourites and collect when ready.</small></div><strong>02<small>TO GO</small></strong></article>
          </div>
        </section>
        <section className="customer-visit"><div><div className="eyebrow"><span /> COME VISIT US</div><h2>We look forward to serving you.</h2><p>Find our location or follow Tawook Basha for updates.</p></div><div className="visit-actions"><a href={restaurant.map} target="_blank" rel="noreferrer"><MapPin size={15} /> Directions</a><a href={restaurant.instagram} target="_blank" rel="noreferrer"><Instagram size={15} /> Instagram</a></div></section>
        <footer className="customer-footer"><span>TAWOOK BASHA</span><span>GOOD FOOD · GOOD MOMENTS</span></footer>
      </div>
    </main>
  );
}
