import { Suspense } from "react";
import OrderClient from "./order/order-client";

export default function Home() {
  return (
    <Suspense fallback={<div className="container" style={{padding:40}}>Loading Tawook Basha…</div>}>
      <OrderClient />
    </Suspense>
  );
}
