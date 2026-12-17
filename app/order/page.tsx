import { Suspense } from "react";
import OrderClient from "./order-client";
export default function OrderPage() {
  return <Suspense fallback={<div className="container" style={{padding:40}}>Loading menu…</div>}><OrderClient /></Suspense>;
}
