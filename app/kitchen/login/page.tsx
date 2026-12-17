"use client";
import {useEffect} from "react";
import {useRouter} from "next/navigation";
export default function KitchenLoginRedirect(){const router=useRouter();useEffect(()=>{router.replace("/")},[router]);return <main className="container" style={{padding:60,textAlign:"center"}}>Kitchen staff access is by QR code. Scan the latest kitchen QR code.</main>}
