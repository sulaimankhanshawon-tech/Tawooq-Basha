import { NextResponse } from "next/server";
import { createClient } from "@supabase/supabase-js";
export async function POST(request: Request) {
  try {
    const url=process.env.NEXT_PUBLIC_SUPABASE_URL, key=process.env.NEXT_PUBLIC_SUPABASE_ANON_KEY;
    if(!url||!key) return NextResponse.json({error:"Ordering is not configured yet. Please contact the restaurant."},{status:503});
    const body=await request.json();
    if(!["dine_in","pickup"].includes(body.order_type)) return NextResponse.json({error:"Invalid order type."},{status:400});
    if(body.order_type==="dine_in"&&(!Number.isInteger(body.table_number)||body.table_number<1||body.table_number>500)) return NextResponse.json({error:"Invalid table number. Scan your table QR again."},{status:400});
    const phoneDigits=typeof body.customer_phone==="string"?body.customer_phone.replace(/\D/g,""):"";
    if(phoneDigits.length<9||phoneDigits.length>15) return NextResponse.json({error:"Please enter a valid mobile number (9–15 digits). Your phone number is required for order updates and loyalty stamps."},{status:400});
    if(!Array.isArray(body.items)||body.items.length<1||body.items.length>30) return NextResponse.json({error:"Your cart is empty or too large."},{status:400});
    const items=body.items.map((i:{product_id:string;quantity:number})=>({product_id:String(i.product_id),quantity:Number(i.quantity)}));
    if(items.some((i:{product_id:string;quantity:number})=>! /^[0-9a-f-]{36}$/i.test(i.product_id)||!Number.isInteger(i.quantity)||i.quantity<1||i.quantity>20)) return NextResponse.json({error:"Invalid cart item."},{status:400});
    const db=createClient(url,key,{auth:{persistSession:false}});
    const {data,error}=await db.rpc("create_customer_order",{p_order_type:body.order_type,p_table_number:body.order_type==="dine_in"?body.table_number:null,p_customer_name:typeof body.customer_name==="string"?body.customer_name.slice(0,100):null,p_customer_phone:typeof body.customer_phone==="string"?body.customer_phone.slice(0,30):null,p_notes:typeof body.notes==="string"?body.notes.slice(0,500):null,p_items:items});
    if(error) throw error;
    return NextResponse.json({order_no:data.order_no,order_id:data.order_id,tracking_token:data.tracking_token},{status:201});
  } catch(e) { console.error("Order creation failed",e); return NextResponse.json({error:"We could not send your order. Please try again or tell the cashier."},{status:400}); }
}
