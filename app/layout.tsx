import type { Metadata } from "next";
import "./globals.css";
export const metadata: Metadata = { title: "Tawook Basha | Order Online", description: "Scan, order and enjoy Tawook Basha.", manifest: "/manifest.webmanifest", themeColor: "#176b45" };
export default function RootLayout({ children }: Readonly<{ children: React.ReactNode }>) { return <html lang="en"><body>{children}</body></html>; }
