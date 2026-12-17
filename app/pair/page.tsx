"use client";
import {Suspense,useEffect,useState} from "react";
import {useRouter,useSearchParams} from "next/navigation";
import {createClient} from "@/lib/supabase/client";
function PairDeviceContent(){
 const router=useRouter(),params=useSearchParams(),[message,setMessage]=useState("Connecting this device…");
 useEffect(()=>{let active=true;(async()=>{
  const token=params.get("token");
  if(!token){setMessage("QR code is missing. Scan the latest staff QR code.");return}
  try{
   const db=createClient();
   await db.auth.signOut();
   const {error:anonymousError}=await db.auth.signInAnonymously();
   if(anonymousError)throw new Error("Device pairing is not enabled yet. Ask the administrator to enable Anonymous Sign-ins in Supabase.");
   const {data:role,error}=await db.rpc("claim_staff_qr_token",{p_token:token});
   if(error)throw error;
   if(!active)return;
   setMessage(role==="kitchen"?"Kitchen display connected. Opening KDS…":"Cashier terminal connected. Opening dashboard…");
   router.replace(role==="kitchen"?"/kitchen":"/admin");router.refresh();
  }catch(e){if(active)setMessage(e instanceof Error?e.message:"Could not pair this device. Ask for a new QR code.");}
 })();return()=>{active=false}},[params,router]);
 return <main className="container" style={{maxWidth:480,paddingTop:90,textAlign:"center"}}><div className="card" style={{padding:28}}><div style={{fontSize:42}}>🍗</div><h1>Tawook Basha</h1><p className="muted">{message}</p></div></main>;
}
export default function PairDevice(){return <Suspense fallback={<main className="container" style={{padding:80,textAlign:"center"}}>Connecting…</main>}><PairDeviceContent/></Suspense>}
